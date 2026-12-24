import 'package:material_ui/material_ui.dart';

import '../../../../core/localization/crm_localizations.dart';
import '../../../auth/domain/entities/crm_module.dart';
import '../../../auth/domain/entities/current_user.dart';
import '../mappers/crm_module_presentation.dart';

/// Represents a top-level destination in the left-side CRM navigation bar.
sealed class CrmNavDestination {
  const CrmNavDestination();

  const factory CrmNavDestination.dashboard() = CrmNavDashboard;
  const factory CrmNavDestination.tasks() = CrmNavTasks;
  const factory CrmNavDestination.myAttendance() = CrmNavMyAttendance;
  const factory CrmNavDestination.module(CrmModule module) = CrmNavModule;
  const factory CrmNavDestination.usersAndAccess() = CrmNavUsersAndAccess;
}

class CrmNavMyAttendance extends CrmNavDestination {
  const CrmNavMyAttendance();

  @override
  bool operator ==(Object other) => other is CrmNavMyAttendance;

  @override
  int get hashCode => runtimeType.hashCode;
}

class CrmNavTasks extends CrmNavDestination {
  const CrmNavTasks();

  @override
  bool operator ==(Object other) => other is CrmNavTasks;

  @override
  int get hashCode => runtimeType.hashCode;
}

class CrmNavDashboard extends CrmNavDestination {
  const CrmNavDashboard();

  @override
  bool operator ==(Object other) => other is CrmNavDashboard;

  @override
  int get hashCode => runtimeType.hashCode;
}

class CrmNavModule extends CrmNavDestination {
  final CrmModule module;
  const CrmNavModule(this.module);

  @override
  bool operator ==(Object other) =>
      other is CrmNavModule && other.module == module;

  @override
  int get hashCode => Object.hash(runtimeType, module);
}

class CrmNavUsersAndAccess extends CrmNavDestination {
  const CrmNavUsersAndAccess();

  @override
  bool operator ==(Object other) => other is CrmNavUsersAndAccess;

  @override
  int get hashCode => runtimeType.hashCode;
}

/// Persistent left-side navigation bar (sidebar or drawer content) allowing
/// users to navigate directly across Dashboard, permitted CRM modules, and
/// Administration sections.
class CrmSideNavbar extends StatelessWidget {
  final CurrentUser user;
  final CrmNavDestination selected;
  final ValueChanged<CrmNavDestination> onSelect;
  final VoidCallback onLogout;
  final bool collapsed;
  final VoidCallback? onToggleCollapse;

