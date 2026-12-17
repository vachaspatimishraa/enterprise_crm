import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/config/app_config.dart';
import '../../../../core/localization/crm_localizations.dart';
import '../../../../core/logging/crm_logger.dart';
import '../../../approvals/data/repositories/mock_approval_repository.dart';
import '../../../approvals/domain/entities/approval_request.dart';
import '../../../approvals/domain/entities/approval_status.dart';
import '../../../approvals/domain/policies/approvals_access_policy.dart';
import '../../../approvals/domain/repositories/approval_repository.dart';
import '../../../approvals/presentation/screens/approval_detail_screen.dart';
import '../../../approvals/presentation/screens/approvals_workspace_screen.dart';
import '../../../auth/domain/entities/crm_module.dart';
import '../../../auth/domain/entities/current_user.dart';
import '../../../auth/domain/policies/access_policy.dart';
import '../../../auth/domain/repositories/auth_repository.dart';
import '../../../auth/domain/repositories/user_lead_link_repository.dart';
import '../../../auth/presentation/bloc/auth_cubit.dart';
import '../../../auth/presentation/bloc/auth_state.dart';
import '../../../calling/domain/entities/follow_up_status.dart';
import '../../../calling/domain/entities/lead_follow_up.dart';
import '../../../calling/domain/repositories/lead_call_activity_repository.dart';
import '../../../calling/domain/repositories/lead_follow_up_repository.dart';
import '../../../calling/presentation/screens/user_calling_workspace_screen.dart';
import '../../../dispatch/data/repositories/mock_dispatch_repository.dart';
import '../../../dispatch/domain/repositories/dispatch_repository.dart';
import '../../../dispatch/presentation/screens/dispatch_details_screen.dart';
import '../../../dispatch/presentation/screens/dispatch_workspace_screen.dart';
import '../../../hr/data/repositories/mock_attendance_repository.dart';
import '../../../hr/data/repositories/mock_employee_document_repository.dart';
import '../../../hr/data/repositories/mock_employee_kpi_repository.dart';
import '../../../hr/data/repositories/mock_employee_repository.dart';
import '../../../hr/domain/repositories/attendance_repository.dart';
import '../../../hr/domain/repositories/employee_document_repository.dart';
import '../../../hr/domain/repositories/employee_kpi_repository.dart';
import '../../../hr/domain/repositories/employee_repository.dart';
import '../../../hr/presentation/screens/employee_details_screen.dart';
import '../../../hr/presentation/screens/hr_home_screen.dart';
import '../../../inventory/data/repositories/mock_inventory_repository.dart';
import '../../../inventory/domain/repositories/inventory_repository.dart';
import '../../../inventory/presentation/screens/inventory_item_details_screen.dart';
import '../../../inventory/presentation/screens/inventory_workspace_screen.dart';
import '../../../leads/domain/entities/lead.dart';
import '../../../leads/domain/entities/lead_query.dart';
import '../../../leads/domain/policies/lead_access_policy.dart';
import '../../../leads/domain/repositories/lead_repository.dart';
import '../../../notifications/presentation/cubit/notification_cubit.dart';
import '../../../purchase/data/repositories/mock_purchase_repository.dart';
import '../../../purchase/domain/repositories/purchase_repository.dart';
import '../../../purchase/presentation/screens/purchase_details_screen.dart';
import '../../../purchase/presentation/screens/purchase_workspace_screen.dart';
import '../../../user_management/domain/repositories/user_management_repository.dart';
import '../../../vendors/data/repositories/mock_vendor_repository.dart';
import '../../../vendors/domain/repositories/vendor_repository.dart';
import '../../../vendors/presentation/screens/vendor_details_screen.dart';
import '../../../vendors/presentation/screens/vendor_workspace_screen.dart';
import '../widgets/crm_app_header.dart';
import '../widgets/crm_module_card.dart';
import '../widgets/dashboard_overview_sections.dart';
import '../widgets/global_command_palette_dialog.dart';
import 'module_placeholder_screen.dart';
import 'user_lead_details_screen.dart';
import 'user_lead_placeholder_screen.dart';

class _UserPulseMetrics {
  final int? assignedLeads;
  final int? pendingFollowUps;
  final int? pendingApprovals;

