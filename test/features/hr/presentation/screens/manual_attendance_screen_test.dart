import 'package:enterprise_crm/features/auth/domain/entities/account_type.dart';
import 'package:enterprise_crm/features/auth/domain/entities/crm_module.dart';
import 'package:enterprise_crm/features/auth/domain/entities/current_user.dart';
import 'package:enterprise_crm/features/auth/domain/policies/crm_permissions.dart';
import 'package:enterprise_crm/features/auth/presentation/screens/access_restricted_screen.dart';
import 'package:enterprise_crm/features/hr/data/repositories/mock_attendance_repository.dart';
import 'package:enterprise_crm/features/hr/data/repositories/mock_employee_repository.dart';
import 'package:enterprise_crm/features/hr/presentation/screens/manual_attendance_screen.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  const admin = CurrentUser(
    id: 'usr_admin',
    displayName: 'Admin',
    accountType: AccountType.admin,
  );
  const viewer = CurrentUser(
    id: 'usr_hr_viewer',
    displayName: 'HR Viewer',
    accountType: AccountType.user,
    modules: {CrmModule.hrPayroll},
    permissions: {CrmPermissions.hrView},
  );

  testWidgets('blocks HR viewer without attendance.manage', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: ManualAttendanceScreen(
          user: viewer,
          repository: MockAttendanceRepository(),
          employeeRepository: MockEmployeeRepository(),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.byType(AccessRestrictedScreen), findsOneWidget);
  });

  testWidgets('admin can save reason-required manual attendance', (
    tester,
  ) async {
    final attendance = MockAttendanceRepository();
    await tester.pumpWidget(
      MaterialApp(
        home: MediaQuery(
          data: const MediaQueryData(size: Size(800, 1100)),
          child: ManualAttendanceScreen(
            user: admin,
            repository: attendance,
            employeeRepository: MockEmployeeRepository(),
            initialDate: DateTime(2026, 10, 12),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const Key('manual_attendance_employee')));
    await tester.pumpAndSettle();
    await tester.tap(find.textContaining('Alice Johnson').last);
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('manual_attendance_status')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Absent').last);
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byKey(const Key('manual_attendance_reason')),
      'Biometric terminal unavailable',
    );
    final submit = find.byKey(const Key('manual_attendance_submit'));
    await tester.ensureVisible(submit);
    await tester.tap(submit);
    await tester.pumpAndSettle();

    final records = await attendance.getAttendanceForDate(
      DateTime(2026, 10, 12),
    );
    expect(records.any((record) => record.employeeId == 'emp_1'), isTrue);
  });

  testWidgets(
    'admin can record future multi-day leave without check-in times',
    (tester) async {
      final attendance = MockAttendanceRepository();
      await tester.pumpWidget(
        MaterialApp(
          home: MediaQuery(
            data: const MediaQueryData(size: Size(800, 1100)),
            child: ManualAttendanceScreen(
              user: admin,
              repository: attendance,
              employeeRepository: MockEmployeeRepository(),
              initialDate: DateTime(2027, 6, 10),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const Key('manual_attendance_employee')));
      await tester.pumpAndSettle();
      await tester.tap(find.textContaining('Alice Johnson').last);
      await tester.pumpAndSettle();

      // Set optional end date to June 12, 2027 (3 days total)
      await tester.tap(find.byKey(const Key('manual_attendance_end_date')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('12'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('OK'));
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const Key('manual_attendance_status')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Leave').last);
      await tester.pumpAndSettle();

      await tester.enterText(
        find.byKey(const Key('manual_attendance_reason')),
        'Approved annual leave',
      );
      final submit = find.byKey(const Key('manual_attendance_submit'));
      await tester.ensureVisible(submit);
      await tester.tap(submit);
      await tester.pumpAndSettle();

      for (final day in [10, 11, 12]) {
        final dayRecords = await attendance.getAttendanceForDate(
          DateTime(2027, 6, day),
        );
        expect(
          dayRecords.any(
            (r) => r.employeeId == 'emp_1' && r.attendanceStatus == 'On Leave',
          ),
          isTrue,
        );
      }
    },
  );

  testWidgets('admin can record past attendance via date picker', (
    tester,
  ) async {
    final attendance = MockAttendanceRepository();
    await tester.pumpWidget(
      MaterialApp(
        home: MediaQuery(
          data: const MediaQueryData(size: Size(800, 1100)),
          child: ManualAttendanceScreen(
            user: admin,
            repository: attendance,
            employeeRepository: MockEmployeeRepository(),
            initialDate: DateTime(2024, 5, 10),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const Key('manual_attendance_employee')));
    await tester.pumpAndSettle();
    await tester.tap(find.textContaining('Bob Miller').last);
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const Key('manual_attendance_status')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Absent').last);
    await tester.pumpAndSettle();

    await tester.enterText(
      find.byKey(const Key('manual_attendance_reason')),
      'Retroactive absence regularization',
    );
    final submit = find.byKey(const Key('manual_attendance_submit'));
    await tester.ensureVisible(submit);
    await tester.tap(submit);
    await tester.pumpAndSettle();

    final records = await attendance.getAttendanceForDate(
      DateTime(2024, 5, 10),
    );
    expect(
      records.any(
        (r) => r.employeeId == 'emp_2' && r.attendanceStatus == 'Absent',
      ),
      isTrue,
    );
  });
}
