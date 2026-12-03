import 'package:flutter_bloc/flutter_bloc.dart';

import '../../domain/payroll_configuration.dart';
import '../../domain/payroll_configuration_repository.dart';

sealed class PayrollConfigurationState {
  const PayrollConfigurationState();
}

class PayrollConfigurationLoading extends PayrollConfigurationState {
  const PayrollConfigurationLoading();
}

class PayrollConfigurationReady extends PayrollConfigurationState {
  final PayrollConfigurationSnapshot data;
  final bool submitting;
  final String? message;
  final bool isError;

  const PayrollConfigurationReady(
    this.data, {
    this.submitting = false,
    this.message,
    this.isError = false,
  });
}

class PayrollConfigurationFailure extends PayrollConfigurationState {
  final String message;
  const PayrollConfigurationFailure(this.message);
}

class PayrollConfigurationCubit extends Cubit<PayrollConfigurationState> {
  final PayrollConfigurationRepository _repository;

  PayrollConfigurationCubit(this._repository)
    : super(const PayrollConfigurationLoading());

  Future<void> load() async {
    emit(const PayrollConfigurationLoading());
    try {
      emit(PayrollConfigurationReady(await _repository.load()));
    } catch (_) {
      emit(
        const PayrollConfigurationFailure(
          'Payroll configuration could not be loaded.',
        ),
      );
    }
  }

  Future<bool> _runMutation(
    Future<void> Function() action, {
    required String successMessage,
    required String fallbackError,
  }) async {
    final current = state;
    if (current is! PayrollConfigurationReady || current.submitting) {
      return false;
    }
    emit(PayrollConfigurationReady(current.data, submitting: true));
    try {
      await action();
      final refreshed = await _repository.load();
      emit(PayrollConfigurationReady(refreshed, message: successMessage));
      return true;
    } catch (error) {
      emit(
        PayrollConfigurationReady(
          current.data,
          message: error is StateError
              ? error.message.toString()
              : fallbackError,
          isError: true,
        ),
      );
      return false;
    }
  }

  Future<bool> createComponent({
    required String code,
    required String name,
    required SalaryComponentKind kind,
    required bool taxable,
    required DateTime effectiveFrom,
    ComponentCalculationType calculationType =
        ComponentCalculationType.fixedAmount,
    double defaultValue = 0,
    bool showOnPayslip = true,
    bool active = true,
    String description = '',
  }) => _runMutation(
    () => _repository.createComponent(
      code: code,
      name: name,
      kind: kind,
      taxable: taxable,
      effectiveFrom: effectiveFrom,
      calculationType: calculationType,
      defaultValue: defaultValue,
      showOnPayslip: showOnPayslip,
      active: active,
      description: description,
    ),
    successMessage: 'Salary component created.',
    fallbackError: 'The component could not be created.',
  );

  Future<bool> updateComponent(SalaryComponent component) => _runMutation(
    () => _repository.updateComponent(component),
    successMessage: 'Salary component updated.',
    fallbackError: 'The component could not be updated.',
  );

  Future<bool> toggleComponentActive(SalaryComponent component, bool active) =>
      _runMutation(
        () => _repository.updateComponent(component.copyWith(active: active)),
        successMessage: active
            ? '${component.name} enabled.'
            : '${component.name} disabled.',
        fallbackError: 'Could not update component status.',
      );

  Future<bool> deleteComponent(String id) => _runMutation(
    () => _repository.deleteComponent(id),
    successMessage: 'Salary component deleted.',
    fallbackError: 'The component could not be deleted.',
  );

  Future<bool> createStructure({
    required String name,
    required String description,
    required List<String> componentIds,
    bool active = true,
  }) => _runMutation(
    () => _repository.createStructure(
      name: name,
      description: description,
      componentIds: componentIds,
      active: active,
    ),
    successMessage: 'Salary structure created.',
    fallbackError: 'The salary structure could not be created.',
  );

  Future<bool> updateStructure(SalaryStructureSummary structure) =>
      _runMutation(
        () => _repository.updateStructure(structure),
        successMessage: 'Salary structure updated.',
        fallbackError: 'The salary structure could not be updated.',
      );

