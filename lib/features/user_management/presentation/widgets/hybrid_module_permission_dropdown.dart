import 'package:material_ui/material_ui.dart';

import '../../../auth/domain/entities/crm_module.dart';
import '../../../dashboard/presentation/mappers/crm_module_presentation.dart';
import '../../data/mock/mock_permission_catalog.dart';

/// Searchable Hybrid Multi-Select Dropdown for Module Access & Granular Permissions.
///
/// Displays selected modules as compact TVE Green pills when collapsed, and
/// expands inline to allow searching, selecting all, applying the Normal Employee
/// preset (zero admin/modify access), or toggling individual module permissions.
class HybridModulePermissionDropdown extends StatefulWidget {
  final Set<CrmModule> selectedModules;
  final Set<String> selectedPermissions;
  final ValueChanged<CrmModule> onToggleModule;
  final ValueChanged<String> onTogglePermission;
  final ValueChanged<CrmModule> onToggleAllForModule;
  final VoidCallback onSelectAll;
  final VoidCallback onApplyNormalEmployeePreset;

  const HybridModulePermissionDropdown({
    super.key,
    required this.selectedModules,
    required this.selectedPermissions,
    required this.onToggleModule,
    required this.onTogglePermission,
    required this.onToggleAllForModule,
    required this.onSelectAll,
    required this.onApplyNormalEmployeePreset,
  });

  @override
  State<HybridModulePermissionDropdown> createState() =>
      _HybridModulePermissionDropdownState();
}

