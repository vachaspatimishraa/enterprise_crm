import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';

import '../../../../core/config/app_config.dart';
import '../../../approvals/domain/repositories/approval_repository.dart';
import '../../../approvals/presentation/screens/approval_detail_screen.dart';
import '../../../auth/data/repositories/mock_user_lead_link_repository.dart';
import '../../../auth/domain/entities/crm_module.dart';
import '../../../auth/domain/entities/current_user.dart';
import '../../../auth/domain/repositories/auth_repository.dart';
import '../../../auth/domain/repositories/user_lead_link_repository.dart';
import '../../../calling/data/repositories/mock_lead_call_activity_repository.dart';
import '../../../calling/data/repositories/mock_lead_follow_up_repository.dart';
import '../../../calling/domain/repositories/lead_call_activity_repository.dart';
import '../../../calling/domain/repositories/lead_follow_up_repository.dart';
import '../../../calling/presentation/screens/user_calling_workspace_screen.dart';
import '../../../dispatch/domain/repositories/dispatch_repository.dart';
import '../../../dispatch/presentation/screens/dispatch_details_screen.dart';
import '../../../hr/data/repositories/mock_attendance_repository.dart';
import '../../../hr/data/repositories/mock_employee_document_repository.dart';
import '../../../hr/data/repositories/mock_employee_kpi_repository.dart';
import '../../../hr/domain/repositories/attendance_repository.dart';
import '../../../hr/domain/repositories/employee_document_repository.dart';
import '../../../hr/domain/repositories/employee_kpi_repository.dart';
import '../../../hr/domain/repositories/employee_repository.dart';
import '../../../hr/presentation/screens/employee_details_screen.dart';
import '../../../hr/presentation/screens/my_attendance_screen.dart';
import '../../../tasks/presentation/screens/tasks_workspace_screen.dart';
import 'module_placeholder_screen.dart';
import '../../../inventory/data/repositories/mock_inventory_repository.dart';
import '../../../inventory/domain/repositories/inventory_repository.dart';
import '../../../inventory/presentation/screens/inventory_item_details_screen.dart';
import '../../../leads/data/repositories/mock_lead_repository.dart';
import '../../../leads/domain/repositories/lead_repository.dart';
import '../../../leads/presentation/screens/lead_details_screen.dart';
import '../../../notifications/presentation/cubit/notification_cubit.dart';
import '../../../purchase/domain/repositories/purchase_repository.dart';
import '../../../purchase/presentation/screens/purchase_details_screen.dart';
import '../../../user_management/data/mock/mock_account_store.dart';
import '../../../user_management/data/repositories/mock_user_management_repository.dart';
import '../../../user_management/domain/repositories/user_management_repository.dart';
import '../../../user_management/presentation/screens/users_and_access_screen.dart';
import '../../../vendors/domain/repositories/vendor_repository.dart';
import '../../../vendors/presentation/screens/vendor_details_screen.dart';
import '../widgets/crm_app_header.dart';
import '../widgets/crm_side_navbar.dart';
import '../widgets/global_command_palette_dialog.dart';
import 'admin_dashboard_screen.dart';
import 'user_dashboard_screen.dart';
import 'user_lead_details_screen.dart';
import 'user_lead_placeholder_screen.dart';

/// Top-level authenticated navigation shell featuring a persistent left-side
/// navigation bar on wide viewports and a slide-out drawer on narrow viewports.
class CrmNavigationShell extends StatefulWidget {
  final CurrentUser user;
  final AppConfig appConfig;
  final VoidCallback onLogout;
  final WidgetBuilder? adminLeadManagementBuilder;
  final VoidCallback? onOpenLeadManagementFallback;
  final InventoryRepository? inventoryRepository;
  final DispatchRepository? dispatchRepository;
  final PurchaseRepository? purchaseRepository;
  final VendorRepository? vendorRepository;
  final AuthRepository? authRepository;
  final UserManagementRepository? userManagementRepository;
  final EmployeeRepository? employeeRepository;
  final EmployeeDocumentRepository? employeeDocumentRepository;
  final AttendanceRepository? attendanceRepository;
  final EmployeeKpiRepository? employeeKpiRepository;
  final LeadRepository? leadRepository;
  final UserLeadLinkRepository? userLeadLinkRepository;
  final LeadCallActivityRepository? callActivityRepository;
  final LeadFollowUpRepository? leadFollowUpRepository;
  final ApprovalRepository? approvalRepository;
  final NotificationCubit? notificationCubit;
  final CrmNavDestination initialDestination;

  const CrmNavigationShell({
    super.key,
    required this.user,
    this.appConfig = AppConfig.development,
    required this.onLogout,
    this.adminLeadManagementBuilder,
    this.onOpenLeadManagementFallback,
    this.inventoryRepository,
    this.dispatchRepository,
    this.purchaseRepository,
    this.vendorRepository,
    this.authRepository,
    this.userManagementRepository,
    this.employeeRepository,
    this.employeeDocumentRepository,
    this.attendanceRepository,
    this.employeeKpiRepository,
    this.leadRepository,
    this.userLeadLinkRepository,
    this.callActivityRepository,
    this.leadFollowUpRepository,
    this.approvalRepository,
    this.notificationCubit,
    this.initialDestination = const CrmNavDestination.dashboard(),
  });

