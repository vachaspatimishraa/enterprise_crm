import 'package:material_ui/material_ui.dart';
import '../../domain/entities/lead.dart';
import '../utils/lead_display_formatters.dart';

export '../utils/lead_display_formatters.dart';

class LeadListCard extends StatelessWidget {
  final Lead lead;
  final void Function(Lead lead)? onViewLead;
  final bool isSelectionMode;
  final bool isSelected;
  final ValueChanged<bool?>? onSelectChanged;

  const LeadListCard({
    super.key,
    required this.lead,
    this.onViewLead,
    this.isSelectionMode = false,
    this.isSelected = false,
    this.onSelectChanged,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final canSelect = !lead.isAssigned;

    return Card(
      elevation: 0,
      color: (isSelectionMode && isSelected)
          ? colorScheme.primaryContainer.withValues(alpha: 0.45)
          : colorScheme.surfaceContainerLowest,
      shape: RoundedRectangleBorder(
        side: BorderSide(
          color: (isSelectionMode && isSelected)
              ? colorScheme.primary
              : colorScheme.outlineVariant,
        ),
        borderRadius: BorderRadius.circular(14),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: isSelectionMode
            ? (canSelect ? () => onSelectChanged?.call(!isSelected) : null)
            : (onViewLead != null ? () => onViewLead!(lead) : null),
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // 1. Header: Name & View Action (or Checkbox in selection mode)
              Row(
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  if (isSelectionMode) ...[
                    Checkbox(
                      key: Key('lead_select_checkbox_${lead.id}'),
                      value: isSelected,
                      onChanged: canSelect ? onSelectChanged : null,
                    ),
                    const SizedBox(width: 8),
                  ],
                  Expanded(
                    child: Text(
                      formatLeadName(lead.name),
                      style: theme.textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.bold,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  if (!isSelectionMode) ...[
                    const SizedBox(width: 8),
                    OutlinedButton.icon(
                      onPressed: onViewLead != null
                          ? () => onViewLead!(lead)
                          : null,
                      icon: const Icon(Icons.visibility_outlined, size: 16),
                      label: const Text('View'),
                      style: OutlinedButton.styleFrom(
                        visualDensity: VisualDensity.compact,
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 4,
                        ),
                      ),
                    ),
                  ],
                ],
              ),
              const SizedBox(height: 8),

              // 2. Phone & Email
              Row(
                children: [
                  Icon(
                    Icons.phone_outlined,
                    size: 14,
                    color: colorScheme.onSurfaceVariant,
                  ),
                  const SizedBox(width: 4),
                  Expanded(
                    child: Text(
                      formatLeadPhone(lead.phone),
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: colorScheme.onSurfaceVariant,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 4),
              Row(
                children: [
                  Icon(
                    Icons.email_outlined,
                    size: 14,
                    color: colorScheme.onSurfaceVariant,
                  ),
                  const SizedBox(width: 4),
                  Expanded(
                    child: Text(
                      formatLeadEmail(lead.email),
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: colorScheme.onSurfaceVariant,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),

              // 3. Metadata Badges (Source, Category, Priority, Status, Assignment)
              Wrap(
                spacing: 8,
                runSpacing: 6,
                children: [
                  _LeadBadge(
                    label: formatLeadSource(lead.source),
                    icon: Icons.source_outlined,
                    backgroundColor: colorScheme.surfaceContainerHighest,
                    foregroundColor: colorScheme.onSurfaceVariant,
                  ),
                  if (lead.metadata?['category'] != null &&
                      lead.metadata!['category']!.trim().isNotEmpty)
                    _LeadBadge(
                      label: lead.metadata!['category']!.trim(),
                      icon: Icons.category_outlined,
                      backgroundColor: colorScheme.primaryContainer,
                      foregroundColor: colorScheme.onPrimaryContainer,
                    ),
                  if (lead.metadata?['priority'] != null &&
                      lead.metadata!['priority']!.trim().isNotEmpty)
                    _LeadBadge(
                      label: lead.metadata!['priority']!.trim(),
                      icon: Icons.flag_outlined,
                      backgroundColor: Colors.orange.withValues(alpha: 0.14),
                      foregroundColor: Colors.deepOrange,
                    ),
                  if ((lead.city != null && lead.city!.trim().isNotEmpty) ||
                      (lead.state != null && lead.state!.trim().isNotEmpty))
                    _LeadBadge(
                      label: [
                        lead.city?.trim(),
                        lead.state?.trim(),
                      ].where((e) => e != null && e.isNotEmpty).join(', '),
                      icon: Icons.location_on_outlined,
                      backgroundColor: colorScheme.surfaceContainerHighest,
                      foregroundColor: colorScheme.onSurfaceVariant,
                    ),
                  _LeadBadge(
                    label: formatLeadStatus(lead.status),
                    icon: Icons.flag_outlined,
                    backgroundColor: colorScheme.surfaceContainerHighest,
                    foregroundColor: colorScheme.onSurfaceVariant,
                  ),
                  _LeadBadge(
                    label: formatLeadAssignee(lead),
                    icon: lead.isAssigned ? Icons.person : Icons.person_outline,
                    backgroundColor: lead.isAssigned
                        ? colorScheme.secondaryContainer
                        : colorScheme.surfaceContainerHighest,
                    foregroundColor: lead.isAssigned
                        ? colorScheme.onSecondaryContainer
                        : colorScheme.onSurfaceVariant,
                  ),
                ],
              ),
              const SizedBox(height: 10),

              // 4. Footer: Created Date & Timestamp
              Text(
                'Created: ${formatLeadDateTime(lead.createdAt)}',
                key: Key('lead_created_at_${lead.id}'),
                style: theme.textTheme.labelSmall?.copyWith(
                  color: colorScheme.onSurfaceVariant.withAlpha(180),
                ),
                overflow: TextOverflow.ellipsis,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _LeadBadge extends StatelessWidget {
  final String label;
  final IconData icon;
  final Color backgroundColor;
  final Color foregroundColor;

  const _LeadBadge({
    required this.label,
    required this.icon,
    required this.backgroundColor,
    required this.foregroundColor,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: backgroundColor,
        borderRadius: BorderRadius.circular(6),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 12, color: foregroundColor),
          const SizedBox(width: 4),
          Flexible(
            child: Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w500,
                color: foregroundColor,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
