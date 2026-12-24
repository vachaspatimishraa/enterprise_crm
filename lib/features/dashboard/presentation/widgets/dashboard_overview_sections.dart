import 'package:material_ui/material_ui.dart';

import '../../../approvals/domain/entities/approval_priority.dart';
import '../../../approvals/domain/entities/approval_request.dart';
import '../../../calling/domain/entities/lead_follow_up.dart';
import '../../../inventory/domain/entities/inventory_item_summary.dart';
import '../../../inventory/domain/entities/inventory_stock_status.dart';
import '../../../leads/domain/entities/lead.dart';
import '../mappers/crm_module_presentation.dart';

/// Data model for a single KPI summary card on the overview dashboard.
class DashboardKpiCardData {
  final String title;
  final String value;
  final String subtitle;
  final IconData icon;
  final Color color;
  final String? badgeText;
  final VoidCallback? onTap;

  const DashboardKpiCardData({
    required this.title,
    required this.value,
    required this.subtitle,
    required this.icon,
    required this.color,
    this.badgeText,
    this.onTap,
  });
}

/// Responsive grid of executive KPI cards.
class DashboardKpiGrid extends StatelessWidget {
  final List<DashboardKpiCardData> items;

  const DashboardKpiGrid({super.key, required this.items});

  @override
  Widget build(BuildContext context) {
    if (items.isEmpty) return const SizedBox.shrink();

    return LayoutBuilder(
      builder: (context, constraints) {
        final width = constraints.maxWidth;
        final columns = width < 520
            ? 1
            : width < 900
                ? 2
                : items.length >= 4
                    ? 4
                    : items.length;
        const spacing = 14.0;
        final cardWidth = (width - spacing * (columns - 1)) / columns;

        return Wrap(
          spacing: spacing,
          runSpacing: spacing,
          children: [
            for (final item in items)
              SizedBox(
                width: cardWidth,
                child: _KpiSummaryCard(data: item),
              ),
          ],
        );
      },
    );
  }
}

class _KpiSummaryCard extends StatelessWidget {
  final DashboardKpiCardData data;

  const _KpiSummaryCard({required this.data});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;

    return Material(
      color: colorScheme.surfaceContainerLow,
      borderRadius: BorderRadius.circular(14),
      child: InkWell(
        onTap: data.onTap,
        borderRadius: BorderRadius.circular(14),
        child: Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(14),
            border: Border.all(
              color: colorScheme.outlineVariant.withValues(alpha: 0.7),
            ),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(9),
                    decoration: BoxDecoration(
                      color: data.color.withValues(alpha: 0.14),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Icon(data.icon, size: 20, color: data.color),
                  ),
                  const Spacer(),
                  if (data.badgeText != null)
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 3,
                      ),
                      decoration: BoxDecoration(
                        color: data.color.withValues(alpha: 0.14),
                        borderRadius: BorderRadius.circular(999),
                      ),
                      child: Text(
                        data.badgeText!,
                        style: theme.textTheme.labelSmall?.copyWith(
                          color: data.color,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                ],
              ),
              const SizedBox(height: 14),
              Text(
                data.value,
                style: theme.textTheme.headlineMedium?.copyWith(
                  fontWeight: FontWeight.w800,
                  height: 1.05,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                data.title,
                style: theme.textTheme.titleSmall?.copyWith(
                  fontWeight: FontWeight.w600,
                ),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
              const SizedBox(height: 2),
              Text(
                data.subtitle,
                style: theme.textTheme.bodySmall?.copyWith(
                  color: colorScheme.onSurfaceVariant,
                ),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Reusable panel container for dashboard queues and alerts.
class DashboardSectionPanel extends StatelessWidget {
  final String title;
  final IconData icon;
  final Color accentColor;
  final String? actionLabel;
  final VoidCallback? onAction;
  final Widget child;

  const DashboardSectionPanel({
    super.key,
    required this.title,
    required this.icon,
    required this.accentColor,
    this.actionLabel,
    this.onAction,
    required this.child,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: colorScheme.surfaceContainerLow,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: colorScheme.outlineVariant.withValues(alpha: 0.7),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(icon, size: 18, color: accentColor),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  title,
                  style: theme.textTheme.titleSmall?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              if (actionLabel != null && onAction != null)
                TextButton(
                  onPressed: onAction,
                  style: TextButton.styleFrom(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 4,
                    ),
                    minimumSize: Size.zero,
                    tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                  ),
                  child: Text(actionLabel!),
                ),
            ],
          ),
          const SizedBox(height: 12),
          child,
        ],
      ),
    );
  }
}