  const _UserPulseMetrics({
    this.assignedLeads,
    this.pendingFollowUps,
    this.pendingApprovals,
  });

  bool get hasAny =>
      assignedLeads != null ||
      pendingFollowUps != null ||
      pendingApprovals != null;
}

/// Dynamic User Dashboard rendering only the modules assigned to the user,
/// paired with a live role-scoped workspace pulse and Global Command Palette.
///
/// Administrative sections (e.g. Users & Access) are strictly excluded.
class UserDashboardScreen extends StatefulWidget {
  final AppConfig appConfig;
  final CurrentUser user;
  final VoidCallback onLogout;
  final UserLeadLinkRepository userLeadLinkRepository;
  final LeadRepository leadRepository;
  final LeadCallActivityRepository callActivityRepository;
  final LeadFollowUpRepository leadFollowUpRepository;
  final EmployeeRepository? employeeRepository;
  final EmployeeDocumentRepository? employeeDocumentRepository;
  final AttendanceRepository? attendanceRepository;
  final EmployeeKpiRepository? employeeKpiRepository;
  final InventoryRepository? inventoryRepository;
  final DispatchRepository? dispatchRepository;
  final PurchaseRepository? purchaseRepository;
  final VendorRepository? vendorRepository;
  final ApprovalRepository? approvalRepository;
  final NotificationCubit? notificationCubit;
  final AuthRepository? authRepository;
  final UserManagementRepository? userManagementRepository;
  final bool embeddedInShell;
  final ValueChanged<CrmModule>? onNavigateToModule;

  const UserDashboardScreen({
    super.key,
    this.appConfig = AppConfig.development,
    required this.user,
    required this.onLogout,
    required this.userLeadLinkRepository,
    required this.leadRepository,
    required this.callActivityRepository,
    required this.leadFollowUpRepository,
    this.employeeRepository,
    this.employeeDocumentRepository,
    this.attendanceRepository,
    this.employeeKpiRepository,
    this.inventoryRepository,
    this.dispatchRepository,
    this.purchaseRepository,
    this.vendorRepository,
    this.approvalRepository,
    this.notificationCubit,
    this.authRepository,
    this.userManagementRepository,
    this.embeddedInShell = false,
    this.onNavigateToModule,
  });

  @override
  State<UserDashboardScreen> createState() => _UserDashboardScreenState();
}

class _UserDashboardScreenState extends State<UserDashboardScreen> {
  _UserPulseMetrics _pulse = const _UserPulseMetrics();
  List<Lead> _recentAssignedLeads = const [];
  List<LeadFollowUp> _upcomingFollowUps = const [];
  List<ApprovalRequest> _pendingApprovalsList = const [];

  @override
  void initState() {
    super.initState();
    _loadUserPulse();
  }

