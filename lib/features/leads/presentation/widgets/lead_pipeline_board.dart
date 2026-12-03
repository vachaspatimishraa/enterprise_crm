import 'package:material_ui/material_ui.dart';

import '../../domain/entities/lead.dart';
import '../utils/lead_display_formatters.dart';

/// Horizontal stage-grouped Kanban pipeline view for Leads.
class LeadPipelineBoard extends StatelessWidget {
  final List<Lead> leads;
  final void Function(Lead lead)? onViewLead;
  final bool isInsideScrollable;

  const LeadPipelineBoard({
    super.key,
    required this.leads,
    this.onViewLead,
    this.isInsideScrollable = false,
  });

  Color _stageColor(String stage, ColorScheme colorScheme) {
    final lower = stage.toLowerCase();
    if (lower.contains('new')) return colorScheme.primary;
    if (lower.contains('follow')) return const Color(0xFF0284C7);
    if (lower.contains('review') || lower.contains('contact')) {
      return const Color(0xFFD97706);
    }
    if (lower.contains('qualif') || lower.contains('proposal')) {
      return const Color(0xFF7C3AED);
    }
    if (lower.contains('won') ||
        lower.contains('closed') ||
        lower.contains('converted')) {
      return const Color(0xFF16A34A);
    }
    if (lower.contains('lost') || lower.contains('irrelevant')) {
      return colorScheme.error;
    }
    return colorScheme.secondary;
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;

    final Map<String, List<Lead>> grouped = {};
    for (final lead in leads) {
      final rawStatus = formatLeadStatus(lead.status);
      final stage = rawStatus == '—' ? 'Unstaged' : rawStatus;
      grouped.putIfAbsent(stage, () => []).add(lead);
    }

    final stages = grouped.keys.toList();

    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
      child: SizedBox(
        height: isInsideScrollable ? 380 : null,
        child: ListView.separated(
          key: const Key('lead_pipeline_board_list'),
          scrollDirection: Axis.horizontal,
          itemCount: stages.length,
          separatorBuilder: (_, _) => const SizedBox(width: 14),
          itemBuilder: (context, index) {
            final stage = stages[index];
            final stageLeads = grouped[stage]!;
            final stageColor = _stageColor(stage, colorScheme);

            return Container(
              key: Key('lead_pipeline_column_$stage'),
              width: 290,
              decoration: BoxDecoration(
                color: colorScheme.surfaceContainerLow,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(
                  color: colorScheme.outlineVariant.withValues(alpha: 0.8),
                ),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  // Stage Header
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 12,
                    ),
                    decoration: BoxDecoration(
                      color: stageColor.withValues(alpha: 0.08),
                      borderRadius: const BorderRadius.vertical(
                        top: Radius.circular(13),
                      ),
                      border: Border(
                        bottom: BorderSide(
                          color: colorScheme.outlineVariant.withValues(
                            alpha: 0.6,
                          ),
                        ),
                      ),
                    ),
                    child: Row(
                      children: [
                        Container(
                          width: 8,
                          height: 8,
                          decoration: BoxDecoration(
                            color: stageColor,
                            shape: BoxShape.circle,
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            stage,
                            style: theme.textTheme.titleSmall?.copyWith(
                              fontWeight: FontWeight.w700,
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 2,
                          ),
                          decoration: BoxDecoration(
                            color: stageColor.withValues(alpha: 0.16),
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: Text(
                            '${stageLeads.length}',
                            style: theme.textTheme.labelSmall?.copyWith(
                              color: stageColor,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),

                  // Cards inside Stage
                  Expanded(
                    child: ListView.separated(
                      padding: const EdgeInsets.all(10),
                      itemCount: stageLeads.length,
                      separatorBuilder: (_, _) => const SizedBox(height: 8),
                      itemBuilder: (context, cardIndex) {
                        final lead = stageLeads[cardIndex];
                        return Card(
                          key: Key('lead_pipeline_card_${lead.id}'),
                          margin: EdgeInsets.zero,
                          elevation: 0,
                          color: colorScheme.surfaceContainerLowest,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(10),
                            side: BorderSide(color: colorScheme.outlineVariant),
                          ),
                          clipBehavior: Clip.antiAlias,
                          child: InkWell(
                            onTap: onViewLead != null
                                ? () => onViewLead!(lead)
                                : null,
                            child: Padding(
                              padding: const EdgeInsets.all(12),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Text(
                                    formatLeadName(lead.name),
                                    style: theme.textTheme.bodyMedium?.copyWith(
                                      fontWeight: FontWeight.w700,
                                    ),
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                  const SizedBox(height: 4),
                                  Text(
                                    formatLeadPhone(lead.phone) != '—'
                                        ? formatLeadPhone(lead.phone)
                                        : formatLeadEmail(lead.email),
                                    style: theme.textTheme.bodySmall?.copyWith(
                                      color: colorScheme.onSurfaceVariant,
                                    ),
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                  const SizedBox(height: 10),
                                  Row(
                                    children: [
                                      Container(
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 6,
                                          vertical: 2,
                                        ),
                                        decoration: BoxDecoration(
                                          color: colorScheme
                                              .surfaceContainerHighest,
                                          borderRadius: BorderRadius.circular(
                                            5,
                                          ),
                                        ),
                                        child: Text(
                                          formatLeadSource(lead.source),
                                          style: theme.textTheme.labelSmall
                                              ?.copyWith(
                                            fontSize: 10.5,
                                            color: colorScheme.onSurfaceVariant,
                                          ),
                                        ),
                                      ),
                                      const Spacer(),
                                      Icon(
                                        lead.isAssigned
                                            ? Icons.person
                                            : Icons.person_outline,
                                        size: 13,
                                        color: lead.isAssigned
                                            ? colorScheme.primary
                                            : colorScheme.onSurfaceVariant,
                                      ),
                                      const SizedBox(width: 4),
                                      Flexible(
                                        child: Text(
                                          formatLeadAssignee(lead),
                                          style: theme.textTheme.labelSmall
                                              ?.copyWith(
                                            color: lead.isAssigned
                                                ? colorScheme.primary
                                                : colorScheme.onSurfaceVariant,
                                            fontWeight: FontWeight.w600,
                                          ),
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                        ),
                                      ),
                                    ],
                                  ),
                                ],
                              ),
                            ),
                          ),
                        );
                      },
                    ),
                  ),
                ],
              ),
            );
          },
        ),
      ),
    );
  }
}
