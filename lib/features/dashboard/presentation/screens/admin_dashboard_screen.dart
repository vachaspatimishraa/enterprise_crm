import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/config/app_config.dart';
import '../../../../core/localization/crm_localizations.dart';
import '../../../../core/logging/crm_logger.dart';
import '../../../approvals/data/repositories/mock_approval_repository.dart';
import '../../../approvals/domain/entities/approval_request.dart';
import '../../../approvals/domain/entities/approval_status.dart';
import '../../../approvals/domain/repositories/approval_repository.dart';
import '../../../approvals/presentation/screens/approval_detail_screen.dart';
import '../../../approvals/presentation/screens/approvals_workspace_screen.dart';
import '../../../auth/data/repositories/mock_user_lead_link_repository.dart';
import '../../../auth/domain/entities/crm_module.dart';
import '../../../auth/domain/entities/current_user.dart';
import '../../../auth/domain/repositories/auth_repository.dart';
import '../../../auth/domain/repositories/user_lead_link_repository.dart';
import '../../../auth/presentation/bloc/auth_cubit.dart';
import '../../../auth/presentation/bloc/auth_state.dart';
import '../../../calling/data/repositories/mock_lead_call_activity_repository.dart';
import '../../../calling/data/repositories/mock_lead_follow_up_repository.dart';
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
import '../../../inventory/domain/entities/inventory_item_summary.dart';
import '../../../inventory/domain/entities/inventory_query.dart';
import '../../../inventory/domain/entities/inventory_stock_status.dart';
import '../../../inventory/domain/repositories/inventory_repository.dart';
import '../../../inventory/presentation/screens/inventory_item_details_screen.dart';
import '../../../inventory/presentation/screens/inventory_workspace_screen.dart';
import '../../../leads/data/repositories/mock_lead_repository.dart';
import '../../../leads/domain/entities/lead.dart';
import '../../../leads/domain/entities/lead_query.dart';
import '../../../leads/domain/repositories/lead_repository.dart';
import '../../../leads/presentation/bloc/lead_list_cubit.dart';
import '../../../leads/presentation/screens/lead_details_screen.dart';
import '../../../leads/presentation/screens/lead_list_screen.dart';
import '../../../notifications/presentation/cubit/notification_cubit.dart';
import '../../../purchase/data/repositories/mock_purchase_repository.dart';
import '../../../purchase/domain/repositories/purchase_repository.dart';
import '../../../purchase/presentation/screens/purchase_details_screen.dart';
import '../../../purchase/presentation/screens/purchase_workspace_screen.dart';
import '../../../user_management/domain/repositories/user_management_repository.dart';
import '../../../user_management/presentation/screens/users_and_access_screen.dart';
import '../../../vendors/data/repositories/mock_vendor_repository.dart';
import '../../../vendors/domain/repositories/vendor_repository.dart';
import '../../../vendors/presentation/screens/vendor_details_screen.dart';
import '../../../vendors/presentation/screens/vendor_workspace_screen.dart';
import '../widgets/crm_app_header.dart';
import '../widgets/crm_module_card.dart';
import '../widgets/dashboard_overview_sections.dart';
import '../widgets/global_command_palette_dialog.dart';
import 'module_placeholder_screen.dart';

class _AdminPulseMetrics {
  final int? totalLeads;
  final int? unassignedLeads;
  final int? pendingApprovals;
  final int? lowOrOutStock;
  final int? pendingOrders;
  final int? activeDispatches;

  const _AdminPulseMetrics({
    this.totalLeads,
    this.unassignedLeads,
    this.pendingApprovals,
    this.lowOrOutStock,
    this.pendingOrders,
    this.activeDispatches,
  });

  bool get hasAny =>
      totalLeads != null ||
      pendingApprovals != null ||
      lowOrOutStock != null ||
      pendingOrders != null ||
      activeDispatches != null;
}

