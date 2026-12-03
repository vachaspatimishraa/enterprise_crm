import '../../../hr/domain/entities/employment_status.dart';
import '../../../hr/domain/repositories/employee_repository.dart';
import '../domain/payroll_configuration.dart';
import '../domain/payroll_configuration_repository.dart';

class MockPayrollConfigurationRepository
    implements PayrollConfigurationRepository {
  final Duration latency;
  final EmployeeRepository? _employeeRepository;
  int _sequence = 100;

  final List<SalaryComponent> _components = [
    SalaryComponent(
      id: 'component-basic',
      code: 'BASIC',
      name: 'Basic Salary',
      kind: SalaryComponentKind.earning,
      calculationType: ComponentCalculationType.percentOfGross,
      defaultValue: 50,
      taxable: true,
      showOnPayslip: true,
      active: true,
      effectiveFrom: DateTime(2026, 4),
      description: 'Fixed core pay used as the base for HRA and PF.',
    ),
    SalaryComponent(
      id: 'component-hra',
      code: 'HRA',
      name: 'House Rent Allowance',
      kind: SalaryComponentKind.earning,
      calculationType: ComponentCalculationType.percentOfBasic,
      defaultValue: 40,
      taxable: true,
      showOnPayslip: true,
      active: true,
      effectiveFrom: DateTime(2026, 4),
      description: 'Monthly housing allowance eligible for rent tax exemption.',
    ),
    SalaryComponent(
      id: 'component-special',
      code: 'SPEC-ALW',
      name: 'Special Allowance',
      kind: SalaryComponentKind.earning,
      calculationType: ComponentCalculationType.percentOfGross,
      defaultValue: 30,
      taxable: true,
      showOnPayslip: true,
      active: true,
      effectiveFrom: DateTime(2026, 4),
      description: 'Balancing taxable allowance in the monthly CTC.',
    ),
    SalaryComponent(
      id: 'component-pf',
      code: 'EPF-EE',
      name: 'Employee Provident Fund',
      kind: SalaryComponentKind.deduction,
      calculationType: ComponentCalculationType.percentOfBasic,
      defaultValue: 12,
      taxable: false,
      showOnPayslip: true,
      active: true,
      effectiveFrom: DateTime(2026, 4),
      description: 'Mandatory employee retirement contribution deducted monthly.',
    ),
    SalaryComponent(
      id: 'component-epf-er',
      code: 'EPF-ER',
      name: 'Employer PF Contribution',
      kind: SalaryComponentKind.employerContribution,
      calculationType: ComponentCalculationType.percentOfBasic,
      defaultValue: 12,
      taxable: false,
      showOnPayslip: false,
      active: true,
      effectiveFrom: DateTime(2026, 4),
      description: 'Company matching PF contribution included in total CTC.',
    ),
    SalaryComponent(
      id: 'component-insurance',
      code: 'MED-INS',
      name: 'Medical Insurance',
      kind: SalaryComponentKind.deduction,
      calculationType: ComponentCalculationType.fixedAmount,
      defaultValue: 1200,
      taxable: false,
      showOnPayslip: true,
      active: false,
      effectiveFrom: DateTime(2026, 7),
      description: 'Optional group health cover premium.',
    ),
  ];

  final List<SalaryStructureSummary> _structures = [
    const SalaryStructureSummary(
      id: 'structure-corporate',
      name: 'Corporate Staff',
      description: 'Standard full-time salaried template with PF and HRA.',
      componentIds: [
        'component-basic',
        'component-hra',
        'component-special',
        'component-pf',
        'component-epf-er',
      ],
      assignedEmployees: 84,
      active: true,
    ),
    const SalaryStructureSummary(
      id: 'structure-sales',
      name: 'Sales and Incentives',
      description: 'Field & inside sales staff eligible for monthly incentives.',
      componentIds: [
        'component-basic',
        'component-hra',
        'component-special',
        'component-pf',
      ],
      assignedEmployees: 36,
      active: true,
    ),
    const SalaryStructureSummary(
      id: 'structure-intern',
      name: 'Intern Stipend',
      description: 'Flat monthly stipend without statutory PF deductions.',
      componentIds: ['component-basic'],
      assignedEmployees: 7,
      active: false,
    ),
  ];

  final List<StatutoryVersionSummary> _statutory = [
    StatutoryVersionSummary(
      id: 'stat-pf-2026',
      statute: 'Provident Fund (EPF)',
      shortCode: 'EPF',
      versionLabel: 'FY 2026-27',
      effectiveFrom: DateTime(2026, 4),
      current: true,
      employeeRatePercent: 12,
      employerRatePercent: 12,
      wageCeiling: 15000,
      registrationNumber: 'MH/BAN/0041290',
      description:
          'Applies to establishments with 20+ employees. Deducted on Basic wage up to the statutory cap.',
    ),
    StatutoryVersionSummary(
      id: 'stat-esi-2026',
      statute: 'Employee State Insurance (ESI)',
      shortCode: 'ESI',
      versionLabel: 'FY 2026-27',
      effectiveFrom: DateTime(2026, 4),
      current: true,
      employeeRatePercent: 0.75,
      employerRatePercent: 3.25,
      wageCeiling: 21000,
      registrationNumber: 'ESI-3100-98412',
      description:
          'Medical & cash benefit scheme for employees earning gross wages up to ₹21,000/month.',
    ),
    StatutoryVersionSummary(
      id: 'stat-pt-2026',
      statute: 'Professional Tax (PT)',
      shortCode: 'PT',
      versionLabel: 'State Slab 2026',
      effectiveFrom: DateTime(2026, 4),
      current: true,
      employeeRatePercent: 0,
      employerRatePercent: 0,
      wageCeiling: 0,
      registrationNumber: 'PT-KA-882104',
      description:
          'State-level monthly slab deduction (up to ₹200/month based on gross salary).',
    ),
    StatutoryVersionSummary(
      id: 'stat-tds-2026',
      statute: 'Income Tax Withholding (TDS)',
      shortCode: 'TDS',
      versionLabel: 'FY 2026-27',
      effectiveFrom: DateTime(2026, 4),
      current: true,
      employeeRatePercent: 0,
      employerRatePercent: 0,
      wageCeiling: 0,
      registrationNumber: 'TAN-BLRA19283B',
      description:
          'Monthly income tax deduction computed from employee tax regime and declared exemptions.',
    ),
  ];

  final List<PayGroupSummary> _payGroups = [
    PayGroupSummary(
      id: 'group-monthly',
      name: 'Monthly Payroll',
      frequency: 'Monthly',
      payDayRule: 'Last working day of month',
      cutoffDay: 25,
      defaultStructureId: 'structure-corporate',
      employeeCount: 120,
      active: true,
      periods: [
        PayrollPeriod(
          id: 'period-oct-2026',
          label: 'October 2026',
          startDate: DateTime(2026, 10, 1),
          endDate: DateTime(2026, 10, 31),
          payDate: DateTime(2026, 10, 30),
          status: 'Open',
        ),
        PayrollPeriod(
          id: 'period-nov-2026',
          label: 'November 2026',
          startDate: DateTime(2026, 11, 1),
          endDate: DateTime(2026, 11, 30),
          payDate: DateTime(2026, 11, 30),
          status: 'Upcoming',
        ),
      ],
    ),
    const PayGroupSummary(
      id: 'group-contract',
      name: 'Contract Staff',
      frequency: 'Monthly',
      payDayRule: '5th of next month',
      cutoffDay: 30,
      defaultStructureId: 'structure-intern',
      employeeCount: 18,
      active: true,
      periods: [],
    ),
  ];

  MockPayrollConfigurationRepository({
    this.latency = const Duration(milliseconds: 250),
    EmployeeRepository? employeeRepository,
  }) : _employeeRepository = employeeRepository;

  Future<void> _delay() => Future<void>.delayed(latency);

  String _nextId(String prefix) => '$prefix-${++_sequence}';

  @override
  Future<PayrollConfigurationSnapshot> load() async {
    await _delay();
    final employeeRepo = _employeeRepository;
    var structures = _structures;
    var payGroups = _payGroups;
    if (employeeRepo != null) {
      final employees = await employeeRepo.getEmployees();
      final activeCount = employees.where((e) => e.isActive).length;
      final salesCount = employees
          .where(
            (e) =>
                e.isActive &&
                (e.department?.toLowerCase().contains('sales') ?? false),
          )
          .length;
      final probationCount = employees
          .where((e) => e.employmentStatus == EmploymentStatus.probation)
          .length;
      final corporateCount = activeCount - salesCount;
      final nonRegularCount = employees.length - activeCount;

      structures = _structures
          .map(
            (item) => switch (item.id) {
              'structure-corporate' => item.copyWith(
                assignedEmployees: corporateCount,
              ),
              'structure-sales' => item.copyWith(assignedEmployees: salesCount),
              'structure-intern' => item.copyWith(
                assignedEmployees: probationCount,
              ),
              _ => item,
            },
          )
          .toList(growable: false);
      payGroups = _payGroups
          .map(
            (group) => switch (group.id) {
              'group-monthly' => group.copyWith(employeeCount: activeCount),
              'group-contract' => group.copyWith(
                employeeCount: nonRegularCount,
              ),
              _ => group,
            },
          )
          .toList(growable: false);
    }

    return PayrollConfigurationSnapshot(
      components: List.unmodifiable(_components),
      structures: List.unmodifiable(
        structures.map(
          (item) => item.copyWith(
            componentIds: List.unmodifiable(item.componentIds),
          ),
        ),
      ),
      statutoryVersions: List.unmodifiable(_statutory),
      payGroups: List.unmodifiable(
        payGroups.map(
          (group) => group.copyWith(periods: List.unmodifiable(group.periods)),
        ),
      ),
    );
  }

  @override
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
  }) async {
    await _delay();
    final normalizedCode = code.trim().toUpperCase();
    final normalizedName = name.trim();
    if (normalizedCode.isEmpty || normalizedName.isEmpty) {
      throw StateError('Component code and name are required.');
    }
    if (defaultValue < 0) {
      throw StateError('Default value cannot be negative.');
    }
    if (_components.any((item) => item.code == normalizedCode)) {
      throw StateError('A component with this code already exists.');
    }
    final component = SalaryComponent(
      id: _nextId('component'),
      code: normalizedCode,
      name: normalizedName,
      kind: kind,
      calculationType: calculationType,
      defaultValue: defaultValue,
      taxable: taxable,
      showOnPayslip: showOnPayslip,
      active: active,
      effectiveFrom: effectiveFrom,
      description: description.trim(),
    );
    _components.add(component);
    return component;
  }

  @override
  Future<SalaryComponent> updateComponent(SalaryComponent component) async {
    await _delay();
    final index = _components.indexWhere((item) => item.id == component.id);
    if (index == -1) {
      throw StateError('Salary component not found.');
    }
    final normalizedCode = component.code.trim().toUpperCase();
    final normalizedName = component.name.trim();
    if (normalizedCode.isEmpty || normalizedName.isEmpty) {
      throw StateError('Component code and name are required.');
    }
    if (component.defaultValue < 0) {
      throw StateError('Default value cannot be negative.');
    }
    if (_components.any(
      (item) => item.id != component.id && item.code == normalizedCode,
    )) {
      throw StateError('Another component already uses this code.');
    }
    final updated = component.copyWith(
      code: normalizedCode,
      name: normalizedName,
      description: component.description.trim(),
    );
    _components[index] = updated;
    return updated;
  }

  @override
  Future<void> deleteComponent(String id) async {
    await _delay();
    final usedIn = _structures
        .where((structure) => structure.componentIds.contains(id))
        .map((structure) => structure.name)
        .toList();
    if (usedIn.isNotEmpty) {
      throw StateError(
        'Remove this component from ${usedIn.join(', ')} before deleting.',
      );
    }
    final removed = _components.indexWhere((item) => item.id == id);
    if (removed == -1) {
      throw StateError('Salary component not found.');
    }
    _components.removeAt(removed);
  }

  @override
  Future<SalaryStructureSummary> createStructure({
    required String name,
    required String description,
    required List<String> componentIds,
    bool active = true,
  }) async {
    await _delay();
    final normalizedName = name.trim();
    if (normalizedName.isEmpty) {
      throw StateError('Structure name is required.');
    }
    if (componentIds.isEmpty) {
      throw StateError('Select at least one salary component.');
    }
    if (_structures.any(
      (item) => item.name.toLowerCase() == normalizedName.toLowerCase(),
    )) {
      throw StateError('A salary structure with this name already exists.');
    }
    final structure = SalaryStructureSummary(
      id: _nextId('structure'),
      name: normalizedName,
      description: description.trim(),
      componentIds: List.unmodifiable(componentIds),
      assignedEmployees: 0,
      active: active,
    );
    _structures.add(structure);
    return structure;
  }

  @override
  Future<SalaryStructureSummary> updateStructure(
    SalaryStructureSummary structure,
  ) async {
    await _delay();
    final index = _structures.indexWhere((item) => item.id == structure.id);
    if (index == -1) {
      throw StateError('Salary structure not found.');
    }
    final normalizedName = structure.name.trim();
    if (normalizedName.isEmpty) {
      throw StateError('Structure name is required.');
    }
    if (structure.componentIds.isEmpty) {
      throw StateError('Select at least one salary component.');
    }
    if (_structures.any(
      (item) =>
          item.id != structure.id &&
          item.name.toLowerCase() == normalizedName.toLowerCase(),
    )) {
      throw StateError('Another salary structure already uses this name.');
    }
    final updated = structure.copyWith(
      name: normalizedName,
      description: structure.description.trim(),
      componentIds: List.unmodifiable(structure.componentIds),
    );
    _structures[index] = updated;
    return updated;
  }

  @override
  Future<void> deleteStructure(String id) async {
    await _delay();
    final linkedGroups = _payGroups
        .where((group) => group.defaultStructureId == id)
        .map((group) => group.name)
        .toList();
    if (linkedGroups.isNotEmpty) {
      throw StateError(
        'Unassign this structure from ${linkedGroups.join(', ')} before deleting.',
      );
    }
    final index = _structures.indexWhere((item) => item.id == id);
    if (index == -1) {
      throw StateError('Salary structure not found.');
    }
    _structures.removeAt(index);
  }

  @override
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
  }) async {
    await _delay();
    final normalizedName = statute.trim();
    final normalizedCode = shortCode.trim().toUpperCase();
    if (normalizedName.isEmpty || normalizedCode.isEmpty) {
      throw StateError('Rule name and short code are required.');
    }
    if (employeeRatePercent < 0 || employerRatePercent < 0 || wageCeiling < 0) {
      throw StateError('Rates and wage ceiling cannot be negative.');
    }
    final created = StatutoryVersionSummary(
      id: _nextId('stat'),
      statute: normalizedName,
      shortCode: normalizedCode,
      versionLabel: versionLabel.trim().isEmpty
          ? 'FY 2026-27'
          : versionLabel.trim(),
      effectiveFrom: effectiveFrom,
      current: enabled,
      employeeRatePercent: employeeRatePercent,
      employerRatePercent: employerRatePercent,
      wageCeiling: wageCeiling,
      registrationNumber: registrationNumber.trim(),
      description: description.trim(),
    );
    _statutory.add(created);
    return created;
  }

  @override
  Future<StatutoryVersionSummary> updateStatutoryRule(
    StatutoryVersionSummary rule,
  ) async {
    await _delay();
    final index = _statutory.indexWhere((item) => item.id == rule.id);
    if (index == -1) {
      throw StateError('Statutory rule not found.');
    }
    final normalizedName = rule.statute.trim();
    final normalizedCode = rule.shortCode.trim().toUpperCase();
    if (normalizedName.isEmpty || normalizedCode.isEmpty) {
      throw StateError('Rule name and short code are required.');
    }
    if (rule.employeeRatePercent < 0 ||
        rule.employerRatePercent < 0 ||
        rule.wageCeiling < 0) {
      throw StateError('Rates and wage ceiling cannot be negative.');
    }
    final updated = rule.copyWith(
      statute: normalizedName,
      shortCode: normalizedCode,
      versionLabel: rule.versionLabel.trim().isEmpty
          ? 'FY 2026-27'
          : rule.versionLabel.trim(),
      registrationNumber: rule.registrationNumber.trim(),
      description: rule.description.trim(),
    );
    _statutory[index] = updated;
    return updated;
  }

  @override
  Future<void> deleteStatutoryRule(String id) async {
    await _delay();
    final index = _statutory.indexWhere((item) => item.id == id);
    if (index == -1) {
      throw StateError('Statutory rule not found.');
    }
    _statutory.removeAt(index);
  }

  @override
  Future<PayGroupSummary> createPayGroup({
    required String name,
    required String frequency,
    required String payDayRule,
    required int cutoffDay,
    String? defaultStructureId,
    bool active = true,
  }) async {
    await _delay();
    final normalizedName = name.trim();
    if (normalizedName.isEmpty) {
      throw StateError('Pay group name is required.');
    }
    if (cutoffDay < 1 || cutoffDay > 31) {
      throw StateError('Cutoff day must be between 1 and 31.');
    }
    if (_payGroups.any(
      (item) => item.name.toLowerCase() == normalizedName.toLowerCase(),
    )) {
      throw StateError('A pay group with this name already exists.');
    }
    final created = PayGroupSummary(
      id: _nextId('group'),
      name: normalizedName,
      frequency: frequency,
      payDayRule: payDayRule.trim().isEmpty
          ? 'Last working day'
          : payDayRule.trim(),
      cutoffDay: cutoffDay,
      defaultStructureId: defaultStructureId,
      employeeCount: 0,
      active: active,
      periods: const [],
    );
    _payGroups.add(created);
    return created;
  }

  @override
  Future<PayGroupSummary> updatePayGroup(PayGroupSummary group) async {
    await _delay();
    final index = _payGroups.indexWhere((item) => item.id == group.id);
    if (index == -1) {
      throw StateError('Pay group not found.');
    }
    final normalizedName = group.name.trim();
    if (normalizedName.isEmpty) {
      throw StateError('Pay group name is required.');
    }
    if (group.cutoffDay < 1 || group.cutoffDay > 31) {
      throw StateError('Cutoff day must be between 1 and 31.');
    }
    if (_payGroups.any(
      (item) =>
          item.id != group.id &&
          item.name.toLowerCase() == normalizedName.toLowerCase(),
    )) {
      throw StateError('Another pay group already uses this name.');
    }
    final updated = group.copyWith(
      name: normalizedName,
      payDayRule: group.payDayRule.trim().isEmpty
          ? 'Last working day'
          : group.payDayRule.trim(),
    );
    _payGroups[index] = updated;
    return updated;
  }

  @override
  Future<void> deletePayGroup(String id) async {
    await _delay();
    final index = _payGroups.indexWhere((item) => item.id == id);
    if (index == -1) {
      throw StateError('Pay group not found.');
    }
    _payGroups.removeAt(index);
  }

  @override
  Future<PayrollPeriod> upsertPayPeriod({
    required String groupId,
    required PayrollPeriod period,
  }) async {
    await _delay();
    final groupIndex = _payGroups.indexWhere((item) => item.id == groupId);
    if (groupIndex == -1) {
      throw StateError('Pay group not found.');
    }
    final normalizedLabel = period.label.trim();
    if (normalizedLabel.isEmpty) {
      throw StateError('Pay period name is required.');
    }
    if (period.endDate.isBefore(period.startDate)) {
      throw StateError('Period end date must be on or after start date.');
    }
    final group = _payGroups[groupIndex];
    final periods = List<PayrollPeriod>.from(group.periods);
    final existingIndex = periods.indexWhere((item) => item.id == period.id);
    final saved = period.copyWith(
      id: period.id.isEmpty ? _nextId('period') : period.id,
      label: normalizedLabel,
    );
    if (existingIndex == -1) {
      periods.add(saved);
    } else {
      periods[existingIndex] = saved;
    }
    periods.sort((a, b) => a.startDate.compareTo(b.startDate));
    _payGroups[groupIndex] = group.copyWith(periods: periods);
    return saved;
  }

  @override
  Future<void> deletePayPeriod({
    required String groupId,
    required String periodId,
  }) async {
    await _delay();
    final groupIndex = _payGroups.indexWhere((item) => item.id == groupId);
    if (groupIndex == -1) {
      throw StateError('Pay group not found.');
    }
    final group = _payGroups[groupIndex];
    final periods = List<PayrollPeriod>.from(group.periods);
    final periodIndex = periods.indexWhere((item) => item.id == periodId);
    if (periodIndex == -1) {
      throw StateError('Pay period not found.');
    }
    if (periods[periodIndex].status == 'Closed') {
      throw StateError('Closed pay periods cannot be deleted.');
    }
    periods.removeAt(periodIndex);
    _payGroups[groupIndex] = group.copyWith(periods: periods);
  }
}
