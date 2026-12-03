import 'package:intl/intl.dart';

enum SalaryComponentKind {
  earning('Earning'),
  deduction('Deduction'),
  employerContribution('Employer contribution');

  final String label;
  const SalaryComponentKind(this.label);
}

enum ComponentCalculationType {
  fixedAmount('Fixed monthly amount'),
  percentOfBasic('Percentage of Basic'),
  percentOfGross('Percentage of Gross / CTC');

  final String label;
  const ComponentCalculationType(this.label);
}

class SalaryComponent {
  final String id;
  final String code;
  final String name;
  final SalaryComponentKind kind;
  final ComponentCalculationType calculationType;
  final double defaultValue;
  final bool taxable;
  final bool showOnPayslip;
  final bool active;
  final DateTime effectiveFrom;
  final String description;

  const SalaryComponent({
    required this.id,
    required this.code,
    required this.name,
    required this.kind,
    this.calculationType = ComponentCalculationType.fixedAmount,
    this.defaultValue = 0,
    required this.taxable,
    this.showOnPayslip = true,
    required this.active,
    required this.effectiveFrom,
    this.description = '',
  });

  String get calculationSummary => switch (calculationType) {
    ComponentCalculationType.fixedAmount =>
      'Fixed ${_formatCurrency(defaultValue)} / mo',
    ComponentCalculationType.percentOfBasic =>
      '${_formatNumber(defaultValue)}% of Basic',
    ComponentCalculationType.percentOfGross =>
      '${_formatNumber(defaultValue)}% of Gross',
  };

  SalaryComponent copyWith({
    String? id,
    String? code,
    String? name,
    SalaryComponentKind? kind,
    ComponentCalculationType? calculationType,
    double? defaultValue,
    bool? taxable,
    bool? showOnPayslip,
    bool? active,
    DateTime? effectiveFrom,
    String? description,
  }) => SalaryComponent(
    id: id ?? this.id,
    code: code ?? this.code,
    name: name ?? this.name,
    kind: kind ?? this.kind,
    calculationType: calculationType ?? this.calculationType,
    defaultValue: defaultValue ?? this.defaultValue,
    taxable: taxable ?? this.taxable,
    showOnPayslip: showOnPayslip ?? this.showOnPayslip,
    active: active ?? this.active,
    effectiveFrom: effectiveFrom ?? this.effectiveFrom,
    description: description ?? this.description,
  );
}

class SalaryStructureSummary {
  final String id;
  final String name;
  final String description;
  final List<String> componentIds;
  final int assignedEmployees;
  final bool active;

  const SalaryStructureSummary({
    required this.id,
    required this.name,
    this.description = '',
    this.componentIds = const [],
    required this.assignedEmployees,
    required this.active,
  });

  int get componentCount => componentIds.length;

  SalaryStructureSummary copyWith({
    String? id,
    String? name,
    String? description,
    List<String>? componentIds,
    int? assignedEmployees,
    bool? active,
  }) => SalaryStructureSummary(
    id: id ?? this.id,
    name: name ?? this.name,
    description: description ?? this.description,
    componentIds: componentIds ?? this.componentIds,
    assignedEmployees: assignedEmployees ?? this.assignedEmployees,
    active: active ?? this.active,
  );
}

class StatutoryVersionSummary {
  final String id;
  final String statute;
  final String shortCode;
  final String versionLabel;
  final DateTime effectiveFrom;
  final bool current;
  final double employeeRatePercent;
  final double employerRatePercent;
  final double wageCeiling;
  final String registrationNumber;
  final String description;

  const StatutoryVersionSummary({
    required this.id,
    required this.statute,
    this.shortCode = '',
    required this.versionLabel,
    required this.effectiveFrom,
    required this.current,
    this.employeeRatePercent = 0,
    this.employerRatePercent = 0,
    this.wageCeiling = 0,
    this.registrationNumber = '',
    this.description = '',
  });