class _HybridModulePermissionDropdownState
    extends State<HybridModulePermissionDropdown> {
  final _searchCtrl = TextEditingController();
  bool _expanded = false;
  CrmModule? _expandedModule;

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final query = _searchCtrl.text.trim().toLowerCase();

    final modules = CrmModule.values.where((m) {
      if (query.isEmpty) return true;
      if (m.displayName.toLowerCase().contains(query)) return true;
      return MockPermissionCatalog.definitions.any(
        (d) =>
            d.module == m && d.displayName.toLowerCase().contains(query),
      );
    }).toList();

    return Container(
      decoration: BoxDecoration(
        color: colorScheme.surfaceContainerLowest,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: _expanded ? colorScheme.primary : colorScheme.outlineVariant,
          width: _expanded ? 1.5 : 1,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Collapsed trigger bar
          InkWell(
            key: const Key('hybrid_module_dropdown_trigger'),
            borderRadius: BorderRadius.circular(14),
            onTap: () => setState(() => _expanded = !_expanded),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
              child: Row(
                children: [
                  Icon(
                    Icons.apps_rounded,
                    size: 20,
                    color: colorScheme.primary,
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: widget.selectedModules.isEmpty
                        ? Text(
                            'Normal Employee (Attendance & Leave only) — tap to add modules',
                            style: theme.textTheme.bodyMedium?.copyWith(
                              color: colorScheme.onSurfaceVariant,
                            ),
                          )
                        : Wrap(
                            spacing: 6,
                            runSpacing: 6,
                            children: widget.selectedModules.map((m) {
                              return Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 8,
                                  vertical: 4,
                                ),
                                decoration: BoxDecoration(
                                  color: colorScheme.primary
                                      .withValues(alpha: 0.14),
                                  borderRadius: BorderRadius.circular(8),
                                ),
                                child: Text(
                                  m.displayName,
                                  style: TextStyle(
                                    fontSize: 11.5,
                                    fontWeight: FontWeight.w700,
                                    color: colorScheme.primary,
                                  ),
                                ),
                              );
                            }).toList(),
                          ),
                  ),
                  const SizedBox(width: 8),
                  Icon(
                    _expanded
                        ? Icons.keyboard_arrow_up_rounded
                        : Icons.keyboard_arrow_down_rounded,
                  ),
                ],
              ),
            ),
          ),

          if (_expanded) ...[
            Divider(height: 1, color: colorScheme.outlineVariant),
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 10, 12, 8),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  TextField(
                    controller: _searchCtrl,
                    onChanged: (_) => setState(() {}),
                    decoration: const InputDecoration(
                      prefixIcon: Icon(Icons.search, size: 18),
                      hintText:
                          'Search module or permission (e.g. Lead, Calling, HR, Payroll)...',
                      isDense: true,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 8,
                    runSpacing: 6,
                    children: [
                      ActionChip(
                        avatar: const Icon(Icons.badge_outlined, size: 16),
                        label: const Text('Normal Employee (Attendance only)'),
                        onPressed: widget.onApplyNormalEmployeePreset,
                      ),
                      ActionChip(
                        avatar: const Icon(Icons.select_all_rounded, size: 16),
                        label: const Text('Select All Modules'),
                        onPressed: widget.onSelectAll,
                      ),
                    ],
                  ),
                ],
              ),
            ),
            Divider(height: 1, color: colorScheme.outlineVariant),
            ConstrainedBox(
              constraints: const BoxConstraints(maxHeight: 340),
              child: ListView.separated(
                shrinkWrap: true,
                itemCount: modules.length,
                separatorBuilder: (_, _) => Divider(
                  height: 1,
                  color: colorScheme.outlineVariant.withValues(alpha: 0.45),
                ),
                itemBuilder: (context, idx) {
                  final module = modules[idx];
                  final isSelected = widget.selectedModules.contains(module);
                  final isPermsOpen = _expandedModule == module;
                  final defs = MockPermissionCatalog.definitions
                      .where((d) => d.module == module)
                      .toList();
                  final grantedCount = defs
                      .where((d) => widget.selectedPermissions.contains(d.id))
                      .length;

                  return Column(
                    children: [
                      ListTile(
                        dense: true,
                        leading: Checkbox(
                          key: Key('create_user_module_${module.name}'),
                          value: isSelected,
                          onChanged: (_) => widget.onToggleModule(module),
                        ),
                        title: Row(
                          children: [
                            Icon(
                              module.icon,
                              size: 16,
                              color: isSelected
                                  ? colorScheme.primary
                                  : colorScheme.onSurfaceVariant,
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                module.displayName,
                                style: const TextStyle(
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ),
                          ],
                        ),
                        subtitle: Text(
                          isSelected
                              ? '$grantedCount / ${defs.length} permissions enabled'
                              : module.subtitle,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                        trailing: IconButton(
                          tooltip: 'Configure permissions',
                          icon: Icon(
                            isPermsOpen
                                ? Icons.expand_less_rounded
                                : Icons.expand_more_rounded,
                            size: 20,
                          ),
                          onPressed: () {
                            if (!isSelected) widget.onToggleModule(module);
                            setState(() {
                              _expandedModule = isPermsOpen ? null : module;
                            });
                          },
                        ),
                        onTap: () => widget.onToggleModule(module),
                      ),
                      if (isPermsOpen && defs.isNotEmpty)
                        Container(
                          width: double.infinity,
                          color: colorScheme.surfaceContainerLow,
                          padding: const EdgeInsets.fromLTRB(20, 6, 12, 10),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Align(
                                alignment: Alignment.centerRight,
                                child: TextButton(
                                  onPressed: () =>
                                      widget.onToggleAllForModule(module),
                                  child: Text(
                                    grantedCount == defs.length
                                        ? 'Clear all'
                                        : 'Allow all',
                                  ),
                                ),
                              ),
                              for (final d in defs)
                                CheckboxListTile(
                                  dense: true,
                                  contentPadding: EdgeInsets.zero,
                                  value: widget.selectedPermissions
                                      .contains(d.id),
                                  title: Text(
                                    d.displayName,
                                    style: const TextStyle(fontSize: 13),
                                  ),
                                  onChanged: (_) =>
                                      widget.onTogglePermission(d.id),
                                ),
                            ],
                          ),
                        ),
                    ],
                  );
                },
              ),
            ),
          ],
        ],
      ),
    );
  }
}