/// Pending approvals action queue.
class PendingApprovalsQueuePanel extends StatelessWidget {
  final List<ApprovalRequest> approvals;
  final ValueChanged<ApprovalRequest> onTapApproval;
  final VoidCallback? onViewAll;

  const PendingApprovalsQueuePanel({
    super.key,
    required this.approvals,
    required this.onTapApproval,
    this.onViewAll,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;

    return DashboardSectionPanel(
      title: 'Pending Approvals Queue',
      icon: Icons.fact_check_outlined,
      accentColor: const Color(0xFFD97706),
      actionLabel: onViewAll != null ? 'Open Queue' : null,
      onAction: onViewAll,
      child: approvals.isEmpty
          ? _EmptyQueueMessage(
              icon: Icons.check_circle_outline_rounded,
              message: 'All caught up — no pending approvals.',
            )
          : Column(
              children: [
                for (var i = 0; i < approvals.length; i++) ...[
                  if (i > 0)
                    Divider(
                      height: 12,
                      color: colorScheme.outlineVariant.withValues(alpha: 0.4),
                    ),
                  _ApprovalRow(
                    approval: approvals[i],
                    onTap: () => onTapApproval(approvals[i]),
                    theme: theme,
                    colorScheme: colorScheme,
                  ),
                ],
              ],
            ),
    );
  }
}

class _ApprovalRow extends StatelessWidget {
  final ApprovalRequest approval;
  final VoidCallback onTap;
  final ThemeData theme;
  final ColorScheme colorScheme;

  const _ApprovalRow({
    required this.approval,
    required this.onTap,
    required this.theme,
    required this.colorScheme,
  });

