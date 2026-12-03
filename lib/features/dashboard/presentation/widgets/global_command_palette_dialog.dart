import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';

import '../../../../core/logging/crm_logger.dart';
import '../../../approvals/domain/entities/approval_request.dart';
import '../../../approvals/domain/policies/approvals_access_policy.dart';
import '../../../approvals/domain/repositories/approval_repository.dart';
import '../../../auth/domain/entities/crm_module.dart';
import '../../../auth/domain/entities/current_user.dart';
import '../../../auth/domain/policies/access_policy.dart';
import '../../../auth/domain/policies/crm_permissions.dart';
import '../../../dispatch/domain/entities/dispatch_filter_query.dart';
import '../../../dispatch/domain/entities/dispatch_record.dart';
import '../../../dispatch/domain/repositories/dispatch_repository.dart';
import '../../../hr/domain/entities/employee.dart';
import '../../../hr/domain/policies/hr_access_policy.dart';
import '../../../hr/domain/repositories/employee_repository.dart';
import '../../../inventory/domain/entities/inventory_item_summary.dart';
import '../../../inventory/domain/entities/inventory_query.dart';
import '../../../inventory/domain/repositories/inventory_repository.dart';
import '../../../leads/domain/entities/lead.dart';
import '../../../leads/domain/entities/lead_query.dart';
import '../../../leads/domain/policies/lead_access_policy.dart';
import '../../../leads/domain/repositories/lead_repository.dart';
import '../../../purchase/domain/entities/purchase_filter_query.dart';
import '../../../purchase/domain/entities/purchase_order_record.dart';
import '../../../purchase/domain/policies/purchase_access_policy.dart';
import '../../../purchase/domain/repositories/purchase_repository.dart';
import '../../../vendors/domain/entities/vendor_filter_query.dart';
import '../../../vendors/domain/entities/vendor_record.dart';
import '../../../vendors/domain/policies/vendor_access_policy.dart';
import '../../../vendors/domain/repositories/vendor_repository.dart';
import '../mappers/crm_module_presentation.dart';

/// Category tag for items presented inside [GlobalCommandPaletteDialog].
enum CommandResultKind {
  module,
  adminTool,
  lead,
  inventory,
  purchaseOrder,
  vendor,
  dispatch,
  approval,
  employee,
}

/// Single selectable action item in the Enterprise Command Palette.
class CommandPaletteItem {
  final CommandResultKind kind;
  final String title;
  final String subtitle;
  final String categoryLabel;
  final IconData icon;
  final Color? accentColor;
  final VoidCallback onExecute;

  const CommandPaletteItem({
    required this.kind,
    required this.title,
    required this.subtitle,
    required this.categoryLabel,
    required this.icon,
    required this.onExecute,
    this.accentColor,
  });
}

/// Cross-module Global Command Palette (`Ctrl+K` / `Cmd+K`) enabling instant
/// navigation across permitted modules and live CRM records.
class GlobalCommandPaletteDialog extends StatefulWidget {
  final CurrentUser user;
  final ValueChanged<CrmModule> onOpenModule;
  final VoidCallback? onOpenUsersAndAccess;
  final LeadRepository? leadRepository;
  final InventoryRepository? inventoryRepository;
  final PurchaseRepository? purchaseRepository;
  final VendorRepository? vendorRepository;
  final DispatchRepository? dispatchRepository;
  final ApprovalRepository? approvalRepository;
  final EmployeeRepository? employeeRepository;
  final ValueChanged<Lead>? onSelectLead;
  final ValueChanged<InventoryItemSummary>? onSelectInventoryItem;
  final ValueChanged<PurchaseOrderRecord>? onSelectPurchaseOrder;
  final ValueChanged<VendorRecord>? onSelectVendor;
  final ValueChanged<DispatchRecord>? onSelectDispatch;
  final ValueChanged<ApprovalRequest>? onSelectApproval;
  final ValueChanged<Employee>? onSelectEmployee;

