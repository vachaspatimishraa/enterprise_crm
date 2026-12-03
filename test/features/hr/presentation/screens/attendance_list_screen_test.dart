import 'package:enterprise_crm/features/auth/domain/entities/account_type.dart';
import 'package:enterprise_crm/features/auth/domain/entities/crm_module.dart';
import 'package:enterprise_crm/features/auth/domain/entities/current_user.dart';
import 'package:enterprise_crm/features/auth/domain/policies/crm_permissions.dart';
import 'package:enterprise_crm/features/auth/presentation/screens/access_restricted_screen.dart';
import 'package:enterprise_crm/features/hr/data/repositories/mock_attendance_repository.dart';
import 'package:enterprise_crm/features/hr/data/repositories/mock_employee_repository.dart';
import 'package:enterprise_crm/features/hr/presentation/screens/attendance_details_dialog.dart';
import 'package:enterprise_crm/features/hr/presentation/screens/attendance_list_screen.dart';
import 'package:enterprise_crm/features/hr/presentation/screens/manual_attendance_screen.dart';
import 'package:enterprise_crm/features/hr/presentation/widgets/attendance_status_badge.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  late MockAttendanceRepository repository;

  const adminUser = CurrentUser(
    id: 'usr_admin',
    displayName: 'Admin User',
    accountType: AccountType.admin,
    modules: {},
    permissions: {},
  );

  const hrViewerUser = CurrentUser(
    id: 'usr_hr_viewer',
    displayName: 'HR Viewer',
    accountType: AccountType.user,
    modules: {CrmModule.hrPayroll},
    permissions: {CrmPermissions.hrView},
  );

  const unauthorizedUser = CurrentUser(
    id: 'usr_sales',
    displayName: 'Sales User',
    accountType: AccountType.user,
    modules: {CrmModule.leadManagement},
    permissions: {CrmPermissions.leadViewAssigned},
  );

  setUp(() {
    repository = MockAttendanceRepository();
  });

  Widget buildTestWidget({
    required CurrentUser user,
    Size size = const Size(800, 1200),
    DateTime? referenceDate,
    MockEmployeeRepository? employeeRepository,
  }) {
    return MaterialApp(
      home: MediaQuery(
        data: MediaQueryData(size: size),
        child: AttendanceListScreen(
          user: user,
          repository: repository,
          employeeRepository: employeeRepository,
          referenceDate: referenceDate,
          initialCalendarMonth: referenceDate,
        ),
      ),
    );
  }

  group('AttendanceListScreen Widget Tests', () {
    testWidgets('unauthorized user sees AccessRestrictedScreen', (
      tester,
    ) async {
      await tester.pumpWidget(buildTestWidget(user: unauthorizedUser));
      await tester.pumpAndSettle();

      expect(find.byType(AccessRestrictedScreen), findsOneWidget);
      expect(find.byKey(const Key('attendance_list_scaffold')), findsNothing);
    });

    testWidgets('authorized user sees attendance list and seeded records', (
      tester,
    ) async {
      await tester.pumpWidget(buildTestWidget(user: hrViewerUser));
      await tester.pumpAndSettle();

      expect(find.byKey(const Key('attendance_list_scaffold')), findsOneWidget);
      expect(find.text('Attendance Management'), findsOneWidget);
      expect(find.byKey(const Key('attendance_search_field')), findsOneWidget);
      expect(
        find.byKey(const Key('attendance_view_mode_toggle')),
        findsOneWidget,
      );
    });

    testWidgets('search filters attendance records', (tester) async {
      await tester.pumpWidget(buildTestWidget(user: adminUser));
      await tester.pumpAndSettle();

      await tester.enterText(
        find.byKey(const Key('attendance_search_field')),
        'casual leave',
      );
      await tester.pumpAndSettle();

      expect(find.byType(AttendanceStatusBadge), findsOneWidget);
      expect(find.text('emp_1'), findsOneWidget);
      expect(find.text('emp_2'), findsNothing);
    });

    testWidgets('status filter chips filter records', (tester) async {
      await tester.pumpWidget(buildTestWidget(user: adminUser));
      await tester.pumpAndSettle();

      final absentChip = find.byKey(const Key('attendance_filter_chip_Absent'));
      expect(absentChip, findsOneWidget);
      await tester.tap(absentChip);
      await tester.pumpAndSettle();

      expect(find.byType(AttendanceStatusBadge), findsOneWidget);
      expect(find.text('emp_2'), findsOneWidget);
      expect(find.text('emp_1'), findsNothing);
    });

    testWidgets(
      'switching to calendar view displays calendar grid and month header',
      (tester) async {
        await tester.pumpWidget(buildTestWidget(user: adminUser));
        await tester.pumpAndSettle();

        // Tap Calendar segment in toggle
        final calendarSegment = find.text('Calendar');
        expect(calendarSegment, findsOneWidget);
        await tester.tap(calendarSegment);
        await tester.pumpAndSettle();

        expect(find.byKey(const Key('calendar_month_title')), findsOneWidget);
        expect(find.text('September 2026'), findsOneWidget);
        expect(
          find.byKey(const Key('calendar_prev_month_button')),
          findsOneWidget,
        );
        expect(
          find.byKey(const Key('calendar_next_month_button')),
          findsOneWidget,
        );
      },
    );

    testWidgets('desktop view renders DataTable (width >= 600px)', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(1200, 800);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      await tester.pumpWidget(
        buildTestWidget(user: adminUser, size: const Size(1200, 800)),
      );
      await tester.pumpAndSettle();

      expect(
        find.byKey(const Key('attendance_desktop_table_scroll')),
        findsOneWidget,
      );
      expect(find.byType(DataTable), findsOneWidget);
    });

    testWidgets('mobile view renders ListView cards (width < 600px)', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(400, 800);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      await tester.pumpWidget(
        buildTestWidget(user: adminUser, size: const Size(400, 800)),
      );
      await tester.pumpAndSettle();

      expect(find.byKey(const Key('attendance_mobile_list')), findsOneWidget);
    });

    testWidgets('tapping Details button opens AttendanceDetailsDialog', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(1200, 800);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      await tester.pumpWidget(
        buildTestWidget(user: adminUser, size: const Size(1200, 800)),
      );
      await tester.pumpAndSettle();

      final detailsBtn = find.text('Details').first;
      await tester.ensureVisible(detailsBtn);
      await tester.tap(detailsBtn);
      await tester.pumpAndSettle();

      expect(find.byType(AttendanceDetailsDialog), findsOneWidget);
      expect(
        find.byKey(const Key('attendance_details_dialog')),
        findsOneWidget,
      );
      expect(find.text('Attendance Details'), findsOneWidget);

      await tester.tap(
        find.byKey(const Key('attendance_details_close_button')),
      );
      await tester.pumpAndSettle();

      expect(find.byType(AttendanceDetailsDialog), findsNothing);
    });

    testWidgets(
      'quick date scope, sort toggle, and calendar clear tools work together',
      (tester) async {
        await tester.pumpWidget(
          buildTestWidget(
            user: adminUser,
            referenceDate: DateTime.utc(2026, 9, 24),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.text('Showing 12 of 12 records'), findsOneWidget);
        expect(find.byKey(const Key('attendance_date_range_button')), findsOneWidget);

        // Filter to selected reference date
        await tester.tap(find.byKey(const Key('attendance_date_chip_selected')));
        await tester.pumpAndSettle();
        expect(find.text('Showing 2 of 12 records'), findsOneWidget);

        // Switch to Calendar while selected date is active
        await tester.tap(find.text('Calendar'));
        await tester.pumpAndSettle();
        expect(find.text('Records for 2026-09-24'), findsOneWidget);
        expect(find.byKey(const Key('calendar_clear_day_button')), findsOneWidget);

        // Clear day filter inside calendar view
        final clearDayBtn = find.byKey(const Key('calendar_clear_day_button'));
        await tester.ensureVisible(clearDayBtn);
        await tester.pumpAndSettle();
        await tester.tap(clearDayBtn);
        await tester.pumpAndSettle();
        expect(find.text('All Filtered Records'), findsOneWidget);
        expect(find.text('Showing 12 of 12 records'), findsOneWidget);

        // Switch back to List and toggle sort order
        final listSegment = find.text('List');
        await tester.ensureVisible(listSegment);
        await tester.pumpAndSettle();
        await tester.tap(listSegment);
        await tester.pumpAndSettle();
        final sortBtn = find.byKey(const Key('attendance_sort_button'));
        await tester.ensureVisible(sortBtn);
        await tester.pumpAndSettle();
        expect(find.text('Newest first'), findsOneWidget);
        await tester.tap(sortBtn);
        await tester.pumpAndSettle();
        expect(find.text('Oldest first'), findsOneWidget);
      },
    );

    testWidgets('calendar stays compact on desktop and mobile viewports', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(1200, 800);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      await tester.pumpWidget(
        buildTestWidget(user: adminUser, size: const Size(1200, 800)),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.text('Calendar'));
      await tester.pumpAndSettle();

      final calendarSize = tester.getSize(
        find.byKey(const Key('attendance_calendar_panel')),
      );
      expect(calendarSize.width, lessThanOrEqualTo(400));
      expect(calendarSize.height, lessThanOrEqualTo(380));
      expect(find.text('All Filtered Records'), findsOneWidget);
    });

    testWidgets(
      'admin can add future leave from Attendance Management and viewer cannot',
      (tester) async {
        final employeeRepo = MockEmployeeRepository();
        await tester.pumpWidget(
          buildTestWidget(user: hrViewerUser, employeeRepository: employeeRepo),
        );
        await tester.pumpAndSettle();
        expect(find.byKey(const Key('attendance_list_add_button')), findsNothing);

        await tester.pumpWidget(
          buildTestWidget(
            user: adminUser,
            employeeRepository: employeeRepo,
            referenceDate: DateTime.utc(2027, 8, 15),
          ),
        );
        await tester.pumpAndSettle();

        final addBtn = find.byKey(const Key('attendance_list_add_button'));
        expect(addBtn, findsOneWidget);
        await tester.tap(addBtn);
        await tester.pumpAndSettle();

        expect(find.byType(ManualAttendanceScreen), findsOneWidget);

        await tester.tap(find.byKey(const Key('manual_attendance_employee')));
        await tester.pumpAndSettle();
        await tester.tap(find.textContaining('Alice Johnson').last);
        await tester.pumpAndSettle();

        await tester.tap(find.byKey(const Key('manual_attendance_status')));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Leave').last);
        await tester.pumpAndSettle();

        await tester.enterText(
          find.byKey(const Key('manual_attendance_reason')),
          'Planned family leave',
        );
        final submit = find.byKey(const Key('manual_attendance_submit'));
        await tester.ensureVisible(submit);
        await tester.tap(submit);
        await tester.pumpAndSettle();

        expect(find.byType(AttendanceListScreen), findsOneWidget);
        expect(find.text('2027-08-15'), findsOneWidget);
        expect(find.text('On Leave'), findsWidgets);
      },
    );
  });
}