  const CrmSideNavbar({
    super.key,
    required this.user,
    required this.selected,
    required this.onSelect,
    required this.onLogout,
    this.collapsed = false,
    this.onToggleCollapse,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final l10n = CrmLocalizations.of(context);
    final permittedModules = CrmModule.values
        .where((m) => user.hasModule(m))
        .toList(growable: false);

    return AnimatedContainer(
      duration: const Duration(milliseconds: 200),
      curve: Curves.easeOutCubic,
      width: collapsed ? 76 : 256,
      decoration: BoxDecoration(
        color: colorScheme.surface,
        border: Border(
          right: BorderSide(
            color: colorScheme.outlineVariant.withValues(alpha: 0.6),
          ),
        ),
      ),
      child: LayoutBuilder(
        builder: (context, constraints) {
          final isCompact = collapsed || constraints.maxWidth < 180;
          return Column(
            children: [
              _BrandHeader(
                user: user,
                collapsed: isCompact,
                onToggleCollapse: onToggleCollapse,
              ),
              Divider(
                height: 1,
                color: colorScheme.outlineVariant.withValues(alpha: 0.45),
              ),
              Expanded(
                child: ListView(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 12,
                  ),
                  children: [
                    if (!isCompact) _SectionLabel(label: 'MAIN'),
                    _NavItemTile(
                      key: const Key('side_nav_dashboard'),
                      icon: Icons.dashboard_outlined,
                      activeIcon: Icons.dashboard_rounded,
                      label: l10n.dashboard,
                      selected: selected is CrmNavDashboard,
                      collapsed: isCompact,
                      accentColor: colorScheme.primary,
                      onTap: () => onSelect(const CrmNavDestination.dashboard()),
                    ),
                    _NavItemTile(
                      key: const Key('side_nav_tasks'),
                      icon: Icons.task_alt_outlined,
                      activeIcon: Icons.task_alt_rounded,
                      label: 'Tasks',
                      selected: selected is CrmNavTasks,
                      collapsed: isCompact,
                      accentColor: colorScheme.primary,
                      onTap: () => onSelect(const CrmNavDestination.tasks()),
                    ),
                    _NavItemTile(
                      key: const Key('side_nav_my_attendance'),
                      icon: Icons.fingerprint_rounded,
                      activeIcon: Icons.fingerprint_rounded,
                      label: user.isSuperAdmin
                          ? 'Attendance Policy'
                          : 'My Attendance',
                      selected: selected is CrmNavMyAttendance,
                      collapsed: isCompact,
                      accentColor: colorScheme.primary,
                      onTap: () =>
                          onSelect(const CrmNavDestination.myAttendance()),
                    ),
                    if (permittedModules.isNotEmpty) ...[
                      const SizedBox(height: 14),
                      if (!isCompact)
                        const _SectionLabel(label: 'MODULES')
                      else
                        Padding(
                          padding: const EdgeInsets.symmetric(vertical: 4),
                          child: Divider(
                            height: 1,
                            color: colorScheme.outlineVariant.withValues(
                              alpha: 0.45,
                            ),
                          ),
                        ),
                      for (final module in permittedModules)
                        _NavItemTile(
                          key: Key('side_nav_module_${module.name}'),
                          icon: module.icon,
                          activeIcon: module.icon,
                          label: module.localizedName(l10n),
                          selected:
                              selected is CrmNavModule &&
                              (selected as CrmNavModule).module == module,
                          collapsed: isCompact,
                          accentColor: colorScheme.primary,
                          onTap: () =>
                              onSelect(CrmNavDestination.module(module)),
                        ),
                    ],
                    if (user.isAdmin) ...[
                      const SizedBox(height: 14),
                      if (!isCompact)
                        const _SectionLabel(label: 'ADMINISTRATION')
                      else
                        Padding(
                          padding: const EdgeInsets.symmetric(vertical: 4),
                          child: Divider(
                            height: 1,
                            color: colorScheme.outlineVariant.withValues(
                              alpha: 0.45,
                            ),
                          ),
                        ),
                      _NavItemTile(
                        key: const Key('side_nav_users_and_access'),
                        icon: Icons.manage_accounts_outlined,
                        activeIcon: Icons.manage_accounts_rounded,
                        label: l10n.userManagement,
                        selected: selected is CrmNavUsersAndAccess,
                        collapsed: isCompact,
                        accentColor: colorScheme.primary,
                        onTap: () =>
                            onSelect(const CrmNavDestination.usersAndAccess()),
                      ),
                    ],
                  ],
                ),
              ),
              Divider(
                height: 1,
                color: colorScheme.outlineVariant.withValues(alpha: 0.45),
              ),
              _NavbarFooter(
                user: user,
                collapsed: isCompact,
                onLogout: onLogout,
              ),
            ],
          );
        },
      ),
    );
  }
}

class _BrandHeader extends StatelessWidget {
  final CurrentUser user;
  final bool collapsed;
  final VoidCallback? onToggleCollapse;

