import 'package:material_ui/material_ui.dart';

import '../../../../core/config/app_config.dart';
import '../../../../core/logging/crm_logger.dart';
import '../../../auth/domain/entities/current_user.dart';
import '../../../auth/presentation/screens/access_restricted_screen.dart';
import '../../../payroll/presentation/screens/payroll_home_screen.dart';
import '../../../payroll/shared/domain/payroll_access_policy.dart';
import '../../domain/entities/employee.dart';
import '../../domain/policies/hr_access_policy.dart';
import '../../domain/repositories/attendance_repository.dart';
import '../../domain/repositories/employee_document_repository.dart';
import '../../domain/repositories/employee_kpi_repository.dart';
import '../../domain/repositories/employee_repository.dart';
import '../widgets/hr_feature_card.dart';
import '../widgets/hr_page_header.dart';
import '../widgets/hr_responsive_grid.dart';
import '../widgets/hr_section_card.dart';
import 'attendance_home_screen.dart';
import 'employee_directory_screen.dart';
import 'employee_kpi_list_screen.dart';
import 'hr_documents_dashboard_screen.dart';

/// Central HR & Payroll Module Dashboard / Main Feature Grid screen.
///
/// Implements the enterprise interaction model:
/// HR / Payroll → Main Feature Grid → Feature-Specific Grid / Overview → Detailed View
class HrHomeScreen extends StatefulWidget {
  final AppConfig appConfig;
  final CurrentUser user;
  final EmployeeRepository repository;
  final EmployeeDocumentRepository documentRepository;
  final AttendanceRepository attendanceRepository;
  final EmployeeKpiRepository kpiRepository;

  const HrHomeScreen({
    super.key,
    this.appConfig = AppConfig.development,
    required this.user,
    required this.repository,
    required this.documentRepository,
    required this.attendanceRepository,
    required this.kpiRepository,
  });

  @override
  State<HrHomeScreen> createState() => _HrHomeScreenState();
}

class _HrHomeScreenState extends State<HrHomeScreen> {
  int _refreshToken = 0;

  void _refreshSummary() {
    if (mounted) {
      setState(() => _refreshToken++);
    }
  }

