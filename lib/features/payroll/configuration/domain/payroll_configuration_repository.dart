import 'payroll_configuration.dart';

abstract interface class PayrollConfigurationRepository {
  Future<PayrollConfigurationSnapshot> load();

  Future<SalaryComponent> createComponent({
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
  });

  Future<SalaryComponent> updateComponent(SalaryComponent component);

  Future<void> deleteComponent(String id);

  Future<SalaryStructureSummary> createStructure({
    required String name,
    required String description,
    required List<String> componentIds,
    bool active = true,
  });

  Future<SalaryStructureSummary> updateStructure(
    SalaryStructureSummary structure,
  );

  Future<void> deleteStructure(String id);

  Future<StatutoryVersionSummary> createStatutoryRule({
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
  });

  Future<StatutoryVersionSummary> updateStatutoryRule(
    StatutoryVersionSummary rule,
  );

  Future<void> deleteStatutoryRule(String id);

  Future<PayGroupSummary> createPayGroup({
    required String name,
    required String frequency,
    required String payDayRule,
    required int cutoffDay,
    String? defaultStructureId,
    bool active = true,
  });

  Future<PayGroupSummary> updatePayGroup(PayGroupSummary group);

  Future<void> deletePayGroup(String id);

  Future<PayrollPeriod> upsertPayPeriod({
    required String groupId,
    required PayrollPeriod period,
  });

  Future<void> deletePayPeriod({
    required String groupId,
    required String periodId,
  });
}