  const _BrandHeader({
    required this.user,
    required this.collapsed,
    this.onToggleCollapse,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;

    return Container(
      height: 58,
      padding: EdgeInsets.symmetric(horizontal: collapsed ? 12 : 14),
      child: Row(
        mainAxisAlignment: collapsed
            ? MainAxisAlignment.center
            : MainAxisAlignment.spaceBetween,
        children: [
          if (!collapsed)
            Expanded(
              child: Row(
                children: [
                  Container(
                    width: 34,
                    height: 34,
                    decoration: BoxDecoration(
                      color: const Color(0xFF15803D),
                      borderRadius: BorderRadius.circular(9),
                    ),
                    alignment: Alignment.center,
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(9),
                      child: Image.asset(
                        'assets/images/app_logo.png',
                        width: 34,
                        height: 34,
                        fit: BoxFit.cover,
                        errorBuilder: (_, _, _) => const Text(
                          'TVE',
                          style: TextStyle(
                            color: Colors.white,
                            fontWeight: FontWeight.w900,
                            fontSize: 11,
                            letterSpacing: 0.4,
                          ),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'TVE CRM',
                          style: theme.textTheme.titleSmall?.copyWith(
                            fontWeight: FontWeight.w800,
                            letterSpacing: 0.4,
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                        Text(
                          user.isAdmin ? 'Admin Console' : 'Enterprise Suite',
                          style: theme.textTheme.labelSmall?.copyWith(
                            color: colorScheme.primary,
                            fontWeight: FontWeight.w600,
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          if (onToggleCollapse != null)
            IconButton(
              key: const Key('side_nav_collapse_toggle'),
              icon: Icon(
                collapsed
                    ? Icons.keyboard_double_arrow_right_rounded
                    : Icons.keyboard_double_arrow_left_rounded,
                size: 20,
              ),
              tooltip: collapsed ? 'Expand sidebar' : 'Collapse sidebar',
              onPressed: onToggleCollapse,
            )
          else if (collapsed)
            Container(
              width: 34,
              height: 34,
              decoration: BoxDecoration(
                color: const Color(0xFF15803D),
                borderRadius: BorderRadius.circular(9),
              ),
              alignment: Alignment.center,
              child: const Text(
                'TVE',
                style: TextStyle(
                  color: Colors.white,
                  fontWeight: FontWeight.w900,
                  fontSize: 11,
                  letterSpacing: 0.4,
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _SectionLabel extends StatelessWidget {
  final String label;

  const _SectionLabel({required this.label});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.fromLTRB(10, 4, 10, 6),
      child: Text(
        label,
        style: theme.textTheme.labelSmall?.copyWith(
          fontWeight: FontWeight.w700,
          letterSpacing: 0.9,
          color: theme.colorScheme.onSurfaceVariant.withValues(alpha: 0.75),
        ),
      ),
    );
  }
}

class _NavItemTile extends StatelessWidget {
  final IconData icon;
  final IconData activeIcon;
  final String label;
  final bool selected;
  final bool collapsed;
  final Color accentColor;
  final VoidCallback onTap;

  const _NavItemTile({
    super.key,
    required this.icon,
    required this.activeIcon,
    required this.label,
    required this.selected,
    required this.collapsed,
    required this.accentColor,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;

    final bgColor = selected
        ? accentColor.withValues(alpha: 0.12)
        : Colors.transparent;
    final fgColor = selected ? accentColor : colorScheme.onSurfaceVariant;

    final tile = Padding(
      padding: const EdgeInsets.symmetric(vertical: 2),
      child: Material(
        color: bgColor,
        borderRadius: BorderRadius.circular(10),
        child: InkWell(
          borderRadius: BorderRadius.circular(10),
          onTap: onTap,
          child: Container(
            height: 42,
            padding: EdgeInsets.symmetric(horizontal: collapsed ? 0 : 12),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(10),
              border: selected
                  ? Border.all(color: accentColor.withValues(alpha: 0.28))
                  : null,
            ),
            child: Row(
              mainAxisAlignment: collapsed
                  ? MainAxisAlignment.center
                  : MainAxisAlignment.start,
              children: [
                Icon(
                  selected ? activeIcon : icon,
                  size: 20,
                  color: fgColor,
                ),
                if (!collapsed) ...[
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      label,
                      style: theme.textTheme.bodyMedium?.copyWith(
                        fontWeight: selected ? FontWeight.w600 : FontWeight.w500,
                        color: selected ? colorScheme.onSurface : fgColor,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );

    if (collapsed) {
      return Tooltip(message: label, child: tile);
    }
    return tile;
  }
}

class _NavbarFooter extends StatelessWidget {
  final CurrentUser user;
  final bool collapsed;
  final VoidCallback onLogout;

  const _NavbarFooter({
    required this.user,
    required this.collapsed,
    required this.onLogout,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
      child: collapsed
          ? Center(
              child: CircleAvatar(
                radius: 16,
                backgroundColor: colorScheme.primaryContainer,
                child: Text(
                  user.displayName.isNotEmpty
                      ? user.displayName.substring(0, 1).toUpperCase()
                      : 'U',
                  style: theme.textTheme.labelMedium?.copyWith(
                    fontWeight: FontWeight.bold,
                    color: colorScheme.onPrimaryContainer,
                  ),
                ),
              ),
            )
          : Row(
              children: [
                CircleAvatar(
                  radius: 16,
                  backgroundColor: colorScheme.primaryContainer,
                  child: Text(
                    user.displayName.isNotEmpty
                        ? user.displayName.substring(0, 1).toUpperCase()
                        : 'U',
                    style: theme.textTheme.labelMedium?.copyWith(
                      fontWeight: FontWeight.bold,
                      color: colorScheme.onPrimaryContainer,
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        user.displayName,
                        style: theme.textTheme.bodySmall?.copyWith(
                          fontWeight: FontWeight.w600,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      Text(
                        user.isAdmin ? 'Administrator' : 'Team Member',
                        style: theme.textTheme.labelSmall?.copyWith(
                          color: colorScheme.onSurfaceVariant,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ],
                  ),
                ),
              ],
            ),
    );
  }
}
