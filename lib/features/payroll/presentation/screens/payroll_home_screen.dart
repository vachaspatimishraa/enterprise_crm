import 'package:material_ui/material_ui.dart';

import '../../../../core/config/app_config.dart';
import '../../../auth/domain/entities/current_user.dart';
import '../../../auth/domain/policies/crm_permissions.dart';
import '../../../auth/presentation/screens/access_restricted_screen.dart';
import '../../shared/domain/payroll_access_policy.dart';
import '../navigation/payroll_routes.dart';
import '../widgets/payroll_shell.dart';

class PayrollHomeScreen extends StatelessWidget {
  final CurrentUser user;
  final AppConfig config;

  const PayrollHomeScreen({
    super.key,
    required this.user,
    required this.config,
  });

  @override
  Widget build(BuildContext context) {
    if (!config.isPayrollEnabled(PayrollFeature.foundations) ||
        !PayrollAccessPolicy.canEnter(user)) {
      return const AccessRestrictedScreen();
    }

    final destinations = <_PayrollDestination>[
      const _PayrollDestination('Overview', Icons.dashboard_outlined, true),
      _PayrollDestination(
        'Configuration',
        Icons.settings_outlined,
        config.isPayrollEnabled(PayrollFeature.configuration) &&
            PayrollAccessPolicy.has(user, CrmPermissions.payrollConfigManage),
        route: PayrollRoutes.configuration,
      ),
      _PayrollDestination(
        'Employee compensation',
        Icons.badge_outlined,
        config.isPayrollEnabled(PayrollFeature.employeeCompensation) &&
            PayrollAccessPolicy.has(user, CrmPermissions.payrollSalaryView),
        route: PayrollRoutes.compensation,
      ),
      _PayrollDestination(
        'Payroll inputs',
        Icons.input_outlined,
        config.isPayrollEnabled(PayrollFeature.inputs) &&
            PayrollAccessPolicy.has(user, CrmPermissions.payrollRunCreate),
        route: PayrollRoutes.inputs,
      ),
      _PayrollDestination(
        'Pay runs',
        Icons.playlist_add_check_outlined,
        config.isPayrollEnabled(PayrollFeature.payRuns) &&
            PayrollAccessPolicy.has(user, CrmPermissions.payrollRunView),
        route: PayrollRoutes.runs,
      ),
      _PayrollDestination(
        'Payslips',
        Icons.receipt_long_outlined,
        config.isPayrollEnabled(PayrollFeature.payslips) &&
            PayrollAccessPolicy.has(user, CrmPermissions.payrollPayslipViewAll),
        route: PayrollRoutes.payslips,
      ),
      _PayrollDestination(
        'Payments',
        Icons.account_balance_outlined,
        config.isPayrollEnabled(PayrollFeature.payments) &&
            PayrollAccessPolicy.has(user, CrmPermissions.payrollPaymentRelease),
        route: PayrollRoutes.payments,
      ),
      _PayrollDestination(
        'Reports',
        Icons.assessment_outlined,
        config.isPayrollEnabled(PayrollFeature.reports) &&
            PayrollAccessPolicy.has(user, CrmPermissions.payrollReportsView),
        route: PayrollRoutes.reports,
      ),
    ];

    return PayrollShell(
      user: user,
      config: config,
      selectedRoute: PayrollRoutes.home,
      title: 'Payroll',
      body: KeyedSubtree(
        key: const Key('payroll_home_screen'),
        child: _Overview(destinations: destinations),
      ),
    );
  }
}

class _Overview extends StatelessWidget {
  final List<_PayrollDestination> destinations;
  const _Overview({required this.destinations});

  static String _descriptionFor(String label) {
    switch (label) {
      case 'Configuration':
        return 'Pay groups, salary components, statutory deductions & periods';
      case 'Employee compensation':
        return 'CTC structures, pay revisions, and salary components';
      case 'Payroll inputs':
        return 'Variable pay, overtime, attendance & adjustment batches';
      case 'Pay runs':
        return 'Calculate, review, lock, and finalize payroll cycles';
      case 'Payslips':
        return 'Generate, preview, and distribute employee payslips';
      case 'Payments':
        return 'Release bank payouts and reconcile disbursement status';
      case 'Reports':
        return 'Statutory registers, bank files, and payroll summaries';
      default:
        return 'Manage payroll operations';
    }
  }

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;

    return ListView(
      padding: const EdgeInsets.all(24),
      children: [
        Text(
          'Payroll workspace',
          style: textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.bold),
        ),
        const SizedBox(height: 8),
        Text(
          'Secure payroll foundations are enabled. Additional modules appear as each release phase is activated.',
          style: textTheme.bodyMedium?.copyWith(
            color: colorScheme.onSurfaceVariant,
          ),
        ),
        const SizedBox(height: 24),
        Wrap(
          spacing: 14,
          runSpacing: 14,
          children: [
            for (final destination in destinations.skip(1))
              SizedBox(
                width: 280,
                child: Card(
                  elevation: 0,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                    side: BorderSide(
                      color: destination.enabled
                          ? colorScheme.outlineVariant
                          : colorScheme.outlineVariant.withValues(alpha: 0.5),
                    ),
                  ),
                  child: InkWell(
                    borderRadius: BorderRadius.circular(14),
                    onTap: destination.enabled && destination.route != null
                        ? () => Navigator.of(
                            context,
                          ).pushReplacementNamed(destination.route!)
                        : null,
                    child: Padding(
                      padding: const EdgeInsets.all(16),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Container(
                                padding: const EdgeInsets.all(10),
                                decoration: BoxDecoration(
                                  color: destination.enabled
                                      ? colorScheme.primaryContainer.withValues(
                                          alpha: 0.7,
                                        )
                                      : colorScheme.surfaceContainerHighest,
                                  borderRadius: BorderRadius.circular(10),
                                ),
                                child: Icon(
                                  destination.icon,
                                  size: 20,
                                  color: destination.enabled
                                      ? colorScheme.onPrimaryContainer
                                      : colorScheme.onSurfaceVariant,
                                ),
                              ),
                              const Spacer(),
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 10,
                                  vertical: 4,
                                ),
                                decoration: BoxDecoration(
                                  color: destination.enabled
                                      ? colorScheme.primaryContainer
                                      : colorScheme.surfaceContainerHighest,
                                  borderRadius: BorderRadius.circular(999),
                                ),
                                child: Text(
                                  destination.enabled
                                      ? 'Available'
                                      : 'Not enabled',
                                  style: textTheme.labelSmall?.copyWith(
                                    color: destination.enabled
                                        ? colorScheme.onPrimaryContainer
                                        : colorScheme.onSurfaceVariant,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 14),
                          Text(
                            destination.label,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: textTheme.titleMedium?.copyWith(
                              fontWeight: FontWeight.w700,
                              color: destination.enabled
                                  ? colorScheme.onSurface
                                  : colorScheme.onSurfaceVariant,
                            ),
                          ),
                          const SizedBox(height: 6),
                          Text(
                            _descriptionFor(destination.label),
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: textTheme.bodySmall?.copyWith(
                              color: colorScheme.onSurfaceVariant,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
          ],
        ),
      ],
    );
  }
}

class _PayrollDestination {
  final String label;
  final IconData icon;
  final bool enabled;
  final String? route;
  const _PayrollDestination(this.label, this.icon, this.enabled, {this.route});
}
