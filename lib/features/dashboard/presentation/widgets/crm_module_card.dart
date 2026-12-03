import 'package:material_ui/material_ui.dart';

import '../../../auth/domain/entities/crm_module.dart';
import '../mappers/crm_module_presentation.dart';

/// Interactive card representing a CRM business module with hover polish
/// and optional live status badge.
class CrmModuleCard extends StatefulWidget {
  final CrmModule module;
  final VoidCallback onTap;
  final String? badgeLabel;

  const CrmModuleCard({
    super.key,
    required this.module,
    required this.onTap,
    this.badgeLabel,
  });

  @override
  State<CrmModuleCard> createState() => _CrmModuleCardState();
}

class _CrmModuleCardState extends State<CrmModuleCard> {
  bool _isHovered = false;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final accent = widget.module.accentColor;

    return Card(
      key: Key('module_card_${widget.module.name}'),
      elevation: _isHovered ? 2 : 0,
      shadowColor: accent.withValues(alpha: 0.16),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
        side: BorderSide(
          color: _isHovered
              ? accent.withValues(alpha: 0.65)
              : colorScheme.outlineVariant,
          width: _isHovered ? 1.4 : 1.0,
        ),
      ),
      color: _isHovered
          ? colorScheme.surfaceContainerLow
          : colorScheme.surfaceContainerLowest,
      clipBehavior: Clip.antiAlias,
      child: MouseRegion(
        onEnter: (_) => setState(() => _isHovered = true),
        onExit: (_) => setState(() => _isHovered = false),
        child: InkWell(
          onTap: widget.onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(
              horizontal: 16.0,
              vertical: 14.0,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.all(8),
                      decoration: BoxDecoration(
                        color: accent.withValues(alpha: 0.14),
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Icon(
                        widget.module.icon,
                        size: 22,
                        color: accent,
                      ),
                    ),
                    const SizedBox(width: 8),
                    const Spacer(),
                    if (widget.badgeLabel != null) ...[
                      Flexible(
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 3,
                          ),
                          decoration: BoxDecoration(
                            color: accent.withValues(alpha: 0.12),
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: Text(
                            widget.badgeLabel!,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: theme.textTheme.labelSmall?.copyWith(
                              color: accent,
                              fontWeight: FontWeight.w700,
                              fontSize: 10.5,
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 6),
                    ],
                    Icon(
                      Icons.arrow_forward_ios,
                      size: 12,
                      color: _isHovered
                          ? accent
                          : colorScheme.onSurfaceVariant.withValues(alpha: 0.6),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                Text(
                  widget.module.displayName,
                  style: theme.textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w600,
                    fontSize: 15,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                const SizedBox(height: 4),
                Text(
                  widget.module.subtitle,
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