  const GlobalCommandPaletteDialog({
    super.key,
    required this.user,
    required this.onOpenModule,
    this.onOpenUsersAndAccess,
    this.leadRepository,
    this.inventoryRepository,
    this.purchaseRepository,
    this.vendorRepository,
    this.dispatchRepository,
    this.approvalRepository,
    this.employeeRepository,
    this.onSelectLead,
    this.onSelectInventoryItem,
    this.onSelectPurchaseOrder,
    this.onSelectVendor,
    this.onSelectDispatch,
    this.onSelectApproval,
    this.onSelectEmployee,
  });

  static Future<void> show(
    BuildContext context, {
    required CurrentUser user,
    required ValueChanged<CrmModule> onOpenModule,
    VoidCallback? onOpenUsersAndAccess,
    LeadRepository? leadRepository,
    InventoryRepository? inventoryRepository,
    PurchaseRepository? purchaseRepository,
    VendorRepository? vendorRepository,
    DispatchRepository? dispatchRepository,
    ApprovalRepository? approvalRepository,
    EmployeeRepository? employeeRepository,
    ValueChanged<Lead>? onSelectLead,
    ValueChanged<InventoryItemSummary>? onSelectInventoryItem,
    ValueChanged<PurchaseOrderRecord>? onSelectPurchaseOrder,
    ValueChanged<VendorRecord>? onSelectVendor,
    ValueChanged<DispatchRecord>? onSelectDispatch,
    ValueChanged<ApprovalRequest>? onSelectApproval,
    ValueChanged<Employee>? onSelectEmployee,
  }) {
    return showDialog<void>(
      context: context,
      builder: (_) => GlobalCommandPaletteDialog(
        user: user,
        onOpenModule: onOpenModule,
        onOpenUsersAndAccess: onOpenUsersAndAccess,
        leadRepository: leadRepository,
        inventoryRepository: inventoryRepository,
        purchaseRepository: purchaseRepository,
        vendorRepository: vendorRepository,
        dispatchRepository: dispatchRepository,
        approvalRepository: approvalRepository,
        employeeRepository: employeeRepository,
        onSelectLead: onSelectLead,
        onSelectInventoryItem: onSelectInventoryItem,
        onSelectPurchaseOrder: onSelectPurchaseOrder,
        onSelectVendor: onSelectVendor,
        onSelectDispatch: onSelectDispatch,
        onSelectApproval: onSelectApproval,
        onSelectEmployee: onSelectEmployee,
      ),
    );
  }

  @override
  State<GlobalCommandPaletteDialog> createState() =>
      _GlobalCommandPaletteDialogState();
}