  Future<void> _loadUserPulse() async {
    int? assignedLeads;
    int? pendingFollowUps;
    int? pendingApprovals;
    List<Lead> recentAssignedLeads = const [];
    List<LeadFollowUp> upcomingFollowUps = const [];
    List<ApprovalRequest> pendingApprovalsList = const [];

    final tasks = <Future<void>>[];

    final canAccessLeads =
        AccessPolicy.canAccessModule(widget.user, CrmModule.leadManagement) &&
        LeadAccessPolicy.canViewAssigned(widget.user);
    final canAccessCalling =
        AccessPolicy.canAccessModule(widget.user, CrmModule.calling);

    if (canAccessLeads || canAccessCalling) {
      tasks.add(() async {
        try {
          final link = await widget.userLeadLinkRepository
              .getLinkForUser(widget.user.id);
          final linkedId = link?.leadAssigneeId;
          if (linkedId != null && linkedId.isNotEmpty) {
            final page = await widget.leadRepository.getLeads(
              LeadQuery(assignedUserId: linkedId, pageSize: 100),
            );
            if (canAccessLeads) {
              assignedLeads = page.totalItems;
              recentAssignedLeads = page.items.take(5).toList(growable: false);
            }
            if (canAccessCalling && page.items.isNotEmpty) {
              final followUps = await widget.leadFollowUpRepository
                  .getFollowUpsForLeadIds(page.items.map((l) => l.id).toSet());
              final pending = followUps
                  .where((f) => f.status == FollowUpStatus.pending)
                  .toList()
                ..sort((a, b) => a.scheduledAt.compareTo(b.scheduledAt));
              pendingFollowUps = pending.length;
              upcomingFollowUps = pending.take(5).toList(growable: false);
            }
          }
        } catch (e, st) {
          CrmLogger.warning(
            'UserDashboard',
            'Failed to load user lead/follow-up pulse',
            e,
            st,
          );
        }
      }());
    }

    if (widget.approvalRepository != null &&
        ApprovalsAccessPolicy.canAccessModule(widget.user)) {
      tasks.add(() async {
        try {
          final pending = await widget.approvalRepository!.getApprovals(
            status: ApprovalStatus.pending,
          );
          pendingApprovals = pending.length;
          pendingApprovalsList = pending.take(4).toList(growable: false);
        } catch (e, st) {
          CrmLogger.warning(
            'UserDashboard',
            'Failed to load pending approvals',
            e,
            st,
          );
        }
      }());
    }

    if (tasks.isEmpty) return;
    await Future.wait(tasks);
    if (!mounted) return;
    setState(() {
      _pulse = _UserPulseMetrics(
        assignedLeads: assignedLeads,
        pendingFollowUps: pendingFollowUps,
        pendingApprovals: pendingApprovals,
      );
      _recentAssignedLeads = recentAssignedLeads;
      _upcomingFollowUps = upcomingFollowUps;
      _pendingApprovalsList = pendingApprovalsList;
    });
  }

  void _openModule(BuildContext context, CrmModule module) {
    if (widget.onNavigateToModule != null) {
      widget.onNavigateToModule!(module);
      return;
    }
    if (module == CrmModule.leadManagement) {
      Navigator.of(context)
          .push(
            MaterialPageRoute(
              builder: (_) => UserLeadPlaceholderScreen(
                user: widget.user,
                linkRepository: widget.userLeadLinkRepository,
                leadRepository: widget.leadRepository,
                callActivityRepository: widget.callActivityRepository,
                leadFollowUpRepository: widget.leadFollowUpRepository,
              ),
            ),
          )
          .then((_) => _loadUserPulse());
    } else if (module == CrmModule.calling) {
      Navigator.of(context)
          .push(
            MaterialPageRoute(
              builder: (_) => UserCallingWorkspaceScreen(
                user: widget.user,
                leadRepository: widget.leadRepository,
                linkRepository: widget.userLeadLinkRepository,
                callActivityRepository: widget.callActivityRepository,
                leadFollowUpRepository: widget.leadFollowUpRepository,
              ),
            ),
          )
          .then((_) => _loadUserPulse());
    } else if (module == CrmModule.hrPayroll) {
      final employees = widget.employeeRepository ?? MockEmployeeRepository();
      final documents =
          widget.employeeDocumentRepository ?? MockEmployeeDocumentRepository();
      final attendance =
          widget.attendanceRepository ?? MockAttendanceRepository();
      final kpis = widget.employeeKpiRepository ?? MockEmployeeKpiRepository();
      Navigator.of(context).push(
        MaterialPageRoute(
          builder: (_) => HrHomeScreen(
            user: widget.user,
            appConfig: widget.appConfig,
            repository: employees,
            documentRepository: documents,
            attendanceRepository: attendance,
            kpiRepository: kpis,
          ),
        ),
      );
    } else if (module == CrmModule.inventory) {
      AuthCubit? authCubit;
      try {
        authCubit = context.read<AuthCubit?>();
      } catch (e, st) {
        CrmLogger.debug('UserDashboard', 'AuthCubit optional lookup: $e $st');
      }

      CurrentUser? currentInventoryUser() {
        if (authCubit == null || authCubit.isClosed) {
          return null;
        }
        final state = authCubit.state;
        return state is AuthAuthenticated ? state.user : null;
      }

      Widget screen = InventoryWorkspaceScreen(
        user: widget.user,
        repository: widget.inventoryRepository ?? MockInventoryRepository(),
        currentUserProvider: currentInventoryUser,
      );

      if (authCubit != null) {
        screen = BlocProvider<AuthCubit>.value(value: authCubit, child: screen);
      }

      Navigator.of(context).push(MaterialPageRoute(builder: (_) => screen));
    } else if (module == CrmModule.dispatch) {
      Navigator.of(context).push(
        MaterialPageRoute(
          builder: (_) => DispatchWorkspaceScreen(
            user: widget.user,
            repository: widget.dispatchRepository ?? MockDispatchRepository(),
          ),
        ),
      );
    } else if (module == CrmModule.purchase) {
      Navigator.of(context).push(
        MaterialPageRoute(
          builder: (_) => PurchaseWorkspaceScreen(
            user: widget.user,
            repository: widget.purchaseRepository ?? MockPurchaseRepository(),
          ),
        ),
      );
    } else if (module == CrmModule.vendorManagement) {
      Navigator.of(context).push(
        MaterialPageRoute(
          builder: (_) => VendorWorkspaceScreen(
            user: widget.user,
            repository: widget.vendorRepository ?? MockVendorRepository(),
            purchaseRepository: widget.purchaseRepository,
          ),
        ),
      );
    } else if (module == CrmModule.approvalsNotifications) {
      Navigator.of(context)
          .push(
            MaterialPageRoute(
              builder: (_) => ApprovalsWorkspaceScreen(
                user: widget.user,
                repository: widget.approvalRepository ?? MockApprovalRepository(),
              ),
            ),
          )
          .then((_) => _loadUserPulse());
    } else {
      Navigator.of(context).push(
        MaterialPageRoute(
          builder: (_) =>
              ModulePlaceholderScreen(module: module, user: widget.user),
        ),
      );
    }
  }