/// Global Admin Dashboard providing access to all 8 CRM business modules,
/// live enterprise operations KPIs, Global Command Palette (`Ctrl+K`),
/// and the Administration section.
class AdminDashboardScreen extends StatefulWidget {
  final AppConfig appConfig;
  final CurrentUser user;
  final VoidCallback onLogout;
  final VoidCallback onOpenLeadManagement;
  final InventoryRepository? inventoryRepository;
  final DispatchRepository? dispatchRepository;
  final AuthRepository? authRepository;
  final UserManagementRepository? userManagementRepository;
  final EmployeeRepository? employeeRepository;
  final EmployeeDocumentRepository? employeeDocumentRepository;
  final AttendanceRepository? attendanceRepository;
  final EmployeeKpiRepository? employeeKpiRepository;
  final PurchaseRepository? purchaseRepository;
  final VendorRepository? vendorRepository;
  final LeadRepository? leadRepository;
  final UserLeadLinkRepository? userLeadLinkRepository;
  final LeadCallActivityRepository? callActivityRepository;
  final LeadFollowUpRepository? leadFollowUpRepository;
  final ApprovalRepository? approvalRepository;
  final NotificationCubit? notificationCubit;
  final bool embeddedInShell;
  final ValueChanged<CrmModule>? onNavigateToModule;
  final VoidCallback? onNavigateToUsersAndAccess;

  const AdminDashboardScreen({
    super.key,
    this.appConfig = AppConfig.development,
    required this.user,
    required this.onLogout,
    required this.onOpenLeadManagement,
    this.inventoryRepository,
    this.dispatchRepository,
    this.authRepository,
    this.userManagementRepository,
    this.employeeRepository,
    this.employeeDocumentRepository,
    this.attendanceRepository,
    this.employeeKpiRepository,
    this.purchaseRepository,
    this.vendorRepository,
    this.leadRepository,
    this.userLeadLinkRepository,
    this.callActivityRepository,
    this.leadFollowUpRepository,
    this.approvalRepository,
    this.notificationCubit,
    this.embeddedInShell = false,
    this.onNavigateToModule,
    this.onNavigateToUsersAndAccess,
  });

  @override
  State<AdminDashboardScreen> createState() => _AdminDashboardScreenState();
}

class _AdminDashboardScreenState extends State<AdminDashboardScreen> {
  _AdminPulseMetrics _pulse = const _AdminPulseMetrics();
  List<ApprovalRequest> _pendingApprovalsList = const [];
  List<Lead> _attentionLeads = const [];
  List<InventoryItemSummary> _stockAlertItems = const [];
  int _totalInventoryItems = 0;

  @override
  void initState() {
    super.initState();
    _loadPulseMetrics();
  }