  @override
  Widget build(BuildContext context) {
    final isUrgent = approval.priority == ApprovalPriority.urgent ||
        approval.priority == ApprovalPriority.high;
    final badgeColor = isUrgent ? colorScheme.error : const Color(0xFFD97706);

    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(8),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 6, horizontal: 4),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    approval.entityTitle,
                    style: theme.textTheme.bodyMedium?.copyWith(
                      fontWeight: FontWeight.w600,
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  const SizedBox(height: 2),
                  Text(
                    '${approval.requestNumber} · ${approval.requesterName} · ${approval.module.displayName}',
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: colorScheme.onSurfaceVariant,
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
              decoration: BoxDecoration(
                color: badgeColor.withValues(alpha: 0.12),
                borderRadius: BorderRadius.circular(999),
              ),
              child: Text(
                approval.priority.name.toUpperCase(),
                style: theme.textTheme.labelSmall?.copyWith(
                  color: badgeColor,
                  fontWeight: FontWeight.w700,
                  fontSize: 10,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Leads needing attention (unassigned for Admin, or assigned for User).
class LeadsAttentionPanel extends StatelessWidget {
  final String title;
  final String emptyMessage;
  final List<Lead> leads;
  final ValueChanged<Lead> onTapLead;
  final VoidCallback? onViewAll;

  const LeadsAttentionPanel({
    super.key,
    required this.title,
    required this.emptyMessage,
    required this.leads,
    required this.onTapLead,
    this.onViewAll,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;

    return DashboardSectionPanel(
      title: title,
      icon: Icons.leaderboard_outlined,
      accentColor: const Color(0xFF15803D),
      actionLabel: onViewAll != null ? 'View Leads' : null,
      onAction: onViewAll,
      child: leads.isEmpty
          ? _EmptyQueueMessage(
              icon: Icons.person_search_outlined,
              message: emptyMessage,
            )
          : Column(
              children: [
                for (var i = 0; i < leads.length; i++) ...[
                  if (i > 0)
                    Divider(
                      height: 12,
                      color: colorScheme.outlineVariant.withValues(alpha: 0.4),
                    ),
                  _LeadRow(
                    lead: leads[i],
                    onTap: () => onTapLead(leads[i]),
                    theme: theme,
                    colorScheme: colorScheme,
                  ),
                ],
              ],
            ),
    );
  }
}

class _LeadRow extends StatelessWidget {
  final Lead lead;
  final VoidCallback onTap;
  final ThemeData theme;
  final ColorScheme colorScheme;

  const _LeadRow({
    required this.lead,
    required this.onTap,
    required this.theme,
    required this.colorScheme,
  });

  @override
  Widget build(BuildContext context) {
    final displayTitle = (lead.name != null && lead.name!.trim().isNotEmpty)
        ? lead.name!
        : (lead.businessName ?? 'Unnamed Lead');
    final contactInfo = [
      if (lead.businessName != null &&
          lead.businessName!.trim().isNotEmpty &&
          lead.businessName != displayTitle)
        lead.businessName!,
      if (lead.phone != null && lead.phone!.trim().isNotEmpty) lead.phone!,
      if (lead.city != null && lead.city!.trim().isNotEmpty) lead.city!,
    ].join(' · ');

    final chipLabel = !lead.isAssigned
        ? 'UNASSIGNED'
        : (lead.status?.value.toUpperCase() ?? 'ACTIVE');
    final chipColor =
        !lead.isAssigned ? const Color(0xFFEA580C) : const Color(0xFF15803D);

    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(8),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 6, horizontal: 4),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    displayTitle,
                    style: theme.textTheme.bodyMedium?.copyWith(
                      fontWeight: FontWeight.w600,
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  if (contactInfo.isNotEmpty) ...[
                    const SizedBox(height: 2),
                    Text(
                      contactInfo,
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: colorScheme.onSurfaceVariant,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ],
                ],
              ),
            ),
            const SizedBox(width: 8),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
              decoration: BoxDecoration(
                color: chipColor.withValues(alpha: 0.12),
                borderRadius: BorderRadius.circular(999),
              ),
              child: Text(
                chipLabel,
                style: theme.textTheme.labelSmall?.copyWith(
                  color: chipColor,
                  fontWeight: FontWeight.w700,
                  fontSize: 10,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Low & Out-of-Stock Inventory Alerts panel.
class InventoryAlertsPanel extends StatelessWidget {
  final List<InventoryItemSummary> alerts;
  final ValueChanged<InventoryItemSummary> onTapItem;
  final VoidCallback? onViewAll;

  const InventoryAlertsPanel({
    super.key,
    required this.alerts,
    required this.onTapItem,
    this.onViewAll,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;

    return DashboardSectionPanel(
      title: 'Inventory Stock Alerts',
      icon: Icons.warning_amber_rounded,
      accentColor: const Color(0xFF059669),
      actionLabel: onViewAll != null ? 'Open Inventory' : null,
      onAction: onViewAll,
      child: alerts.isEmpty
          ? const _EmptyQueueMessage(
              icon: Icons.inventory_2_outlined,
              message: 'All tracked items are adequately stocked.',
            )
          : Column(
              children: [
                for (var i = 0; i < alerts.length; i++) ...[
                  if (i > 0)
                    Divider(
                      height: 12,
                      color: colorScheme.outlineVariant.withValues(alpha: 0.4),
                    ),
                  _InventoryAlertRow(
                    summary: alerts[i],
                    onTap: () => onTapItem(alerts[i]),
                    theme: theme,
                    colorScheme: colorScheme,
                  ),
                ],
              ],
            ),
    );
  }
}

class _InventoryAlertRow extends StatelessWidget {
  final InventoryItemSummary summary;
  final VoidCallback onTap;
  final ThemeData theme;
  final ColorScheme colorScheme;

  const _InventoryAlertRow({
    required this.summary,
    required this.onTap,
    required this.theme,
    required this.colorScheme,
  });

  @override
  Widget build(BuildContext context) {
    final isOut = summary.stockStatus == InventoryStockStatus.outOfStock;
    final badgeColor = isOut ? colorScheme.error : const Color(0xFFD97706);

    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(8),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 6, horizontal: 4),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    summary.item.name,
                    style: theme.textTheme.bodyMedium?.copyWith(
                      fontWeight: FontWeight.w600,
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  const SizedBox(height: 2),
                  Text(
                    'SKU: ${summary.item.sku} · On hand: ${summary.quantityOnHand.toStringAsFixed(0)} ${summary.item.unit}',
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: colorScheme.onSurfaceVariant,
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
              decoration: BoxDecoration(
                color: badgeColor.withValues(alpha: 0.12),
                borderRadius: BorderRadius.circular(999),
              ),
              child: Text(
                isOut ? 'OUT OF STOCK' : 'LOW STOCK',
                style: theme.textTheme.labelSmall?.copyWith(
                  color: badgeColor,
                  fontWeight: FontWeight.w700,
                  fontSize: 10,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Upcoming Follow-Ups panel for User Dashboard.
class UpcomingFollowUpsPanel extends StatelessWidget {
  final List<LeadFollowUp> followUps;
  final ValueChanged<LeadFollowUp> onTapFollowUp;
  final VoidCallback? onViewAll;

  const UpcomingFollowUpsPanel({
    super.key,
    required this.followUps,
    required this.onTapFollowUp,
    this.onViewAll,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final now = DateTime.now();

    return DashboardSectionPanel(
      title: 'Upcoming Follow-Ups',
      icon: Icons.phone_callback_outlined,
      accentColor: const Color(0xFF0284C7),
      actionLabel: onViewAll != null ? 'Open Calling' : null,
      onAction: onViewAll,
      child: followUps.isEmpty
          ? const _EmptyQueueMessage(
              icon: Icons.event_available_outlined,
              message: 'No pending follow-ups scheduled.',
            )
          : Column(
              children: [
                for (var i = 0; i < followUps.length; i++) ...[
                  if (i > 0)
                    Divider(
                      height: 12,
                      color: colorScheme.outlineVariant.withValues(alpha: 0.4),
                    ),
                  Builder(
                    builder: (_) {
                      final f = followUps[i];
                      final isOverdue = f.scheduledAt.isBefore(now);
                      final badgeColor =
                          isOverdue ? colorScheme.error : const Color(0xFF0284C7);
                      final dateStr =
                          '${f.scheduledAt.year}-${f.scheduledAt.month.toString().padLeft(2, '0')}-${f.scheduledAt.day.toString().padLeft(2, '0')} '
                          '${f.scheduledAt.hour.toString().padLeft(2, '0')}:${f.scheduledAt.minute.toString().padLeft(2, '0')}';
                      return InkWell(
                        onTap: () => onTapFollowUp(f),
                        borderRadius: BorderRadius.circular(8),
                        child: Padding(
                          padding: const EdgeInsets.symmetric(
                            vertical: 6,
                            horizontal: 4,
                          ),
                          child: Row(
                            children: [
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      'Lead #${f.leadId}',
                                      style: theme.textTheme.bodyMedium
                                          ?.copyWith(
                                        fontWeight: FontWeight.w600,
                                      ),
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                    ),
                                    const SizedBox(height: 2),
                                    Text(
                                      'Scheduled: $dateStr',
                                      style: theme.textTheme.bodySmall
                                          ?.copyWith(
                                        color: colorScheme.onSurfaceVariant,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 8,
                                  vertical: 3,
                                ),
                                decoration: BoxDecoration(
                                  color: badgeColor.withValues(alpha: 0.12),
                                  borderRadius: BorderRadius.circular(999),
                                ),
                                child: Text(
                                  isOverdue ? 'OVERDUE' : 'SCHEDULED',
                                  style: theme.textTheme.labelSmall?.copyWith(
                                    color: badgeColor,
                                    fontWeight: FontWeight.w700,
                                    fontSize: 10,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      );
                    },
                  ),
                ],
              ],
            ),
    );
  }
}

/// Visual operations health breakdown panel.
class OperationsHealthPanel extends StatelessWidget {
  final int totalLeads;
  final int unassignedLeads;
  final int totalInventoryItems;
  final int lowOrOutStockCount;
  final int pendingApprovals;

  const OperationsHealthPanel({
    super.key,
    required this.totalLeads,
    required this.unassignedLeads,
    required this.totalInventoryItems,
    required this.lowOrOutStockCount,
    required this.pendingApprovals,
  });

  @override
  Widget build(BuildContext context) {
    final assignedRatio = totalLeads > 0
        ? ((totalLeads - unassignedLeads) / totalLeads).clamp(0.0, 1.0)
        : 1.0;
    final stockHealthyRatio = totalInventoryItems > 0
        ? ((totalInventoryItems - lowOrOutStockCount) / totalInventoryItems)
            .clamp(0.0, 1.0)
        : 1.0;

    return DashboardSectionPanel(
      title: 'Operations Health Snapshot',
      icon: Icons.analytics_outlined,
      accentColor: Theme.of(context).colorScheme.primary,
      child: Column(
        children: [
          _HealthBarRow(
            label: 'Lead Assignment Coverage',
            valueLabel: totalLeads > 0
                ? '${totalLeads - unassignedLeads}/$totalLeads assigned'
                : 'No leads',
            ratio: assignedRatio,
            color: const Color(0xFF15803D),
          ),
          const SizedBox(height: 14),
          _HealthBarRow(
            label: 'Inventory Stock Health',
            valueLabel: totalInventoryItems > 0
                ? '${totalInventoryItems - lowOrOutStockCount}/$totalInventoryItems healthy'
                : 'No items',
            ratio: stockHealthyRatio,
            color: const Color(0xFF059669),
          ),
          const SizedBox(height: 14),
          _HealthBarRow(
            label: 'Approval Queue Clear Rate',
            valueLabel: pendingApprovals == 0
                ? 'Queue clear'
                : '$pendingApprovals awaiting review',
            ratio: pendingApprovals == 0 ? 1.0 : 0.4,
            color: pendingApprovals == 0
                ? const Color(0xFF059669)
                : const Color(0xFFD97706),
          ),
        ],
      ),
    );
  }
}

class _HealthBarRow extends StatelessWidget {
  final String label;
  final String valueLabel;
  final double ratio;
  final Color color;

  const _HealthBarRow({
    required this.label,
    required this.valueLabel,
    required this.ratio,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Expanded(
              child: Text(
                label,
                style: theme.textTheme.bodySmall?.copyWith(
                  fontWeight: FontWeight.w600,
                ),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ),
            const SizedBox(width: 8),
            Text(
              valueLabel,
              style: theme.textTheme.labelSmall?.copyWith(
                color: colorScheme.onSurfaceVariant,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
        ),
        const SizedBox(height: 6),
        ClipRRect(
          borderRadius: BorderRadius.circular(999),
          child: LinearProgressIndicator(
            value: ratio,
            minHeight: 7,
            backgroundColor: colorScheme.surfaceContainerHighest,
            valueColor: AlwaysStoppedAnimation<Color>(color),
          ),
        ),
      ],
    );
  }
}

class _EmptyQueueMessage extends StatelessWidget {
  final IconData icon;
  final String message;

  const _EmptyQueueMessage({required this.icon, required this.message});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 14),
      child: Row(
        children: [
          Icon(icon, size: 18, color: colorScheme.onSurfaceVariant),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              message,
              style: theme.textTheme.bodySmall?.copyWith(
                color: colorScheme.onSurfaceVariant,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