  Future<bool> toggleStructureActive(
    SalaryStructureSummary structure,
    bool active,
  ) => _runMutation(
    () => _repository.updateStructure(structure.copyWith(active: active)),
    successMessage: active
        ? '${structure.name} activated.'
        : '${structure.name} set to inactive.',
    fallbackError: 'Could not update structure status.',
  );

  Future<bool> deleteStructure(String id) => _runMutation(
    () => _repository.deleteStructure(id),
    successMessage: 'Salary structure deleted.',
    fallbackError: 'The salary structure could not be deleted.',
  );

  Future<bool> createStatutoryRule({
    required String statute,
    required String shortCode,
    required String versionLabel,
    required DateTime effectiveFrom,
    required bool enabled,
    required double employeeRatePercent,
    required double employerRatePercent,
    required double wageCeiling,
    String registrationNumber = '',
    String description = '',
  }) => _runMutation(
    () => _repository.createStatutoryRule(
      statute: statute,
      shortCode: shortCode,
      versionLabel: versionLabel,
      effectiveFrom: effectiveFrom,
      enabled: enabled,
      employeeRatePercent: employeeRatePercent,
      employerRatePercent: employerRatePercent,
      wageCeiling: wageCeiling,
      registrationNumber: registrationNumber,
      description: description,
    ),
    successMessage: 'Statutory rule added.',
    fallbackError: 'The statutory rule could not be added.',
  );

  Future<bool> updateStatutoryRule(StatutoryVersionSummary rule) =>
      _runMutation(
        () => _repository.updateStatutoryRule(rule),
        successMessage: 'Statutory rule updated.',
        fallbackError: 'The statutory rule could not be updated.',
      );

  Future<bool> toggleStatutoryEnabled(
    StatutoryVersionSummary rule,
    bool enabled,
  ) => _runMutation(
    () => _repository.updateStatutoryRule(rule.copyWith(current: enabled)),
    successMessage: enabled
        ? '${rule.statute} enabled.'
        : '${rule.statute} disabled.',
    fallbackError: 'Could not update statutory rule.',
  );

  Future<bool> deleteStatutoryRule(String id) => _runMutation(
    () => _repository.deleteStatutoryRule(id),
    successMessage: 'Statutory rule deleted.',
    fallbackError: 'The statutory rule could not be deleted.',
  );

  Future<bool> createPayGroup({
    required String name,
    required String frequency,
    required String payDayRule,
    required int cutoffDay,
    String? defaultStructureId,
    bool active = true,
  }) => _runMutation(
    () => _repository.createPayGroup(
      name: name,
      frequency: frequency,
      payDayRule: payDayRule,
      cutoffDay: cutoffDay,
      defaultStructureId: defaultStructureId,
      active: active,
    ),
    successMessage: 'Pay group created.',
    fallbackError: 'The pay group could not be created.',
  );

  Future<bool> updatePayGroup(PayGroupSummary group) => _runMutation(
    () => _repository.updatePayGroup(group),
    successMessage: 'Pay group updated.',
    fallbackError: 'The pay group could not be updated.',
  );

  Future<bool> deletePayGroup(String id) => _runMutation(
    () => _repository.deletePayGroup(id),
    successMessage: 'Pay group deleted.',
    fallbackError: 'The pay group could not be deleted.',
  );

  Future<bool> upsertPayPeriod({
    required String groupId,
    required PayrollPeriod period,
    bool isNew = false,
  }) => _runMutation(
    () => _repository.upsertPayPeriod(groupId: groupId, period: period),
    successMessage: isNew ? 'Pay period added.' : 'Pay period updated.',
    fallbackError: 'The pay period could not be saved.',
  );

  Future<bool> updatePeriodStatus({
    required String groupId,
    required PayrollPeriod period,
    required String status,
  }) => _runMutation(
    () => _repository.upsertPayPeriod(
      groupId: groupId,
      period: period.copyWith(status: status),
    ),
    successMessage: '${period.label} marked $status.',
    fallbackError: 'Could not update pay period status.',
  );

  Future<bool> deletePayPeriod({
    required String groupId,
    required String periodId,
  }) => _runMutation(
    () => _repository.deletePayPeriod(groupId: groupId, periodId: periodId),
    successMessage: 'Pay period removed.',
    fallbackError: 'The pay period could not be removed.',
  );
}