  Future<void> _loadPulseMetrics() async {
    int? totalLeads;
    int? unassignedLeads;
    int? pendingApprovals;
    int? lowOrOutStock;
    int? pendingOrders;
    int? activeDispatches;
    List<ApprovalRequest> pendingApprovalsList = const [];
    List<Lead> attentionLeads = const [];
    List<InventoryItemSummary> stockAlertItems = const [];
    int totalInventoryItems = 0;

    final tasks = <Future<void>>[];

    if (widget.leadRepository != null) {
      tasks.add(() async {
        try {
          final summary = await widget.leadRepository!.getLeadSummary();
          totalLeads = summary.totalLeads;
          unassignedLeads = summary.unassignedLeads;
          final page = await widget.leadRepository!.getLeads(
            const LeadQuery(pageSize: 25),
          );
          final unassigned = page.items.where((l) => !l.isAssigned).toList();
          attentionLeads =
              (unassigned.isNotEmpty ? unassigned : page.items)
                  .take(4)
                  .toList(growable: false);
        } catch (e, st) {
          CrmLogger.warning(
            'AdminDashboard',
            'Failed to load lead summary',
            e,
            st,
          );
        }
      }());
    }

    if (widget.approvalRepository != null) {
      tasks.add(() async {
        try {
          final pending = await widget.approvalRepository!.getApprovals(
            status: ApprovalStatus.pending,
          );
          pendingApprovals = pending.length;
          pendingApprovalsList = pending.take(4).toList(growable: false);
        } catch (e, st) {
          CrmLogger.warning(
            'AdminDashboard',
            'Failed to load approval summary',
            e,
            st,
          );
        }
      }());
    }

    if (widget.inventoryRepository != null) {
      tasks.add(() async {
        try {
          final page = await widget.inventoryRepository!.getItems(
            const InventoryQuery(pageSize: 50),
          );
          totalInventoryItems = page.totalItems;
          final alerts = page.items
              .where(
                (i) =>
                    i.stockStatus == InventoryStockStatus.lowStock ||
                    i.stockStatus == InventoryStockStatus.outOfStock,
              )
              .toList(growable: false);
          lowOrOutStock = alerts.length;
          stockAlertItems = alerts.take(4).toList(growable: false);
        } catch (e, st) {
          CrmLogger.warning(
            'AdminDashboard',
            'Failed to load inventory summary',
            e,
            st,
          );
        }
      }());
    }

    if (widget.purchaseRepository != null) {
      tasks.add(() async {
        try {
          final summary = await widget.purchaseRepository!.getSummary();
          pendingOrders = summary.pendingApprovalCount + summary.orderedCount;
        } catch (e, st) {
          CrmLogger.warning(
            'AdminDashboard',
            'Failed to load purchase summary',
            e,
            st,
          );
        }
      }());
    }

    if (widget.dispatchRepository != null) {
      tasks.add(() async {
        try {
          final summary = await widget.dispatchRepository!.getSummary();
          activeDispatches =
              summary.pendingCount +
              summary.inTransitCount +
              summary.outForDeliveryCount;
        } catch (e, st) {
          CrmLogger.warning(
            'AdminDashboard',
            'Failed to load dispatch summary',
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
      _pulse = _AdminPulseMetrics(
        totalLeads: totalLeads,
        unassignedLeads: unassignedLeads,
        pendingApprovals: pendingApprovals,
        lowOrOutStock: lowOrOutStock,
        pendingOrders: pendingOrders,
        activeDispatches: activeDispatches,
      );
      _pendingApprovalsList = pendingApprovalsList;
      _attentionLeads = attentionLeads;
      _stockAlertItems = stockAlertItems;
      _totalInventoryItems = totalInventoryItems;
    });
  }

  void _openModule(BuildContext context, CrmModule module) {
    if (widget.onNavigateToModule != null) {
      widget.onNavigateToModule!(module);
      return;
    }
    if (module == CrmModule.leadManagement) {
      widget.onOpenLeadManagement();
    } else if (module == CrmModule.hrPayroll) {
      final employees = widget.employeeRepository ?? MockEmployeeRepository();
      final documents =
          widget.employeeDocumentRepository ?? MockEmployeeDocumentRepository();
      final attendance =
          widget.attendanceRepository ?? MockAttendanceRepository();
      final kpis = widget.employeeKpiRepository ?? MockEmployeeKpiRepository();
      Navigator.of(context)
          .push(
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
          )
          .then((_) => _loadPulseMetrics());
    } else if (module == CrmModule.inventory) {
      AuthCubit? authCubit;
      try {
        authCubit = context.read<AuthCubit?>();
      } catch (e, st) {
        CrmLogger.debug('AdminDashboard', 'AuthCubit optional lookup: $e $st');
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

      Navigator.of(context)
          .push(MaterialPageRoute(builder: (_) => screen))
          .then((_) => _loadPulseMetrics());
    } else if (module == CrmModule.dispatch) {
      Navigator.of(context)
          .push(
            MaterialPageRoute(
              builder: (_) => DispatchWorkspaceScreen(
                user: widget.user,
                repository: widget.dispatchRepository ?? MockDispatchRepository(),
              ),
            ),
          )
          .then((_) => _loadPulseMetrics());
    } else if (module == CrmModule.purchase) {
      Navigator.of(context)
          .push(
            MaterialPageRoute(
              builder: (_) => PurchaseWorkspaceScreen(
                user: widget.user,
                repository: widget.purchaseRepository ?? MockPurchaseRepository(),
              ),
            ),
          )
          .then((_) => _loadPulseMetrics());
    } else if (module == CrmModule.calling) {
      Navigator.of(context).push(
        MaterialPageRoute(
          builder: (_) => UserCallingWorkspaceScreen(
            user: widget.user,
            leadRepository: widget.leadRepository ?? MockLeadRepository(),
            linkRepository:
                widget.userLeadLinkRepository ?? MockUserLeadLinkRepository(),
            callActivityRepository:
                widget.callActivityRepository ??
                MockLeadCallActivityRepository.seeded(),
            leadFollowUpRepository:
                widget.leadFollowUpRepository ??
                MockLeadFollowUpRepository.seeded(),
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
          .then((_) => _loadPulseMetrics());
    } else {
      Navigator.of(context).push(
        MaterialPageRoute(
          builder: (_) =>
              ModulePlaceholderScreen(module: module, user: widget.user),
        ),
      );
    }
  }

  void _openUsersAndAccess(BuildContext context) {
    if (widget.onNavigateToUsersAndAccess != null) {
      widget.onNavigateToUsersAndAccess!();
      return;
    }
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => UsersAndAccessScreen(
          user: widget.user,
          repository: widget.userManagementRepository,
        ),
      ),
    );
  }

  void _openCommandPalette(BuildContext context) {
    GlobalCommandPaletteDialog.show(
      context,
      user: widget.user,
      onOpenModule: (module) => _openModule(context, module),
      onOpenUsersAndAccess: () => _openUsersAndAccess(context),
      leadRepository: widget.leadRepository,
      inventoryRepository: widget.inventoryRepository,
      purchaseRepository: widget.purchaseRepository,
      vendorRepository: widget.vendorRepository,
      dispatchRepository: widget.dispatchRepository,
      approvalRepository: widget.approvalRepository,
      employeeRepository: widget.employeeRepository,
      onSelectLead: widget.leadRepository == null
          ? null
          : (lead) {
              Navigator.of(context).push(
                MaterialPageRoute(
                  builder: (_) => LeadDetailsScreen(
                    leadId: lead.id,
                    repository: widget.leadRepository!,
                    currentUser: widget.user,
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
        final unassigned = _pulse.unassignedLeads;
        if (unassigned != null && unassigned > 0) {
          return '$unassigned unassigned';
        }
        return null;
      case CrmModule.approvalsNotifications:
        final pending = _pulse.pendingApprovals;
        if (pending != null && pending > 0) {
          return '$pending pending';
        }
        return null;
      case CrmModule.inventory:
        final alerts = _pulse.lowOrOutStock;
        if (alerts != null && alerts > 0) {
          return '$alerts alerts';
        }
        return null;
      case CrmModule.purchase:
        final orders = _pulse.pendingOrders;
        if (orders != null && orders > 0) {
          return '$orders active';
        }
        return null;
      case CrmModule.dispatch:
        final active = _pulse.activeDispatches;
        if (active != null && active > 0) {
          return '$active in flight';
        }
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
            : 4;

    const allModules = CrmModule.values;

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
                            // Page Title & Role Badge
                            Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        'ADMIN DASHBOARD',
                                        style: theme.textTheme.headlineSmall
                                            ?.copyWith(
                                          fontWeight: FontWeight.bold,
                                          letterSpacing: 0.4,
                                        ),
                                      ),
                                      const SizedBox(height: 4),
                                      Text(
                                        'Full system access across all enterprise modules.',
                                        style: theme.textTheme.bodyMedium
                                            ?.copyWith(
                                          color: colorScheme.onSurfaceVariant,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                if (width >= 600)
                                  IconButton.outlined(
                                    key: const Key(
                                      'admin_dashboard_refresh_pulse',
                                    ),
                                    tooltip: 'Refresh Live Metrics',
                                    icon: const Icon(Icons.refresh, size: 18),
                                    onPressed: _loadPulseMetrics,
                                  ),
                              ],
                            ),

                            // Live Enterprise Pulse Strip
                            if (_pulse.hasAny) ...[
                              const SizedBox(height: 20),
                              _buildPulseStrip(context, theme, colorScheme),
                            ],

                            const SizedBox(height: 28),

                            // Business Modules Section Header
                            Row(
                              children: [
                                Flexible(
                                  child: Text(
                                    'BUSINESS MODULES',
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
                                    '${allModules.length}',
                                    style: theme.textTheme.labelSmall?.copyWith(
                                      color: colorScheme.onPrimaryContainer,
                                      fontWeight: FontWeight.bold,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 16),

                            // Business Modules Grid
                            GridView.builder(
                              key: const Key('admin_business_modules_grid'),
                              shrinkWrap: true,
                              physics: const NeverScrollableScrollPhysics(),
                              gridDelegate:
                                  SliverGridDelegateWithFixedCrossAxisCount(
                                crossAxisCount: crossAxisCount,
                                crossAxisSpacing: 16,
                                mainAxisSpacing: 16,
                                mainAxisExtent: 164,
                              ),
                              itemCount: allModules.length,
                              itemBuilder: (context, index) {
                                final module = allModules[index];
                                return CrmModuleCard(
                                  module: module,
                                  badgeLabel: _badgeForModule(module),
                                  onTap: () => _openModule(context, module),
                                );
                              },
                            ),
                            const SizedBox(height: 36),

                            // Administration Section Header
                            Text(
                              'ADMINISTRATION',
                              style: theme.textTheme.titleSmall?.copyWith(
                                fontWeight: FontWeight.bold,
                                color: colorScheme.secondary,
                                letterSpacing: 1.0,
                              ),
                            ),
                            const SizedBox(height: 16),

                            Wrap(
                              spacing: 16,
                              runSpacing: 16,
                              children: [
                                _AdminActionCard(
                                  key: const Key('admin_card_users_and_access'),
                                  width: crossAxisCount == 1
                                      ? double.infinity
                                      : 320,
                                  icon: Icons.admin_panel_settings_outlined,
                                  title: 'Users & Access',
                                  subtitle:
                                      'User creation, permissions, and credential control',
                                  accentColor: colorScheme.secondary,
                                  containerColor:
                                      colorScheme.secondaryContainer,
                                  onContainerColor:
                                      colorScheme.onSecondaryContainer,
                                  onTap: () => _openUsersAndAccess(context),
                                ),
                              ],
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

  void _openLeadList(
    BuildContext context, {
    LeadQuery initialQuery = const LeadQuery(),
  }) {
    final repo = widget.leadRepository ?? MockLeadRepository();
    final listCubit = LeadListCubit(repo, initialQuery: initialQuery);
    Navigator.of(context)
        .push(
          MaterialPageRoute(
            builder: (listContext) => LeadListScreen(
              cubit: listCubit,
              repository: repo,
              currentUser: widget.user,
              initialQuery: initialQuery,
              onViewLead: (lead) {
                Navigator.of(listContext).push(
                  MaterialPageRoute(
                    builder: (_) => LeadDetailsScreen(
                      leadId: lead.id,
                      repository: repo,
                      currentUser: widget.user,
                      onLeadAssigned: () => listCubit.refreshLeads(),
                    ),
                  ),
                );
              },
            ),
          ),
        )
        .then((_) {
          listCubit.close();
          _loadPulseMetrics();
        });
  }

  void _openDirectWorkspace(BuildContext context, CrmModule module) {
    if (module == CrmModule.leadManagement) {
      _openLeadList(context);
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
          .then((_) => _loadPulseMetrics());
      return;
    }
    if (module == CrmModule.inventory) {
      AuthCubit? authCubit;
      try {
        authCubit = context.read<AuthCubit?>();
      } catch (e, st) {
        CrmLogger.debug('AdminDashboard', 'AuthCubit optional lookup: $e $st');
      }
      CurrentUser? currentInventoryUser() {
        if (authCubit == null || authCubit.isClosed) return null;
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
      Navigator.of(context)
          .push(MaterialPageRoute(builder: (_) => screen))
          .then((_) => _loadPulseMetrics());
      return;
    }
    if (module == CrmModule.purchase) {
      Navigator.of(context)
          .push(
            MaterialPageRoute(
              builder: (_) => PurchaseWorkspaceScreen(
                user: widget.user,
                repository:
                    widget.purchaseRepository ?? MockPurchaseRepository(),
              ),
            ),
          )
          .then((_) => _loadPulseMetrics());
      return;
    }
    if (module == CrmModule.dispatch) {
      Navigator.of(context)
          .push(
            MaterialPageRoute(
              builder: (_) => DispatchWorkspaceScreen(
                user: widget.user,
                repository:
                    widget.dispatchRepository ?? MockDispatchRepository(),
              ),
            ),
          )
          .then((_) => _loadPulseMetrics());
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
    final kpis = <DashboardKpiCardData>[
      if (_pulse.totalLeads != null)
        DashboardKpiCardData(
          title: l10n.totalLeads,
          value: '${_pulse.totalLeads}',
          subtitle: '${_pulse.unassignedLeads ?? 0} ${l10n.unassignedLeads.toLowerCase()}',
          icon: Icons.leaderboard_outlined,
          color: const Color(0xFF7C3AED),
          badgeText: (_pulse.unassignedLeads ?? 0) > 0 ? 'NEEDS ASSIGN' : null,
          onTap: () => _openLeadList(context),
        ),
      if (_pulse.pendingApprovals != null)
        DashboardKpiCardData(
          title: l10n.pendingApprovals,
          value: '${_pulse.pendingApprovals}',
          subtitle: 'Requests awaiting sign-off',
          icon: Icons.fact_check_outlined,
          color: const Color(0xFFD97706),
          badgeText: (_pulse.pendingApprovals ?? 0) > 0 ? 'ACTION' : 'CLEAR',
          onTap: () => _openDirectWorkspace(
            context,
            CrmModule.approvalsNotifications,
          ),
        ),
      if (_pulse.lowOrOutStock != null)
        DashboardKpiCardData(
          title: l10n.stockAlerts,
          value: '${_pulse.lowOrOutStock}',
          subtitle: 'Low or out-of-stock SKUs',
          icon: Icons.inventory_2_outlined,
          color: (_pulse.lowOrOutStock ?? 0) > 0
              ? colorScheme.error
              : const Color(0xFF059669),
          badgeText: (_pulse.lowOrOutStock ?? 0) > 0 ? 'ALERT' : 'HEALTHY',
          onTap: () => _openDirectWorkspace(context, CrmModule.inventory),
        ),
      if (_pulse.pendingOrders != null)
        DashboardKpiCardData(
          title: l10n.openPurchases,
          value: '${_pulse.pendingOrders}',
          subtitle: 'Pending & ordered POs',
          icon: Icons.shopping_cart_outlined,
          color: const Color(0xFF4F46E5),
          onTap: () => _openDirectWorkspace(context, CrmModule.purchase),
        ),
      if (_pulse.activeDispatches != null)
        DashboardKpiCardData(
          title: l10n.activeDispatches,
          value: '${_pulse.activeDispatches}',
          subtitle: 'In transit & out for delivery',
          icon: Icons.local_shipping_outlined,
          color: const Color(0xFFEA580C),
          onTap: () => _openDirectWorkspace(context, CrmModule.dispatch),
        ),
    ];

    final approvalsPanel = PendingApprovalsQueuePanel(
      approvals: _pendingApprovalsList,
      onViewAll: () =>
          _openDirectWorkspace(context, CrmModule.approvalsNotifications),
      onTapApproval: (req) {
        if (widget.approvalRepository == null) return;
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
            .then((_) => _loadPulseMetrics());
      },
    );

    final leadsPanel = LeadsAttentionPanel(
      title: (_pulse.unassignedLeads ?? 0) > 0
          ? 'Unassigned Leads Queue'
          : 'Recent Leads',
      emptyMessage: 'No leads require immediate attention.',
      leads: _attentionLeads,
      onViewAll: () => _openLeadList(
        context,
        initialQuery: (_pulse.unassignedLeads ?? 0) > 0
            ? const LeadQuery(isAssigned: false)
            : const LeadQuery(),
      ),
      onTapLead: (lead) {
        if (widget.leadRepository == null) return;
        Navigator.of(context)
            .push(
              MaterialPageRoute(
                builder: (_) => LeadDetailsScreen(
                  leadId: lead.id,
                  repository: widget.leadRepository!,
                  currentUser: widget.user,
                ),
              ),
            )
            .then((_) => _loadPulseMetrics());
      },
    );

    final inventoryPanel = InventoryAlertsPanel(
      alerts: _stockAlertItems,
      onViewAll: () => _openDirectWorkspace(context, CrmModule.inventory),
      onTapItem: (summary) {
        if (widget.inventoryRepository == null) return;
        Navigator.of(context)
            .push(
              MaterialPageRoute(
                builder: (_) => InventoryItemDetailsScreen(
                  user: widget.user,
                  repository: widget.inventoryRepository!,
                  itemId: summary.item.id,
                ),
              ),
            )
            .then((_) => _loadPulseMetrics());
      },
    );

    final healthPanel = OperationsHealthPanel(
      totalLeads: _pulse.totalLeads ?? 0,
      unassignedLeads: _pulse.unassignedLeads ?? 0,
      totalInventoryItems: _totalInventoryItems,
      lowOrOutStockCount: _pulse.lowOrOutStock ?? 0,
      pendingApprovals: _pulse.pendingApprovals ?? 0,
    );

    final isTwoColumn = width >= 960;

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
                          l10n.adminDashboard,
                          style: theme.textTheme.headlineSmall?.copyWith(
                            fontWeight: FontWeight.bold,
                            letterSpacing: 0.4,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          'Real-time enterprise KPIs, action queues, and operational health.',
                          style: theme.textTheme.bodyMedium?.copyWith(
                            color: colorScheme.onSurfaceVariant,
                          ),
                        ),
                      ],
                    ),
                  ),
                  IconButton.outlined(
                    key: const Key('admin_dashboard_refresh_pulse'),
                    tooltip: 'Refresh Live Metrics',
                    icon: const Icon(Icons.refresh, size: 18),
                    onPressed: _loadPulseMetrics,
                  ),
                ],
              ),
              if (kpis.isNotEmpty) ...[
                const SizedBox(height: 20),
                DashboardKpiGrid(items: kpis),
              ],
              const SizedBox(height: 20),
              if (isTwoColumn)
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      child: Column(
                        children: [
                          approvalsPanel,
                          const SizedBox(height: 16),
                          inventoryPanel,
                        ],
                      ),
                    ),
                    const SizedBox(width: 16),
                    Expanded(
                      child: Column(
                        children: [
                          leadsPanel,
                          const SizedBox(height: 16),
                          healthPanel,
                        ],
                      ),
                    ),
                  ],
                )
              else ...[
                approvalsPanel,
                const SizedBox(height: 16),
                leadsPanel,
                const SizedBox(height: 16),
                inventoryPanel,
                const SizedBox(height: 16),
                healthPanel,
              ],
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildPulseStrip(
    BuildContext context,
    ThemeData theme,
    ColorScheme colorScheme,
  ) {
    final tiles = <Widget>[
      if (_pulse.totalLeads != null)
        _PulseMetricChip(
          key: const Key('admin_pulse_leads'),
          icon: Icons.leaderboard_outlined,
          label: 'Total Leads',
          value: '${_pulse.totalLeads}',
          sublabel: (_pulse.unassignedLeads ?? 0) > 0
              ? '${_pulse.unassignedLeads} unassigned'
              : 'All assigned',
          color: const Color(0xFF7C3AED),
          onTap: () => _openModule(context, CrmModule.leadManagement),
        ),
      if (_pulse.pendingApprovals != null)
        _PulseMetricChip(
          key: const Key('admin_pulse_approvals'),
          icon: Icons.verified_outlined,
          label: 'Pending Approvals',
          value: '${_pulse.pendingApprovals}',
          sublabel: 'Governance inbox',
          color: const Color(0xFFD97706),
          onTap: () => _openModule(context, CrmModule.approvalsNotifications),
        ),
      if (_pulse.lowOrOutStock != null)
        _PulseMetricChip(
          key: const Key('admin_pulse_inventory'),
          icon: Icons.inventory_2_outlined,
          label: 'Stock Alerts',
          value: '${_pulse.lowOrOutStock}',
          sublabel: 'Low or out of stock',
          color: const Color(0xFF059669),
          onTap: () => _openModule(context, CrmModule.inventory),
        ),
      if (_pulse.pendingOrders != null)
        _PulseMetricChip(
          key: const Key('admin_pulse_purchase'),
          icon: Icons.shopping_cart_outlined,
          label: 'Active POs',
          value: '${_pulse.pendingOrders}',
          sublabel: 'Pending / Ordered',
          color: const Color(0xFF4F46E5),
          onTap: () => _openModule(context, CrmModule.purchase),
        ),
      if (_pulse.activeDispatches != null)
        _PulseMetricChip(
          key: const Key('admin_pulse_dispatch'),
          icon: Icons.local_shipping_outlined,
          label: 'Active Dispatches',
          value: '${_pulse.activeDispatches}',
          sublabel: 'In logistics flow',
          color: const Color(0xFFEA580C),
          onTap: () => _openModule(context, CrmModule.dispatch),
        ),
    ];

    return Container(
      key: const Key('admin_live_pulse_strip'),
      width: double.infinity,
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: colorScheme.surfaceContainerLow,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: colorScheme.outlineVariant.withValues(alpha: 0.7),
        ),
      ),
      child: Wrap(
        spacing: 12,
        runSpacing: 12,
        children: tiles,
      ),
    );
  }
}

class _PulseMetricChip extends StatelessWidget {
  final IconData icon;
  final String label;
  final String value;
  final String sublabel;
  final Color color;
  final VoidCallback onTap;

  const _PulseMetricChip({
    super.key,
    required this.icon,
    required this.label,
    required this.value,
    required this.sublabel,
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
        constraints: const BoxConstraints(minWidth: 175),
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
            const SizedBox(width: 12),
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
                    style: theme.textTheme.labelMedium?.copyWith(
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  Text(
                    sublabel,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.labelSmall?.copyWith(
                      color: colorScheme.onSurfaceVariant,
                      fontSize: 10.5,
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

class _AdminActionCard extends StatelessWidget {
  final double width;
  final IconData icon;
  final String title;
  final String subtitle;
  final Color accentColor;
  final Color containerColor;
  final Color onContainerColor;
  final VoidCallback onTap;

  const _AdminActionCard({
    super.key,
    required this.width,
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.accentColor,
    required this.containerColor,
    required this.onContainerColor,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;

    return SizedBox(
      width: width,
      child: Card(
        elevation: 0,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(14),
          side: BorderSide(color: colorScheme.outlineVariant),
        ),
        color: colorScheme.surfaceContainerLowest,
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.all(20.0),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: containerColor,
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Icon(
                        icon,
                        size: 26,
                        color: onContainerColor,
                      ),
                    ),
                    const Spacer(),
                    Icon(
                      Icons.arrow_forward_ios,
                      size: 14,
                      color: colorScheme.onSurfaceVariant.withValues(alpha: 0.6),
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                Text(
                  title,
                  style: theme.textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  subtitle,
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: colorScheme.onSurfaceVariant,
                  ),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
