import 'package:enterprise_crm/features/payroll/configuration/data/mock_payroll_configuration_repository.dart';
import 'package:enterprise_crm/features/payroll/configuration/domain/payroll_configuration.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  late MockPayrollConfigurationRepository repository;

  setUp(() {
    repository = MockPayrollConfigurationRepository(latency: Duration.zero);
  });

  test(
    'loads realistic configuration data for every configuration tab',
    () async {
      final result = await repository.load();

      expect(result.components, isNotEmpty);
      expect(result.structures, isNotEmpty);
      expect(result.structures.first.componentIds, isNotEmpty);
      expect(result.statutoryVersions, isNotEmpty);
      expect(result.payGroups, isNotEmpty);
      expect(result.payGroups.first.periods, isNotEmpty);
    },
  );

  test('creates, updates, and deletes an unused salary component', () async {
    final created = await repository.createComponent(
      code: 'bonus',
      name: 'Performance Bonus',
      kind: SalaryComponentKind.earning,
      calculationType: ComponentCalculationType.fixedAmount,
      defaultValue: 5000,
      taxable: true,
      effectiveFrom: DateTime(2026, 11),
    );

    expect(created.code, 'BONUS');
    expect(created.calculationSummary, 'Fixed ₹5,000 / mo');

    await repository.updateComponent(
      created.copyWith(name: 'Annual Bonus', defaultValue: 10000, active: false),
    );

    var snapshot = await repository.load();
    final updated = snapshot.components.firstWhere((c) => c.id == created.id);
    expect(updated.name, 'Annual Bonus');
    expect(updated.defaultValue, 10000);
    expect(updated.active, isFalse);

    await repository.deleteComponent(created.id);
    snapshot = await repository.load();
    expect(snapshot.components.any((c) => c.id == created.id), isFalse);
  });

  test('rejects duplicate component code and deleting assigned component', () async {
    await expectLater(
      repository.createComponent(
        code: 'BASIC',
        name: 'Duplicate Basic',
        kind: SalaryComponentKind.earning,
        taxable: true,
        effectiveFrom: DateTime(2026, 11),
      ),
      throwsStateError,
    );

    await expectLater(
      repository.deleteComponent('component-basic'),
      throwsStateError,
    );
  });

  test('creates, updates, and deletes a salary structure', () async {
    final created = await repository.createStructure(
      name: 'Engineering Staff',
      description: 'Tech and product team template',
      componentIds: ['component-basic', 'component-hra'],
    );

    expect(created.componentCount, 2);

    await repository.updateStructure(
      created.copyWith(
        name: 'Product & Engineering',
        componentIds: ['component-basic', 'component-hra', 'component-pf'],
        active: false,
      ),
    );

    var snapshot = await repository.load();
    final updated = snapshot.structures.firstWhere((s) => s.id == created.id);
    expect(updated.name, 'Product & Engineering');
    expect(updated.componentCount, 3);
    expect(updated.active, isFalse);

    await repository.deleteStructure(created.id);
    snapshot = await repository.load();
    expect(snapshot.structures.any((s) => s.id == created.id), isFalse);
  });

  test('creates, updates, and deletes a statutory rule', () async {
    final created = await repository.createStatutoryRule(
      statute: 'Labour Welfare Fund',
      shortCode: 'lwf',
      versionLabel: 'FY 2026-27',
      effectiveFrom: DateTime(2026, 4),
      enabled: true,
      employeeRatePercent: 0.5,
      employerRatePercent: 1.0,
      wageCeiling: 15000,
    );

    expect(created.shortCode, 'LWF');

    await repository.updateStatutoryRule(
      created.copyWith(employeeRatePercent: 1.0, current: false),
    );

    var snapshot = await repository.load();
    final updated =
        snapshot.statutoryVersions.firstWhere((r) => r.id == created.id);
    expect(updated.employeeRatePercent, 1.0);
    expect(updated.current, isFalse);

    await repository.deleteStatutoryRule(created.id);
    snapshot = await repository.load();
    expect(snapshot.statutoryVersions.any((r) => r.id == created.id), isFalse);
  });

  test('creates and updates pay groups and pay periods', () async {
    final group = await repository.createPayGroup(
      name: 'Executive Payroll',
      frequency: 'Monthly',
      payDayRule: 'Last day of month',
      cutoffDay: 26,
      defaultStructureId: 'structure-corporate',
    );

    await repository.updatePayGroup(group.copyWith(cutoffDay: 24));

    final period = await repository.upsertPayPeriod(
      groupId: group.id,
      period: PayrollPeriod(
        id: '',
        label: 'December 2026',
        startDate: DateTime(2026, 12, 1),
        endDate: DateTime(2026, 12, 31),
        payDate: DateTime(2026, 12, 30),
        status: 'Open',
      ),
    );

    var snapshot = await repository.load();
    final savedGroup = snapshot.payGroups.firstWhere((g) => g.id == group.id);
    expect(savedGroup.cutoffDay, 24);
    expect(savedGroup.periods.single.label, 'December 2026');

    await repository.deletePayPeriod(groupId: group.id, periodId: period.id);
    await repository.deletePayGroup(group.id);
    snapshot = await repository.load();
    expect(snapshot.payGroups.any((g) => g.id == group.id), isFalse);
  });
}