  String get ruleSummary {
    final parts = <String>[];
    if (employeeRatePercent > 0) {
      parts.add('Employee ${_formatNumber(employeeRatePercent)}%');
    }
    if (employerRatePercent > 0) {
      parts.add('Employer ${_formatNumber(employerRatePercent)}%');
    }
    final ratePart = parts.isEmpty ? 'Slab / custom calculation' : parts.join(' + ');
    if (wageCeiling > 0) {
      return '$ratePart · Wage cap ${_formatCurrency(wageCeiling)}/mo';
    }
    return ratePart;
  }

  StatutoryVersionSummary copyWith({
    String? id,
    String? statute,
    String? shortCode,
    String? versionLabel,
    DateTime? effectiveFrom,
    bool? current,
    double? employeeRatePercent,
    double? employerRatePercent,
    double? wageCeiling,
    String? registrationNumber,
    String? description,
  }) => StatutoryVersionSummary(
    id: id ?? this.id,
    statute: statute ?? this.statute,
    shortCode: shortCode ?? this.shortCode,
    versionLabel: versionLabel ?? this.versionLabel,
    effectiveFrom: effectiveFrom ?? this.effectiveFrom,
    current: current ?? this.current,
    employeeRatePercent: employeeRatePercent ?? this.employeeRatePercent,
    employerRatePercent: employerRatePercent ?? this.employerRatePercent,
    wageCeiling: wageCeiling ?? this.wageCeiling,
    registrationNumber: registrationNumber ?? this.registrationNumber,
    description: description ?? this.description,
  );
}

class PayrollPeriod {
  final String id;
  final String label;
  final DateTime startDate;
  final DateTime endDate;
  final DateTime payDate;
  final String status;

  const PayrollPeriod({
    required this.id,
    required this.label,
    required this.startDate,
    required this.endDate,
    required this.payDate,
    required this.status,
  });

  PayrollPeriod copyWith({
    String? id,
    String? label,
    DateTime? startDate,
    DateTime? endDate,
    DateTime? payDate,
    String? status,
  }) => PayrollPeriod(
    id: id ?? this.id,
    label: label ?? this.label,
    startDate: startDate ?? this.startDate,
    endDate: endDate ?? this.endDate,
    payDate: payDate ?? this.payDate,
    status: status ?? this.status,
  );
}

class PayGroupSummary {
  final String id;
  final String name;
  final String frequency;
  final String payDayRule;
  final int cutoffDay;
  final String? defaultStructureId;
  final int employeeCount;
  final bool active;
  final List<PayrollPeriod> periods;

  const PayGroupSummary({
    required this.id,
    required this.name,
    required this.frequency,
    this.payDayRule = 'Last working day',
    this.cutoffDay = 25,
    this.defaultStructureId,
    required this.employeeCount,
    this.active = true,
    required this.periods,
  });

  PayGroupSummary copyWith({
    String? id,
    String? name,
    String? frequency,
    String? payDayRule,
    int? cutoffDay,
    String? defaultStructureId,
    bool clearDefaultStructure = false,
    int? employeeCount,
    bool? active,
    List<PayrollPeriod>? periods,
  }) => PayGroupSummary(
    id: id ?? this.id,
    name: name ?? this.name,
    frequency: frequency ?? this.frequency,
    payDayRule: payDayRule ?? this.payDayRule,
    cutoffDay: cutoffDay ?? this.cutoffDay,
    defaultStructureId: clearDefaultStructure
        ? null
        : (defaultStructureId ?? this.defaultStructureId),
    employeeCount: employeeCount ?? this.employeeCount,
    active: active ?? this.active,
    periods: periods ?? this.periods,
  );
}

class PayrollConfigurationSnapshot {
  final List<SalaryComponent> components;
  final List<SalaryStructureSummary> structures;
  final List<StatutoryVersionSummary> statutoryVersions;
  final List<PayGroupSummary> payGroups;

  const PayrollConfigurationSnapshot({
    required this.components,
    required this.structures,
    required this.statutoryVersions,
    required this.payGroups,
  });
}

String _formatNumber(double value) =>
    value == value.roundToDouble() ? value.toStringAsFixed(0) : value.toStringAsFixed(2);

String _formatCurrency(double value) =>
    NumberFormat.currency(
      locale: 'en_IN',
      symbol: '₹',
      decimalDigits: value == value.roundToDouble() ? 0 : 2,
    ).format(value);