  void _openCommandPalette(BuildContext context) {
    GlobalCommandPaletteDialog.show(
      context,
      user: widget.user,
      onOpenModule: (module) => _openModule(context, module),
      leadRepository: widget.leadRepository,
      inventoryRepository: widget.inventoryRepository,
      purchaseRepository: widget.purchaseRepository,
      vendorRepository: widget.vendorRepository,
      dispatchRepository: widget.dispatchRepository,
      approvalRepository: widget.approvalRepository,
      employeeRepository: widget.employeeRepository,
      onSelectLead: (lead) {
        Navigator.of(context).push(
          MaterialPageRoute(
            builder: (_) => UserLeadDetailsScreen(
              leadId: lead.id,
              user: widget.user,
              leadRepository: widget.leadRepository,
              linkRepository: widget.userLeadLinkRepository,
              callActivityRepository: widget.callActivityRepository,
              leadFollowUpRepository: widget.leadFollowUpRepository,
            ),
          ),
        );
      },
      onSelectInventoryItem: widget.inventoryRepository == null
          ? null
          : (summary) {
              Navigator.of(context).push(
                MaterialPageRoute(
                  builder: (_) => InventoryItemDetailsScreen(
                    user: widget.user,
                    repository: widget.inventoryRepository!,
                    itemId: summary.item.id,
                  ),
                ),
              );
            },
      onSelectPurchaseOrder: widget.purchaseRepository == null
          ? null
          : (po) {
              Navigator.of(context).push(
                MaterialPageRoute(
                  builder: (_) => PurchaseDetailsScreen(
                    purchaseOrderId: po.id,
                    user: widget.user,
                    repository: widget.purchaseRepository!,
                  ),
                ),
              );
            },
      onSelectVendor: widget.vendorRepository == null
          ? null
          : (vendor) {
              Navigator.of(context).push(
                MaterialPageRoute(
                  builder: (_) => VendorDetailsScreen(
                    initialVendor: vendor,
                    repository: widget.vendorRepository!,
                    purchaseRepository: widget.purchaseRepository,
                  ),
                ),
              );
            },
      onSelectDispatch: widget.dispatchRepository == null
          ? null
          : (dispatch) {
              Navigator.of(context).push(
                MaterialPageRoute(
                  builder: (_) => DispatchDetailsScreen(
                    dispatchId: dispatch.id,
                    user: widget.user,
                    repository: widget.dispatchRepository!,
                  ),
                ),
              );
            },
      onSelectApproval: widget.approvalRepository == null
          ? null
          : (req) {
              Navigator.of(context).push(
                MaterialPageRoute(
                  builder: (_) => ApprovalDetailScreen(
                    requestId: req.id,
                    user: widget.user,
                    repository: widget.approvalRepository!,
                  ),
                ),
              );
            },
      onSelectEmployee:
          (widget.employeeRepository == null ||
                  widget.employeeDocumentRepository == null ||
                  widget.attendanceRepository == null ||
                  widget.employeeKpiRepository == null)
              ? null
              : (emp) {
                  Navigator.of(context).push(
                    MaterialPageRoute(
                      builder: (_) => EmployeeDetailsScreen(
                        user: widget.user,
                        employeeId: emp.id,
                        repository: widget.employeeRepository!,
                        documentRepository: widget.employeeDocumentRepository!,
                        attendanceRepository: widget.attendanceRepository!,
                        kpiRepository: widget.employeeKpiRepository!,
                      ),
                    ),
                  );
                },
    );
  }