class _GlobalCommandPaletteDialogState
    extends State<GlobalCommandPaletteDialog> {
  final TextEditingController _queryController = TextEditingController();
  final FocusNode _inputFocusNode = FocusNode();
  Timer? _debounce;
  int _searchGeneration = 0;
  bool _isSearchingRecords = false;
  int _selectedIndex = 0;
  List<CommandPaletteItem> _results = const [];

  @override
  void initState() {
    super.initState();
    _results = _buildStaticModuleItems('');
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        _inputFocusNode.requestFocus();
      }
    });
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _queryController.dispose();
    _inputFocusNode.dispose();
    super.dispose();
  }

  List<CommandPaletteItem> _buildStaticModuleItems(String query) {
    final q = query.trim().toLowerCase();
    final items = <CommandPaletteItem>[];

    final allowedModules = widget.user.isAdmin
        ? CrmModule.values
        : CrmModule.values.where((m) => widget.user.modules.contains(m));

    for (final module in allowedModules) {
      if (q.isEmpty ||
          module.displayName.toLowerCase().contains(q) ||
          module.subtitle.toLowerCase().contains(q)) {
        items.add(
          CommandPaletteItem(
            kind: CommandResultKind.module,
            title: module.displayName,
            subtitle: module.subtitle,
            categoryLabel: 'Module',
            icon: module.icon,
            accentColor: module.accentColor,
            onExecute: () => widget.onOpenModule(module),
          ),
        );
      }
    }

    if (widget.user.isAdmin && widget.onOpenUsersAndAccess != null) {
      if (q.isEmpty ||
          'users & access'.contains(q) ||
          'permissions'.contains(q) ||
          'user directory'.contains(q)) {
        items.add(
          CommandPaletteItem(
            kind: CommandResultKind.adminTool,
            title: 'Users & Access',
            subtitle: 'User directory, permissions, and credential control',
            categoryLabel: 'Admin',
            icon: Icons.admin_panel_settings_outlined,
            onExecute: widget.onOpenUsersAndAccess!,
          ),
        );
      }
    }

    return items;
  }

  void _onQueryChanged(String value) {
    _debounce?.cancel();
    final trimmed = value.trim();
    final baseItems = _buildStaticModuleItems(trimmed);

    if (trimmed.length < 2) {
      setState(() {
        _searchGeneration++;
        _isSearchingRecords = false;
        _results = baseItems;
        _selectedIndex = 0;
      });
      return;
    }

    setState(() {
      _results = baseItems;
      _isSearchingRecords = true;
      _selectedIndex = 0;
    });

    _debounce = Timer(const Duration(milliseconds: 180), () {
      _searchLiveRecords(trimmed, baseItems);
    });
  }

  Future<void> _searchLiveRecords(
    String query,
    List<CommandPaletteItem> moduleItems,
  ) async {
    final generation = ++_searchGeneration;
    final recordItems = <CommandPaletteItem>[];

    final futures = <Future<void>>[];

    if (widget.leadRepository != null &&
        AccessPolicy.canAccessModule(widget.user, CrmModule.leadManagement) &&
        (LeadAccessPolicy.canViewAll(widget.user) || widget.user.isAdmin)) {
      futures.add(() async {
        try {
          final page = await widget.leadRepository!.getLeads(
            LeadQuery(searchText: query, pageSize: 4),
          );
          for (final lead in page.items.take(4)) {
            recordItems.add(
              CommandPaletteItem(
                kind: CommandResultKind.lead,
                title: (lead.name?.trim().isNotEmpty ?? false)
                    ? lead.name!
                    : 'Lead ${lead.id}',
                subtitle: [
                  if (lead.phone != null && lead.phone!.isNotEmpty) lead.phone!,
                  if (lead.email != null && lead.email!.isNotEmpty) lead.email!,
                  if (lead.status != null) lead.status!.value,
                ].join(' • '),
                categoryLabel: 'Lead',
                icon: Icons.person_search_outlined,
                accentColor: CrmModule.leadManagement.accentColor,
                onExecute: () => widget.onSelectLead != null
                    ? widget.onSelectLead!(lead)
                    : widget.onOpenModule(CrmModule.leadManagement),
              ),
            );
          }
        } catch (e, st) {
          CrmLogger.warning(
            'GlobalCommandPalette',
            'Lead search failed',
            e,
            st,
          );
        }
      }());
    }

    if (widget.inventoryRepository != null &&
        AccessPolicy.canAccessModule(widget.user, CrmModule.inventory) &&
        AccessPolicy.hasPermission(widget.user, CrmPermissions.inventoryView)) {
      futures.add(() async {
        try {
          final page = await widget.inventoryRepository!.getItems(
            InventoryQuery(searchText: query, pageSize: 4),
          );
          for (final summary in page.items.take(4)) {
            recordItems.add(
              CommandPaletteItem(
                kind: CommandResultKind.inventory,
                title: summary.item.name,
                subtitle:
                    'SKU: ${summary.item.sku} • Qty: ${summary.quantityOnHand.toStringAsFixed(0)}',
                categoryLabel: 'Inventory',
                icon: Icons.inventory_2_outlined,
                accentColor: CrmModule.inventory.accentColor,
                onExecute: () => widget.onSelectInventoryItem != null
                    ? widget.onSelectInventoryItem!(summary)
                    : widget.onOpenModule(CrmModule.inventory),
              ),
            );
          }
        } catch (e, st) {
          CrmLogger.warning(
            'GlobalCommandPalette',
            'Inventory search failed',
            e,
            st,
          );
        }
      }());
    }

    if (widget.purchaseRepository != null &&
        PurchaseAccessPolicy.canView(widget.user)) {
      futures.add(() async {
        try {
          final orders = await widget.purchaseRepository!.getPurchaseOrders(
            query: PurchaseFilterQuery(searchText: query, pageSize: 4),
          );
          for (final po in orders.take(4)) {
            recordItems.add(
              CommandPaletteItem(
                kind: CommandResultKind.purchaseOrder,
                title: po.poNumber,
                subtitle: '${po.vendorName} • ${po.status.displayName}',
                categoryLabel: 'Purchase',
                icon: Icons.shopping_cart_outlined,
                accentColor: CrmModule.purchase.accentColor,
                onExecute: () => widget.onSelectPurchaseOrder != null
                    ? widget.onSelectPurchaseOrder!(po)
                    : widget.onOpenModule(CrmModule.purchase),
              ),
            );
          }
        } catch (e, st) {
          CrmLogger.warning(
            'GlobalCommandPalette',
            'Purchase search failed',
            e,
            st,
          );
        }
      }());
    }

    if (widget.vendorRepository != null &&
        VendorAccessPolicy.canView(widget.user)) {
      futures.add(() async {
        try {
          final vendors = await widget.vendorRepository!.getVendors(
            query: VendorFilterQuery(search: query),
          );
          for (final vendor in vendors.take(4)) {
            recordItems.add(
              CommandPaletteItem(
                kind: CommandResultKind.vendor,
                title: vendor.companyName,
                subtitle: '${vendor.vendorCode} • ${vendor.contactPerson}',
                categoryLabel: 'Vendor',
                icon: Icons.storefront_outlined,
                accentColor: CrmModule.vendorManagement.accentColor,
                onExecute: () => widget.onSelectVendor != null
                    ? widget.onSelectVendor!(vendor)
                    : widget.onOpenModule(CrmModule.vendorManagement),
              ),
            );
          }
        } catch (e, st) {
          CrmLogger.warning(
            'GlobalCommandPalette',
            'Vendor search failed',
            e,
            st,
          );
        }
      }());
    }

    if (widget.dispatchRepository != null &&
        AccessPolicy.canAccessModule(widget.user, CrmModule.dispatch)) {
      futures.add(() async {
        try {
          final dispatches = await widget.dispatchRepository!.getDispatches(
            query: DispatchFilterQuery(searchText: query, pageSize: 4),
          );
          for (final dispatch in dispatches.take(4)) {
            recordItems.add(
              CommandPaletteItem(
                kind: CommandResultKind.dispatch,
                title: dispatch.dispatchCode,
                subtitle:
                    '${dispatch.customerName} • ${dispatch.status.displayName}',
                categoryLabel: 'Dispatch',
                icon: Icons.local_shipping_outlined,
                accentColor: CrmModule.dispatch.accentColor,
                onExecute: () => widget.onSelectDispatch != null
                    ? widget.onSelectDispatch!(dispatch)
                    : widget.onOpenModule(CrmModule.dispatch),
              ),
            );
          }
        } catch (e, st) {
          CrmLogger.warning(
            'GlobalCommandPalette',
            'Dispatch search failed',
            e,
            st,
          );
        }
      }());
    }

    if (widget.approvalRepository != null &&
        ApprovalsAccessPolicy.canAccessModule(widget.user)) {
      futures.add(() async {
        try {
          final approvals = await widget.approvalRepository!.getApprovals(
            search: query,
          );
          for (final req in approvals.take(4)) {
            recordItems.add(
              CommandPaletteItem(
                kind: CommandResultKind.approval,
                title: '${req.requestNumber} • ${req.entityTitle}',
                subtitle:
                    '${req.requesterName} • ${req.status.displayName}',
                categoryLabel: 'Approval',
                icon: Icons.verified_outlined,
                accentColor: CrmModule.approvalsNotifications.accentColor,
                onExecute: () => widget.onSelectApproval != null
                    ? widget.onSelectApproval!(req)
                    : widget.onOpenModule(CrmModule.approvalsNotifications),
              ),
            );
          }
        } catch (e, st) {
          CrmLogger.warning(
            'GlobalCommandPalette',
            'Approval search failed',
            e,
            st,
          );
        }
      }());
    }

    if (widget.employeeRepository != null &&
        HrAccessPolicy.canAccessModule(widget.user) &&
        HrAccessPolicy.canViewHrRecords(widget.user)) {
      futures.add(() async {
        try {
          final employees = await widget.employeeRepository!.getEmployees();
          final qLower = query.toLowerCase();
          final matching = employees.where((emp) {
            return emp.fullName.toLowerCase().contains(qLower) ||
                (emp.employeeCode?.toLowerCase().contains(qLower) ?? false) ||
                (emp.department?.toLowerCase().contains(qLower) ?? false);
          });
          for (final emp in matching.take(4)) {
            recordItems.add(
              CommandPaletteItem(
                kind: CommandResultKind.employee,
                title: emp.fullName,
                subtitle:
                    '${emp.employeeCode ?? emp.id} • ${emp.department ?? 'Staff'}',
                categoryLabel: 'Employee',
                icon: Icons.badge_outlined,
                accentColor: CrmModule.hrPayroll.accentColor,
                onExecute: () => widget.onSelectEmployee != null
                    ? widget.onSelectEmployee!(emp)
                    : widget.onOpenModule(CrmModule.hrPayroll),
              ),
            );
          }
        } catch (e, st) {
          CrmLogger.warning(
            'GlobalCommandPalette',
            'Employee search failed',
            e,
            st,
          );
        }
      }());
    }

    await Future.wait(futures);
    if (!mounted || generation != _searchGeneration) return;

    setState(() {
      _isSearchingRecords = false;
      _results = [...moduleItems, ...recordItems];
      if (_selectedIndex >= _results.length) {
        _selectedIndex = 0;
      }
    });
  }

  void _executeSelected() {
    if (_results.isEmpty) return;
    final idx = _selectedIndex.clamp(0, _results.length - 1);
    final item = _results[idx];
    Navigator.of(context).pop();
    item.onExecute();
  }

  KeyEventResult _handleKeyEvent(FocusNode node, KeyEvent event) {
    if (event is! KeyDownEvent) return KeyEventResult.ignored;

    if (event.logicalKey == LogicalKeyboardKey.arrowDown) {
      if (_results.isNotEmpty) {
        setState(() {
          _selectedIndex = (_selectedIndex + 1) % _results.length;
        });
      }
      return KeyEventResult.handled;
    }
    if (event.logicalKey == LogicalKeyboardKey.arrowUp) {
      if (_results.isNotEmpty) {
        setState(() {
          _selectedIndex =
              (_selectedIndex - 1 + _results.length) % _results.length;
        });
      }
      return KeyEventResult.handled;
    }
    if (event.logicalKey == LogicalKeyboardKey.enter) {
      _executeSelected();
      return KeyEventResult.handled;
    }
    if (event.logicalKey == LogicalKeyboardKey.escape) {
      Navigator.of(context).pop();
      return KeyEventResult.handled;
    }
    return KeyEventResult.ignored;
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;

    return Dialog(
      key: const Key('global_command_palette_dialog'),
      insetPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 32),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 640, maxHeight: 540),
        child: Focus(
          onKeyEvent: _handleKeyEvent,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // Search Bar Header
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 14, 12, 10),
                child: Row(
                  children: [
                    Icon(Icons.search, color: colorScheme.primary, size: 22),
                    const SizedBox(width: 12),
                    Expanded(
                      child: TextField(
                        key: const Key('command_palette_search_field'),
                        controller: _queryController,
                        focusNode: _inputFocusNode,
                        decoration: const InputDecoration(
                          hintText:
                              'Jump to a module or search leads, SKUs, POs, vendors...',
                          border: InputBorder.none,
                          enabledBorder: InputBorder.none,
                          focusedBorder: InputBorder.none,
                          filled: false,
                          isDense: true,
                          contentPadding: EdgeInsets.symmetric(vertical: 8),
                        ),
                        onChanged: _onQueryChanged,
                        onSubmitted: (_) => _executeSelected(),
                      ),
                    ),
                    if (_isSearchingRecords)
                      const Padding(
                        padding: EdgeInsets.symmetric(horizontal: 8),
                        child: SizedBox(
                          width: 16,
                          height: 16,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        ),
                      ),
                    IconButton(
                      key: const Key('command_palette_close_button'),
                      tooltip: 'Close (Esc)',
                      icon: const Icon(Icons.close, size: 20),
                      onPressed: () => Navigator.of(context).pop(),
                    ),
                  ],
                ),
              ),
              const Divider(height: 1),

              // Results List
              Flexible(
                child: _results.isEmpty
                    ? Padding(
                        padding: const EdgeInsets.all(32.0),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              Icons.search_off_outlined,
                              size: 40,
                              color: colorScheme.outline,
                            ),
                            const SizedBox(height: 10),
                            Text(
                              'No matching modules or records',
                              style: theme.textTheme.titleSmall?.copyWith(
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              'Try searching by module name, SKU, PO#, vendor, or lead name.',
                              style: theme.textTheme.bodySmall?.copyWith(
                                color: colorScheme.onSurfaceVariant,
                              ),
                              textAlign: TextAlign.center,
                            ),
                          ],
                        ),
                      )
                    : ListView.separated(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 8,
                        ),
                        shrinkWrap: true,
                        itemCount: _results.length,
                        separatorBuilder: (_, _) => const SizedBox(height: 2),
                        itemBuilder: (context, index) {
                          final item = _results[index];
                          final isSelected = index == _selectedIndex;
                          final accent =
                              item.accentColor ?? colorScheme.primary;

                          return Material(
                            color: isSelected
                                ? colorScheme.primaryContainer.withValues(
                                    alpha: 0.45,
                                  )
                                : Colors.transparent,
                            borderRadius: BorderRadius.circular(10),
                            child: InkWell(
                              key: Key('command_palette_item_$index'),
                              borderRadius: BorderRadius.circular(10),
                              onTap: () {
                                Navigator.of(context).pop();
                                item.onExecute();
                              },
                              onHover: (hovering) {
                                if (hovering && _selectedIndex != index) {
                                  setState(() => _selectedIndex = index);
                                }
                              },
                              child: Padding(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 12,
                                  vertical: 10,
                                ),
                                child: Row(
                                  children: [
                                    Container(
                                      padding: const EdgeInsets.all(8),
                                      decoration: BoxDecoration(
                                        color: accent.withValues(alpha: 0.14),
                                        borderRadius: BorderRadius.circular(8),
                                      ),
                                      child: Icon(
                                        item.icon,
                                        size: 18,
                                        color: accent,
                                      ),
                                    ),
                                    const SizedBox(width: 12),
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          Text(
                                            item.title,
                                            style: theme.textTheme.bodyMedium
                                                ?.copyWith(
                                              fontWeight: FontWeight.w600,
                                            ),
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                          ),
                                          if (item.subtitle.isNotEmpty)
                                            Text(
                                              item.subtitle,
                                              style: theme.textTheme.bodySmall
                                                  ?.copyWith(
                                                color: colorScheme
                                                    .onSurfaceVariant,
                                              ),
                                              maxLines: 1,
                                              overflow: TextOverflow.ellipsis,
                                            ),
                                        ],
                                      ),
                                    ),
                                    const SizedBox(width: 8),
                                    Container(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 8,
                                        vertical: 3,
                                      ),
                                      decoration: BoxDecoration(
                                        color:
                                            colorScheme.surfaceContainerHighest,
                                        borderRadius: BorderRadius.circular(6),
                                      ),
                                      child: Text(
                                        item.categoryLabel,
                                        style: theme.textTheme.labelSmall
                                            ?.copyWith(
                                          color: colorScheme.onSurfaceVariant,
                                          fontWeight: FontWeight.w600,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          );
                        },
                      ),
              ),

              // Keyboard Hint Footer
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 8,
                ),
                decoration: BoxDecoration(
                  color: colorScheme.surfaceContainerLow,
                  borderRadius: const BorderRadius.vertical(
                    bottom: Radius.circular(18),
                  ),
                ),
                child: Row(
                  children: [
                    Icon(
                      Icons.keyboard_outlined,
                      size: 14,
                      color: colorScheme.onSurfaceVariant,
                    ),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Text(
                        '↑↓ Navigate  •  Enter Open  •  Esc Close',
                        style: theme.textTheme.labelSmall?.copyWith(
                          color: colorScheme.onSurfaceVariant,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
