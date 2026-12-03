import 'package:material_ui/material_ui.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../../core/config/app_config.dart';
import '../../../../auth/domain/entities/current_user.dart';
import '../../../../auth/domain/policies/crm_permissions.dart';
import '../../../../auth/presentation/screens/access_restricted_screen.dart';
import '../../../presentation/widgets/payroll_shell.dart';
import '../../../shared/domain/payroll_access_policy.dart';
import '../../../shared/presentation/widgets/payroll_states.dart';
import '../bloc/payroll_configuration_cubit.dart';
import '../widgets/components_config_tab.dart';
import '../widgets/pay_groups_config_tab.dart';
import '../widgets/statutory_config_tab.dart';
import '../widgets/structures_config_tab.dart';

class PayrollConfigurationScreen extends StatelessWidget {
  final CurrentUser user;
  final int initialTab;
  final AppConfig config;

  const PayrollConfigurationScreen({
    super.key,
    required this.user,
    this.initialTab = 0,
    this.config = AppConfig.development,
  });

  @override
  Widget build(BuildContext context) {
    if (!PayrollAccessPolicy.has(user, CrmPermissions.payrollConfigManage)) {
      return const AccessRestrictedScreen();
    }
    return DefaultTabController(
      length: 4,
      initialIndex: initialTab.clamp(0, 3),
      child: PayrollShell(
        user: user,
        config: config,
        selectedRoute: _configurationRoute(initialTab),
        title: 'Payroll configuration',
        onRefresh: () => context.read<PayrollConfigurationCubit>().load(),
        appBarBottom: const TabBar(
          isScrollable: true,
          tabs: [
            Tab(text: 'Components'),
            Tab(text: 'Structures'),
            Tab(text: 'Statutory & Tax'),
            Tab(text: 'Pay groups'),
          ],
        ),
        body: KeyedSubtree(
          key: const Key('payroll_configuration_screen'),
          child:
              BlocConsumer<
                PayrollConfigurationCubit,
                PayrollConfigurationState
              >(
                listener: (context, state) {
                  if (state is PayrollConfigurationReady &&
                      state.message != null) {
                    ScaffoldMessenger.of(context)
                      ..hideCurrentSnackBar()
                      ..showSnackBar(
                        SnackBar(
                          content: Text(state.message!),
                          backgroundColor: state.isError
                              ? Theme.of(context).colorScheme.error
                              : null,
                        ),
                      );
                  }
                },
                builder: (context, state) => AnimatedSwitcher(
                  duration: const Duration(milliseconds: 220),
                  switchInCurve: Curves.easeOutCubic,
                  switchOutCurve: Curves.easeInCubic,
                  child: switch (state) {
                    PayrollConfigurationLoading() =>
                      const SingleChildScrollView(
                        key: ValueKey('payroll_config_loading'),
                        padding: EdgeInsets.all(20),
                        child: PayrollSkeleton(rows: 5),
                      ),
                    PayrollConfigurationFailure(:final message) =>
                      KeyedSubtree(
                        key: const ValueKey('payroll_config_failure'),
                        child: _FailureState(message: message),
                      ),
                    PayrollConfigurationReady(
                      :final data,
                      :final submitting,
                    ) =>
                      KeyedSubtree(
                        key: const ValueKey('payroll_config_ready'),
                        child: Stack(
                          children: [
                            TabBarView(
                              children: [
                                ComponentsConfigTab(
                                  data: data,
                                  submitting: submitting,
                                ),
                                StructuresConfigTab(
                                  data: data,
                                  submitting: submitting,
                                ),
                                StatutoryConfigTab(
                                  items: data.statutoryVersions,
                                  submitting: submitting,
                                ),
                                PayGroupsConfigTab(
                                  data: data,
                                  submitting: submitting,
                                ),
                              ],
                            ),
                            Positioned(
                              top: 0,
                              left: 0,
                              right: 0,
                              child: AnimatedSwitcher(
                                duration: const Duration(milliseconds: 180),
                                child: submitting
                                    ? const LinearProgressIndicator(
                                        key: ValueKey('payroll_config_progress'),
                                        minHeight: 3,
                                      )
                                    : const SizedBox.shrink(
                                        key: ValueKey('payroll_config_idle'),
                                      ),
                              ),
                            ),
                          ],
                        ),
                      ),
                  },
                ),
              ),
        ),
      ),
    );
  }
}

String _configurationRoute(int tab) => switch (tab.clamp(0, 3)) {
  1 => '/payroll/config/structures',
  2 => '/payroll/config/statutory',
  3 => '/payroll/config/pay-groups',
  _ => '/payroll/config/components',
};

class _FailureState extends StatelessWidget {
  final String message;
  const _FailureState({required this.message});

  @override
  Widget build(BuildContext context) => Center(
    child: Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        const Icon(Icons.error_outline, size: 40),
        const SizedBox(height: 12),
        Text(message),
        const SizedBox(height: 12),
        FilledButton(
          onPressed: () => context.read<PayrollConfigurationCubit>().load(),
          child: const Text('Retry'),
        ),
      ],
    ),
  );
}