  String? _badgeForModule(CrmModule module) {
    switch (module) {
      case CrmModule.leadManagement:
        final count = _pulse.assignedLeads;
        if (count != null && count > 0) return '$count assigned';
        return null;
      case CrmModule.calling:
        final followUps = _pulse.pendingFollowUps;
        if (followUps != null && followUps > 0) return '$followUps due';
        return null;
      case CrmModule.approvalsNotifications:
        final pending = _pulse.pendingApprovals;
        if (pending != null && pending > 0) return '$pending pending';
        return null;
      default:
        return null;
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final width = MediaQuery.of(context).size.width;

    final crossAxisCount = width < 600
        ? 1
        : width < 1000
            ? 2
            : 3;

    // Filter modules to only those assigned to the current user
    final assignedModules = CrmModule.values
        .where((module) => widget.user.modules.contains(module))
        .toList();

    final bodyContent = SingleChildScrollView(
      padding: EdgeInsets.symmetric(
        horizontal: width < 400 ? 14.0 : 24.0,
        vertical: 20.0,
      ),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 1200),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
                            Text(
                              'USER DASHBOARD',
                              style: theme.textTheme.headlineSmall?.copyWith(
                                fontWeight: FontWeight.bold,
                                letterSpacing: 0.5,
                              ),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              'Welcome, ${widget.user.displayName}. Access your assigned enterprise workspaces below.',
                              style: theme.textTheme.bodyMedium?.copyWith(
                                color: colorScheme.onSurfaceVariant,
                              ),
                            ),

                            if (_pulse.hasAny) ...[
                              const SizedBox(height: 18),
                              Container(
                                key: const Key('user_live_pulse_strip'),
                                width: double.infinity,
                                padding: const EdgeInsets.all(14),
                                decoration: BoxDecoration(
                                  color: colorScheme.surfaceContainerLow,
                                  borderRadius: BorderRadius.circular(14),
                                  border: Border.all(
                                    color: colorScheme.outlineVariant
                                        .withValues(alpha: 0.7),
                                  ),
                                ),
                                child: Wrap(
                                  spacing: 12,
                                  runSpacing: 12,
                                  children: [
                                    if (_pulse.assignedLeads != null)
                                      _UserPulsePill(
                                        icon: Icons.assignment_ind_outlined,
                                        label: 'My Leads',
                                        value: '${_pulse.assignedLeads}',
                                        color: const Color(0xFF7C3AED),
                                        onTap: () => _openModule(
                                          context,
                                          CrmModule.leadManagement,
                                        ),
                                      ),
                                    if (_pulse.pendingFollowUps != null)
                                      _UserPulsePill(
                                        icon: Icons.phone_callback_outlined,
                                        label: 'Follow-ups Due',
                                        value: '${_pulse.pendingFollowUps}',
                                        color: const Color(0xFF0284C7),
                                        onTap: () => _openModule(
                                          context,
                                          CrmModule.calling,
                                        ),
                                      ),
                                    if (_pulse.pendingApprovals != null)
                                      _UserPulsePill(
                                        icon: Icons.verified_outlined,
                                        label: 'Pending Approvals',
                                        value: '${_pulse.pendingApprovals}',
                                        color: const Color(0xFFD97706),
                                        onTap: () => _openModule(
                                          context,
                                          CrmModule.approvalsNotifications,
                                        ),
                                      ),
                                  ],
                                ),
                              ),
                            ],

                            const SizedBox(height: 28),

                            // Section Header
                            Row(
                              children: [
                                Flexible(
                                  child: Text(
                                    'ASSIGNED MODULES',
                                    style: theme.textTheme.titleSmall?.copyWith(
                                      fontWeight: FontWeight.bold,
                                      color: colorScheme.primary,
                                      letterSpacing: 0.5,
                                    ),
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                ),
                                const SizedBox(width: 8),
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 8,
                                    vertical: 2,
                                  ),
                                  decoration: BoxDecoration(
                                    color: colorScheme.primaryContainer,
                                    borderRadius: BorderRadius.circular(10),
                                  ),
                                  child: Text(
                                    '${assignedModules.length}',
                                    style: theme.textTheme.labelSmall?.copyWith(
                                      color: colorScheme.onPrimaryContainer,
                                      fontWeight: FontWeight.bold,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 16),

                            if (assignedModules.isEmpty)
                              Card(
                                key: const Key('user_no_modules_card'),
                                elevation: 0,
                                color: colorScheme.surfaceContainerHighest
                                    .withValues(alpha: 0.5),
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(12),
                                  side: BorderSide(
                                    color: colorScheme.outlineVariant,
                                  ),
                                ),
                                child: Padding(
                                  padding: const EdgeInsets.all(24.0),
                                  child: Center(
                                    child: Column(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        const Text(
                                          'No modules have been assigned to your account.',
                                          key: Key('user_no_modules_message'),
                                        ),
                                        const SizedBox(height: 4),
                                        Text(
                                          'No modules are currently assigned to this account.',
                                          style: theme.textTheme.bodySmall
                                              ?.copyWith(
                                            color: colorScheme.onSurfaceVariant,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                              )
                            else
                              GridView.builder(
                                key: const Key('user_assigned_modules_grid'),
                                shrinkWrap: true,
                                physics: const NeverScrollableScrollPhysics(),
                                gridDelegate:
                                    SliverGridDelegateWithFixedCrossAxisCount(
                                  crossAxisCount: crossAxisCount,
                                  crossAxisSpacing: 16,
                                  mainAxisSpacing: 16,
                                  mainAxisExtent: 164,
                                ),
                                itemCount: assignedModules.length,
                                itemBuilder: (context, index) {
                                  final module = assignedModules[index];
                                  return CrmModuleCard(
                                    module: module,
                                    badgeLabel: _badgeForModule(module),
                                    onTap: () => _openModule(context, module),
                                  );
                                },
                              ),
                          ],
                        ),
                      ),
                    ),
                  );

    if (widget.embeddedInShell) {
      return _buildEmbeddedOverview(context, theme, colorScheme, width);
    }

    return CallbackShortcuts(
      bindings: {
        const SingleActivator(LogicalKeyboardKey.keyK, control: true): () =>
            _openCommandPalette(context),
        const SingleActivator(LogicalKeyboardKey.keyK, meta: true): () =>
            _openCommandPalette(context),
      },
      child: Focus(
        autofocus: false,
        child: Scaffold(
          body: SafeArea(
            child: Column(
              children: [
                CrmAppHeader(
                  user: widget.user,
                  onLogout: widget.onLogout,
                  userManagementRepository: widget.userManagementRepository,
                  authRepository: widget.authRepository,
                  notificationCubit: widget.notificationCubit,
                  approvalRepository: widget.approvalRepository,
                  onOpenCommandPalette: () => _openCommandPalette(context),
                ),
                Expanded(child: bodyContent),
              ],
            ),
          ),
        ),
      ),
    );
  }

  void _openDirectUserWorkspace(BuildContext context, CrmModule module) {
    if (module == CrmModule.leadManagement) {
      Navigator.of(context)
          .push(
            MaterialPageRoute(
              builder: (_) => UserLeadPlaceholderScreen(
                user: widget.user,
                linkRepository: widget.userLeadLinkRepository,
                leadRepository: widget.leadRepository,
                callActivityRepository: widget.callActivityRepository,
                leadFollowUpRepository: widget.leadFollowUpRepository,
              ),
            ),
          )
          .then((_) => _loadUserPulse());
      return;
    }
    if (module == CrmModule.calling) {
      Navigator.of(context)
          .push(
            MaterialPageRoute(
              builder: (_) => UserCallingWorkspaceScreen(
                user: widget.user,
                leadRepository: widget.leadRepository,
                linkRepository: widget.userLeadLinkRepository,
                callActivityRepository: widget.callActivityRepository,
                leadFollowUpRepository: widget.leadFollowUpRepository,
              ),
            ),
          )
          .then((_) => _loadUserPulse());
      return;
    }
    if (module == CrmModule.approvalsNotifications) {
      Navigator.of(context)
          .push(
            MaterialPageRoute(
              builder: (_) => ApprovalsWorkspaceScreen(
                user: widget.user,
                repository:
                    widget.approvalRepository ?? MockApprovalRepository(),
              ),
            ),
          )
          .then((_) => _loadUserPulse());
      return;
    }
    _openModule(context, module);
  }

  Widget _buildEmbeddedOverview(
    BuildContext context,
    ThemeData theme,
    ColorScheme colorScheme,
    double width,
  ) {
    final l10n = CrmLocalizations.of(context);
    final canAccessLeads =
        AccessPolicy.canAccessModule(widget.user, CrmModule.leadManagement);
    final canAccessCalling =
        AccessPolicy.canAccessModule(widget.user, CrmModule.calling);
    final canAccessApprovals =
        ApprovalsAccessPolicy.canAccessModule(widget.user);

    final kpis = <DashboardKpiCardData>[
      if (canAccessLeads)
        DashboardKpiCardData(
          title: l10n.assignedLeads,
          value: '${_pulse.assignedLeads ?? 0}',
          subtitle: 'Active leads in your pipeline',
          icon: Icons.leaderboard_outlined,
          color: const Color(0xFF7C3AED),
          onTap: () =>
              _openDirectUserWorkspace(context, CrmModule.leadManagement),
        ),
      if (canAccessCalling)
        DashboardKpiCardData(
          title: 'Pending Follow-Ups',
          value: '${_pulse.pendingFollowUps ?? 0}',
          subtitle: 'Scheduled outreach callbacks',
          icon: Icons.phone_callback_outlined,
          color: const Color(0xFF0284C7),
          badgeText:
              (_pulse.pendingFollowUps ?? 0) > 0 ? 'DUE' : 'CAUGHT UP',
          onTap: () => _openDirectUserWorkspace(context, CrmModule.calling),
        ),
      if (canAccessApprovals && widget.approvalRepository != null)
        DashboardKpiCardData(
          title: l10n.pendingApprovals,
          value: '${_pulse.pendingApprovals ?? 0}',
          subtitle: 'Requests awaiting action',
          icon: Icons.fact_check_outlined,
          color: const Color(0xFFD97706),
          onTap: () => _openDirectUserWorkspace(
            context,
            CrmModule.approvalsNotifications,
          ),
        ),
    ];

    final panels = <Widget>[
      if (canAccessLeads)
        LeadsAttentionPanel(
          title: 'My Assigned Leads',
          emptyMessage: 'No leads are currently assigned to your account.',
          leads: _recentAssignedLeads,
          onViewAll: () =>
              _openDirectUserWorkspace(context, CrmModule.leadManagement),
          onTapLead: (lead) {
            Navigator.of(context)
                .push(
                  MaterialPageRoute(
                    builder: (_) => UserLeadDetailsScreen(
                      leadId: lead.id,
                      user: widget.user,
                      leadRepository: widget.leadRepository,
                      linkRepository: widget.userLeadLinkRepository,
                      callActivityRepository: widget.callActivityRepository,
                      leadFollowUpRepository: widget.leadFollowUpRepository,
                    ),
                  ),
                )
                .then((_) => _loadUserPulse());
          },
        ),
      if (canAccessCalling)
        UpcomingFollowUpsPanel(
          followUps: _upcomingFollowUps,
          onViewAll: () => _openDirectUserWorkspace(context, CrmModule.calling),
          onTapFollowUp: (followUp) {
            Navigator.of(context)
                .push(
                  MaterialPageRoute(
                    builder: (_) => UserLeadDetailsScreen(
                      leadId: followUp.leadId,
                      user: widget.user,
                      leadRepository: widget.leadRepository,
                      linkRepository: widget.userLeadLinkRepository,
                      callActivityRepository: widget.callActivityRepository,
                      leadFollowUpRepository: widget.leadFollowUpRepository,
                    ),
                  ),
                )
                .then((_) => _loadUserPulse());
          },
        ),
      if (canAccessApprovals && widget.approvalRepository != null)
        PendingApprovalsQueuePanel(
          approvals: _pendingApprovalsList,
          onViewAll: () => _openDirectUserWorkspace(
            context,
            CrmModule.approvalsNotifications,
          ),
          onTapApproval: (req) {
            Navigator.of(context)
                .push(
                  MaterialPageRoute(
                    builder: (_) => ApprovalDetailScreen(
                      requestId: req.id,
                      user: widget.user,
                      repository: widget.approvalRepository!,
                    ),
                  ),
                )
                .then((_) => _loadUserPulse());
          },
        ),
    ];

    final isTwoColumn = width >= 960 && panels.length >= 2;

    return SingleChildScrollView(
      padding: EdgeInsets.symmetric(
        horizontal: width < 400 ? 14.0 : 24.0,
        vertical: 20.0,
      ),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 1200),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          l10n.userDashboard,
                          style: theme.textTheme.headlineSmall?.copyWith(
                            fontWeight: FontWeight.bold,
                            letterSpacing: 0.5,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          'Welcome, ${widget.user.displayName}. Your daily focus, leads, and upcoming follow-ups.',
                          style: theme.textTheme.bodyMedium?.copyWith(
                            color: colorScheme.onSurfaceVariant,
                          ),
                        ),
                      ],
                    ),
                  ),
                  IconButton.outlined(
                    tooltip: 'Refresh Daily Focus',
                    icon: const Icon(Icons.refresh, size: 18),
                    onPressed: _loadUserPulse,
                  ),
                ],
              ),
              if (kpis.isNotEmpty) ...[
                const SizedBox(height: 20),
                DashboardKpiGrid(items: kpis),
              ],
              if (panels.isNotEmpty) ...[
                const SizedBox(height: 20),
                if (isTwoColumn)
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(child: panels[0]),
                      const SizedBox(width: 16),
                      Expanded(
                        child: Column(
                          children: [
                            for (var i = 1; i < panels.length; i++) ...[
                              if (i > 1) const SizedBox(height: 16),
                              panels[i],
                            ],
                          ],
                        ),
                      ),
                    ],
                  )
                else
                  Column(
                    children: [
                      for (var i = 0; i < panels.length; i++) ...[
                        if (i > 0) const SizedBox(height: 16),
                        panels[i],
                      ],
                    ],
                  ),
              ] else ...[
                const SizedBox(height: 24),
                DashboardSectionPanel(
                  title: 'Workspace Status',
                  icon: Icons.info_outline,
                  accentColor: colorScheme.primary,
                  child: const Text(
                    'Use the left-side navigation bar to open any of your assigned workspaces.',
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class _UserPulsePill extends StatelessWidget {
  final IconData icon;
  final String label;
  final String value;
  final Color color;
  final VoidCallback onTap;

  const _UserPulsePill({
    required this.icon,
    required this.label,
    required this.value,
    required this.color,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;

    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(12),
      child: Container(
        constraints: const BoxConstraints(minWidth: 160),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
        decoration: BoxDecoration(
          color: colorScheme.surfaceContainerLowest,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: colorScheme.outlineVariant),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: color.withValues(alpha: 0.14),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Icon(icon, size: 18, color: color),
            ),
            const SizedBox(width: 10),
            Flexible(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    value,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.w800,
                      height: 1.1,
                    ),
                  ),
                  Text(
                    label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.labelSmall?.copyWith(
                      color: colorScheme.onSurfaceVariant,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