  @override
  Widget build(BuildContext context) {
    final user = widget.user;
    // Route guard: Access restricted if not authorized for HR module or records
    if (!HrAccessPolicy.canAccessModule(user)) {
      return const AccessRestrictedScreen();
    }

    if (!HrAccessPolicy.canEnter(user)) {
      return const AccessRestrictedScreen();
    }

    return Scaffold(
      key: const Key('hr_home_scaffold'),
      appBar: AppBar(
        title: const Text('Human Resources'),
        actions: [
          if (HrAccessPolicy.canViewHrRecords(user))
            IconButton(
              key: const Key('hr_home_refresh_button'),
              tooltip: 'Refresh workforce summary',
              onPressed: _refreshSummary,
              icon: const Icon(Icons.refresh),
            ),
        ],
      ),
      body: SingleChildScrollView(
        key: const Key('hr_home_scroll_view'),
        padding: const EdgeInsets.symmetric(horizontal: 16.0, vertical: 12.0),
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 1200),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                HrPageHeader(
                  title: 'HR & Payroll Management',
                  subtitle:
                      'Manage employee directory, daily attendance, performance metrics, and payroll records.',
                  tag: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 3,
                    ),
                    decoration: BoxDecoration(
                      color: Theme.of(
                        context,
                      ).colorScheme.primaryContainer.withValues(alpha: 0.5),
                      borderRadius: BorderRadius.circular(6),
                    ),
                    child: Text(
                      'Enterprise Module',
                      style: Theme.of(context).textTheme.labelSmall?.copyWith(
                        color: Theme.of(context).colorScheme.onPrimaryContainer,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                if (HrAccessPolicy.canViewHrRecords(user)) ...[
                  _HrWorkforceSummaryStrip(
                    repository: widget.repository,
                    refreshToken: _refreshToken,
                  ),
                  const SizedBox(height: 16),
                ],
                _buildMainGrid(context),
                const SizedBox(height: 24),
                _buildQuickOverview(context),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildMainGrid(BuildContext context) {
    final user = widget.user;
    final appConfig = widget.appConfig;
    final canViewPayroll =
        appConfig.isPayrollEnabled(PayrollFeature.foundations) &&
        PayrollAccessPolicy.canEnter(user);

    return HrResponsiveGrid(
      key: const Key('hr_main_feature_grid'),
      spacing: 16,
      runSpacing: 16,
      children: [
        if (HrAccessPolicy.canViewHrRecords(user))
          HrFeatureCard(
            key: const Key('hr_feature_card_employees'),
            title: 'Employees',
            description: 'Employee directory, profiles, roles, and status',
            icon: Icons.people_outline,
            metric: 'Directory & Profiles',
            onTap: () {
              Navigator.of(context)
                  .push(
                    MaterialPageRoute(
                      builder: (_) => EmployeeDirectoryScreen(
                        user: user,
                        repository: widget.repository,
                        documentRepository: widget.documentRepository,
                        attendanceRepository: widget.attendanceRepository,
                        kpiRepository: widget.kpiRepository,
                      ),
                    ),
                  )
                  .then((_) => _refreshSummary());
            },
          ),
        if (HrAccessPolicy.canViewHrRecords(user))
          HrFeatureCard(
            key: const Key('hr_feature_card_attendance'),
            title: 'Attendance',
            description: 'Daily logs, check-in/out, calendar & history',
            icon: Icons.calendar_month_outlined,
            metric: 'Logs & Calendar',
            onTap: () {
              Navigator.of(context)
                  .push(
                    MaterialPageRoute(
                      builder: (_) => AttendanceHomeScreen(
                        user: user,
                        repository: widget.attendanceRepository,
                        employeeRepository: widget.repository,
                      ),
                    ),
                  )
                  .then((_) => _refreshSummary());
            },
          ),
        if (HrAccessPolicy.canViewHrRecords(user) ||
            HrAccessPolicy.canManagePerformance(user))
          HrFeatureCard(
            key: const Key('hr_feature_card_kpi'),
            title: 'Performance (KPI)',
            description: 'Quarterly goals, target tracking, and evaluations',
            icon: Icons.assessment_outlined,
            metric: 'Goals & Appraisals',
            onTap: () {
              Navigator.of(context)
                  .push(
                    MaterialPageRoute(
                      builder: (_) => EmployeeKpiListScreen(
                        user: user,
                        kpiRepository: widget.kpiRepository,
                        employeeRepository: widget.repository,
                      ),
                    ),
                  )
                  .then((_) => _refreshSummary());
            },
          ),
        if (HrAccessPolicy.canViewDocuments(user))
          HrFeatureCard(
            key: const Key('hr_feature_card_documents'),
            title: 'Documents',
            description: 'Agreements, identity verification & compliance',
            icon: Icons.folder_shared_outlined,
            metric: 'Files & Compliance',
            onTap: () {
              Navigator.of(context)
                  .push(
                    MaterialPageRoute(
                      builder: (_) => HrDocumentsDashboardScreen(
                        user: user,
                        employeeRepository: widget.repository,
                        documentRepository: widget.documentRepository,
                      ),
                    ),
                  )
                  .then((_) => _refreshSummary());
            },
          ),
        if (canViewPayroll)
          HrFeatureCard(
            key: const Key('hr_feature_card_payroll'),
            title: 'Payroll',
            description: 'Compensation structures, disbursement & tax details',
            icon: Icons.payments_outlined,
            metric: 'Compensation Structure',
            badge: 'Authorized',
            onTap: () => _showPayrollOverview(context),
          ),
      ],
    );
  }

  Widget _buildQuickOverview(BuildContext context) {
    final user = widget.user;
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;

    return HrSectionCard(
      title: 'Module Capabilities & Operational Scope',
      icon: Icons.info_outline,
      children: [
        Text(
          'The HR & Payroll module provides end-to-end workforce lifecycle management. Access permissions are strictly managed by your assigned CRM role.',
          style: theme.textTheme.bodyMedium?.copyWith(
            color: colorScheme.onSurfaceVariant,
          ),
        ),
        const SizedBox(height: 14),
        Wrap(
          spacing: 12,
          runSpacing: 8,
          children: [
            _buildCapabilityChip(
              context,
              'Workforce Directory',
              Icons.badge_outlined,
            ),
            _buildCapabilityChip(
              context,
              'Punch Regularization',
              Icons.access_time_outlined,
            ),
            _buildCapabilityChip(
              context,
              'Goal Appraisals',
              Icons.trending_up_outlined,
            ),
            _buildCapabilityChip(
              context,
              'Document Storage',
              Icons.file_present_outlined,
            ),
            if (HrAccessPolicy.canViewPayroll(user))
              _buildCapabilityChip(
                context,
                'Payroll Audit',
                Icons.account_balance_wallet_outlined,
              ),
          ],
        ),
      ],
    );
  }

  Widget _buildCapabilityChip(
    BuildContext context,
    String label,
    IconData icon,
  ) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: colorScheme.surfaceContainerHighest.withValues(alpha: 0.4),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: colorScheme.outlineVariant),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 14, color: colorScheme.primary),
          const SizedBox(width: 6),
          Flexible(
            child: Text(
              label,
              style: theme.textTheme.labelMedium?.copyWith(
                fontWeight: FontWeight.w600,
              ),
              overflow: TextOverflow.ellipsis,
            ),
          ),
        ],
      ),
    );
  }

  void _showPayrollOverview(BuildContext context) {
    final user = widget.user;
    final appConfig = widget.appConfig;
    if (appConfig.isPayrollEnabled(PayrollFeature.foundations)) {
      Navigator.of(context)
          .push(
            MaterialPageRoute(
              builder: (_) => PayrollHomeScreen(user: user, config: appConfig),
            ),
          )
          .then((_) => _refreshSummary());
      return;
    }
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: colorScheme.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (modalContext) {
        return Padding(
          padding: const EdgeInsets.fromLTRB(24, 20, 24, 32),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Center(
                child: Container(
                  width: 40,
                  height: 4,
                  decoration: BoxDecoration(
                    color: colorScheme.outlineVariant,
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
              ),
              const SizedBox(height: 16),
              Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(8),
                    decoration: BoxDecoration(
                      color: colorScheme.primaryContainer,
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Icon(
                      Icons.payments_outlined,
                      color: colorScheme.onPrimaryContainer,
                      size: 22,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Payroll & Compensation',
                          style: theme.textTheme.titleMedium?.copyWith(
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        Text(
                          'Enterprise Salary Summary & Policy',
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: colorScheme.onSurfaceVariant,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const Divider(height: 28),
              Text(
                'Compensation Overview',
                style: theme.textTheme.titleSmall?.copyWith(
                  fontWeight: FontWeight.bold,
                ),
              ),
              const SizedBox(height: 10),
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: colorScheme.surfaceContainerHighest.withValues(
                    alpha: 0.3,
                  ),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: colorScheme.outlineVariant),
                ),
                child: Column(
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Flexible(
                          child: Text(
                            'Disbursement Frequency',
                            style: theme.textTheme.bodyMedium?.copyWith(
                              color: colorScheme.onSurfaceVariant,
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Text(
                          'Monthly (30 Days)',
                          style: theme.textTheme.bodyMedium?.copyWith(
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Flexible(
                          child: Text(
                            'Salary Structure',
                            style: theme.textTheme.bodyMedium?.copyWith(
                              color: colorScheme.onSurfaceVariant,
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Text(
                          'Base + Allowances',
                          style: theme.textTheme.bodyMedium?.copyWith(
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Flexible(
                          child: Text(
                            'Currency',
                            style: theme.textTheme.bodyMedium?.copyWith(
                              color: colorScheme.onSurfaceVariant,
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Text(
                          'INR (₹)',
                          style: theme.textTheme.bodyMedium?.copyWith(
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Flexible(
                          child: Text(
                            'Compliance & Tax Filing',
                            style: theme.textTheme.bodyMedium?.copyWith(
                              color: colorScheme.onSurfaceVariant,
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Text(
                          'Standard Deductions',
                          style: theme.textTheme.bodyMedium?.copyWith(
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 16),
              Text(
                'Note: Individual salary details and payslips are linked to employee profiles and confidential self-service records.',
                style: theme.textTheme.bodySmall?.copyWith(
                  color: colorScheme.onSurfaceVariant,
                  fontStyle: FontStyle.italic,
                ),
              ),
              const SizedBox(height: 20),
              Align(
                alignment: Alignment.centerRight,
                child: ElevatedButton(
                  onPressed: () => Navigator.of(modalContext).pop(),
                  child: const Text('Close'),
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}

class _HrWorkforceSummaryStrip extends StatefulWidget {
  final EmployeeRepository repository;
  final int refreshToken;

  const _HrWorkforceSummaryStrip({
    required this.repository,
    required this.refreshToken,
  });

  @override
  State<_HrWorkforceSummaryStrip> createState() =>
      _HrWorkforceSummaryStripState();
}

class _HrWorkforceSummaryStripState extends State<_HrWorkforceSummaryStrip> {
  late Future<List<Employee>> _employeesFuture;

  @override
  void initState() {
    super.initState();
    _employeesFuture = _safeLoad();
  }

  @override
  void didUpdateWidget(covariant _HrWorkforceSummaryStrip oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.refreshToken != oldWidget.refreshToken ||
        widget.repository != oldWidget.repository) {
      _employeesFuture = _safeLoad();
    }
  }

  Future<List<Employee>> _safeLoad() async {
    try {
      return await widget.repository.getEmployees();
    } catch (error, stackTrace) {
      CrmLogger.warning(
        'HrHomeScreen',
        'Failed to load HR workforce summary metrics',
        error,
        stackTrace,
      );
      return const <Employee>[];
    }
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<List<Employee>>(
      future: _employeesFuture,
      builder: (context, snapshot) {
        final employees = snapshot.data;
        if (employees == null || employees.isEmpty) {
          return const SizedBox.shrink();
        }
        final activeCount = employees.where((e) => e.isActive).length;
        final deptCount = employees
            .map((e) => (e.department ?? '').trim())
            .where((d) => d.isNotEmpty)
            .toSet()
            .length;
        final colorScheme = Theme.of(context).colorScheme;
        return Wrap(
          key: const Key('hr_workforce_summary_strip'),
          spacing: 10,
          runSpacing: 8,
          children: [
            _SummaryPill(
              icon: Icons.groups_outlined,
              label: 'Total Staff',
              valueText: '${employees.length}',
              color: colorScheme.primary,
            ),
            _SummaryPill(
              icon: Icons.verified_user_outlined,
              label: 'Active Staff',
              valueText: '$activeCount',
              color: colorScheme.tertiary,
            ),
            _SummaryPill(
              icon: Icons.apartment_outlined,
              label: 'Departments',
              valueText: '$deptCount',
              color: colorScheme.secondary,
            ),
          ],
        );
      },
    );
  }
}

class _SummaryPill extends StatelessWidget {
  final IconData icon;
  final String label;
  final String valueText;
  final Color color;

  const _SummaryPill({
    required this.icon,
    required this.label,
    required this.valueText,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: colorScheme.surfaceContainerLow,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: colorScheme.outlineVariant),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 16, color: color),
          const SizedBox(width: 8),
          Text(
            '$label: ',
            style: theme.textTheme.labelMedium?.copyWith(
              color: colorScheme.onSurfaceVariant,
            ),
          ),
          Text(
            valueText,
            style: theme.textTheme.labelLarge?.copyWith(
              fontWeight: FontWeight.bold,
              color: colorScheme.onSurface,
            ),
          ),
        ],
      ),
    );
  }
}