  @override
  State<CrmNavigationShell> createState() => _CrmNavigationShellState();
}

class _CrmNavigationShellState extends State<CrmNavigationShell> {
  static const double _wideBreakpoint = 840;

  late CrmNavDestination _selected;
  bool _sidebarCollapsed = false;

  @override
  void initState() {
    super.initState();
    _selected = widget.initialDestination;
  }

  void _selectDestination(CrmNavDestination destination) {
    if (destination is CrmNavModule &&
        !widget.user.hasModule(destination.module)) {
      return;
    }
    if (destination is CrmNavUsersAndAccess && !widget.user.isAdmin) {
      return;
    }
    setState(() => _selected = destination);
  }

  void _openCommandPalette(BuildContext context) {
    GlobalCommandPaletteDialog.show(
      context,
      user: widget.user,
      onOpenModule: (module) =>
          _selectDestination(CrmNavDestination.module(module)),
      onOpenUsersAndAccess: widget.user.isAdmin
          ? () => _selectDestination(const CrmNavDestination.usersAndAccess())
          : null,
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
                  builder: (_) => widget.user.isAdmin
                      ? LeadDetailsScreen(
                          leadId: lead.id,
                          repository: widget.leadRepository!,
                        )
                      : UserLeadDetailsScreen(
                          leadId: lead.id,
                          user: widget.user,
                          leadRepository: widget.leadRepository!,
                          linkRepository:
                              widget.userLeadLinkRepository ??
                              MockUserLeadLinkRepository(),
                          callActivityRepository:
                              widget.callActivityRepository ??
                              MockLeadCallActivityRepository.seeded(),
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
                    itemId: summary.item.id,
                    repository: widget.inventoryRepository!,
                    user: widget.user,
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
                    repository: widget.purchaseRepository!,
                    user: widget.user,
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
          : (order) {
              Navigator.of(context).push(
                MaterialPageRoute(
                  builder: (_) => DispatchDetailsScreen(
                    dispatchId: order.id,
                    repository: widget.dispatchRepository!,
                    user: widget.user,
                  ),
                ),
              );
            },
      onSelectApproval: widget.approvalRepository == null
          ? null
          : (approval) {
              Navigator.of(context).push(
                MaterialPageRoute(
                  builder: (_) => ApprovalDetailScreen(
                    requestId: approval.id,
                    repository: widget.approvalRepository!,
                    user: widget.user,
                  ),
                ),
              );
            },
      onSelectEmployee: widget.employeeRepository == null
          ? null
          : (employee) {
              Navigator.of(context).push(
                MaterialPageRoute(
                  builder: (_) => EmployeeDetailsScreen(
                    employeeId: employee.id,
                    user: widget.user,
                    repository: widget.employeeRepository!,
                    documentRepository:
                        widget.employeeDocumentRepository ??
                        MockEmployeeDocumentRepository(),
                    attendanceRepository:
                        widget.attendanceRepository ??
                        MockAttendanceRepository(),
                    kpiRepository:
                        widget.employeeKpiRepository ??
                        MockEmployeeKpiRepository(),
                  ),
                ),
              );
            },
    );
  }

  Widget _buildActiveContent(BuildContext context) {
    switch (_selected) {
      case CrmNavDashboard():
        if (widget.user.isAdmin) {
          return AdminDashboardScreen(
            user: widget.user,
            appConfig: widget.appConfig,
            onLogout: widget.onLogout,
            embeddedInShell: true,
            onNavigateToModule: (module) =>
                _selectDestination(CrmNavDestination.module(module)),
            onNavigateToUsersAndAccess: () =>
                _selectDestination(const CrmNavDestination.usersAndAccess()),
            inventoryRepository:
                widget.inventoryRepository ?? MockInventoryRepository(),
            dispatchRepository: widget.dispatchRepository,
            purchaseRepository: widget.purchaseRepository,
            vendorRepository: widget.vendorRepository,
            authRepository: widget.authRepository,
            userManagementRepository: widget.userManagementRepository,
            employeeRepository: widget.employeeRepository,
            employeeDocumentRepository: widget.employeeDocumentRepository,
            attendanceRepository: widget.attendanceRepository,
            employeeKpiRepository: widget.employeeKpiRepository,
            leadRepository: widget.leadRepository,
            userLeadLinkRepository: widget.userLeadLinkRepository,
            callActivityRepository: widget.callActivityRepository,
            leadFollowUpRepository: widget.leadFollowUpRepository,
            approvalRepository: widget.approvalRepository,
            notificationCubit: widget.notificationCubit,
            onOpenLeadManagement:
                widget.onOpenLeadManagementFallback ??
                () => _selectDestination(
                  const CrmNavDestination.module(CrmModule.leadManagement),
                ),
          );
        }
        return UserDashboardScreen(
          user: widget.user,
          appConfig: widget.appConfig,
          onLogout: widget.onLogout,
          embeddedInShell: true,
          onNavigateToModule: (module) =>
              _selectDestination(CrmNavDestination.module(module)),
          userLeadLinkRepository:
              widget.userLeadLinkRepository ?? MockUserLeadLinkRepository(),
          leadRepository: widget.leadRepository ?? MockLeadRepository(),
          callActivityRepository:
              widget.callActivityRepository ??
              MockLeadCallActivityRepository.seeded(),
          leadFollowUpRepository:
              widget.leadFollowUpRepository ??
              MockLeadFollowUpRepository.seeded(),
          employeeRepository: widget.employeeRepository,
          employeeDocumentRepository: widget.employeeDocumentRepository,
          attendanceRepository: widget.attendanceRepository,
          employeeKpiRepository: widget.employeeKpiRepository,
          inventoryRepository:
              widget.inventoryRepository ?? MockInventoryRepository(),
          dispatchRepository: widget.dispatchRepository,
          purchaseRepository: widget.purchaseRepository,
          vendorRepository: widget.vendorRepository,
          approvalRepository: widget.approvalRepository,
          notificationCubit: widget.notificationCubit,
          authRepository: widget.authRepository,
          userManagementRepository: widget.userManagementRepository,
        );

      case CrmNavTasks():
        return TasksWorkspaceScreen(user: widget.user);

      case CrmNavMyAttendance():
        return MyAttendanceScreen(user: widget.user);

      case CrmNavUsersAndAccess():
        return UsersAndAccessScreen(
          user: widget.user,
          repository: widget.userManagementRepository ??
              MockUserManagementRepository(
                accountStore: MockAccountStore.seeded(),
              ),
        );

      case CrmNavModule(:final module):
        return _buildModuleScreen(context, module);
    }
  }

  Widget _buildModuleScreen(BuildContext context, CrmModule module) {
    switch (module) {
      case CrmModule.leadManagement:
        if (widget.user.isAdmin && widget.adminLeadManagementBuilder != null) {
          return widget.adminLeadManagementBuilder!(context);
        }
        return UserLeadPlaceholderScreen(
          user: widget.user,
          linkRepository:
              widget.userLeadLinkRepository ?? MockUserLeadLinkRepository(),
          leadRepository: widget.leadRepository ?? MockLeadRepository(),
          callActivityRepository:
              widget.callActivityRepository ??
              MockLeadCallActivityRepository.seeded(),
          leadFollowUpRepository:
              widget.leadFollowUpRepository ??
              MockLeadFollowUpRepository.seeded(),
        );

      case CrmModule.calling:
        return UserCallingWorkspaceScreen(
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
        );

      case CrmModule.inventory:
      case CrmModule.dispatch:
      case CrmModule.purchase:
      case CrmModule.hrPayroll:
      case CrmModule.approvalsNotifications:
      case CrmModule.vendorManagement:
        return ModulePlaceholderScreen(
          module: module,
          user: widget.user,
        );
    }
  }

  @override
  Widget build(BuildContext context) {
    final width = MediaQuery.sizeOf(context).width;
    final isWide = width >= _wideBreakpoint;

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
          drawer: isWide
              ? null
              : Drawer(
                  child: SafeArea(
                    child: Builder(
                      builder: (drawerContext) => CrmSideNavbar(
                        user: widget.user,
                        selected: _selected,
                        onSelect: (dest) {
                          Navigator.of(drawerContext).pop();
                          _selectDestination(dest);
                        },
                        onLogout: widget.onLogout,
                      ),
                    ),
                  ),
                ),
          body: SafeArea(
            child: Row(
              children: [
                if (isWide)
                  CrmSideNavbar(
                    user: widget.user,
                    selected: _selected,
                    collapsed: _sidebarCollapsed,
                    onToggleCollapse: () => setState(
                      () => _sidebarCollapsed = !_sidebarCollapsed,
                    ),
                    onSelect: _selectDestination,
                    onLogout: widget.onLogout,
                  ),
                Expanded(
                  child: Column(
                    children: [
                      CrmAppHeader(
                        user: widget.user,
                        onLogout: widget.onLogout,
                        userManagementRepository:
                            widget.userManagementRepository,
                        authRepository: widget.authRepository,
                        notificationCubit: widget.notificationCubit,
                        approvalRepository: widget.approvalRepository,
                        onOpenCommandPalette: () =>
                            _openCommandPalette(context),
                        leading: isWide
                            ? null
                            : Builder(
                                builder: (scaffoldContext) => IconButton(
                                  key: const Key('shell_drawer_menu_button'),
                                  icon: const Icon(Icons.menu_rounded),
                                  visualDensity: VisualDensity.compact,
                                  padding: EdgeInsets.zero,
                                  constraints: const BoxConstraints(
                                    minWidth: 36,
                                    minHeight: 36,
                                  ),
                                  tooltip: 'Open navigation menu',
                                  onPressed: () =>
                                      Scaffold.of(scaffoldContext).openDrawer(),
                                ),
                              ),
                      ),
                      Expanded(
                        child: KeyedSubtree(
                          key: ValueKey(_selected),
                          child: _buildActiveContent(context),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
