import 'package:material_ui/material_ui.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import '../../../../core/localization/crm_localizations.dart';
import '../../data/services/lead_export_file_saver.dart';
import '../../domain/entities/lead_query.dart';
import '../../domain/entities/lead_source.dart';
import '../../domain/repositories/lead_repository.dart';
import '../bloc/lead_dashboard_cubit.dart';
import '../bloc/lead_dashboard_state.dart';
import '../services/lead_import_file_picker.dart';
import '../widgets/lead_export_dialog.dart';
import '../widgets/lead_quick_action.dart';
import 'lead_import_workflow_screen.dart';
import 'lead_list_screen.dart';

class LeadDashboardScreen extends StatelessWidget {
  final LeadDashboardCubit? cubit;
  final LeadRepository? repository;
  final void Function(LeadQuery query)? onNavigateToLeads;
  final VoidCallback? onAddLead;
  final VoidCallback? onImportLeads;
  final VoidCallback? onDistributeLeads;
  final VoidCallback? onExportLeads;
  final LeadImportFilePicker? filePicker;
  final LeadExportFileSaver? fileSaver;
  final VoidCallback? onLogout;

  const LeadDashboardScreen({
    super.key,
    this.cubit,
    this.repository,
    this.onNavigateToLeads,
    this.onAddLead,
    this.onImportLeads,
    this.onDistributeLeads,
    this.onExportLeads,
    this.filePicker,
    this.fileSaver,
    this.onLogout,
  });

  @override
  Widget build(BuildContext context) {
    if (cubit != null) {
      return BlocProvider.value(
        value: cubit!,
        child: _LeadDashboardView(
          onNavigateToLeads: onNavigateToLeads,
          onAddLead: onAddLead,
          onImportLeads: onImportLeads,
          onDistributeLeads: onDistributeLeads,
          onExportLeads: onExportLeads,
          repository: repository,
          filePicker: filePicker,
          fileSaver: fileSaver,
          onLogout: onLogout,
        ),
      );
    }

    if (repository != null) {
      return BlocProvider(
        create: (_) => LeadDashboardCubit(repository!)..loadDashboard(),
        child: _LeadDashboardView(
          onNavigateToLeads: onNavigateToLeads,
          onAddLead: onAddLead,
          onImportLeads: onImportLeads,
          onDistributeLeads: onDistributeLeads,
          onExportLeads: onExportLeads,
          repository: repository,
          filePicker: filePicker,
          fileSaver: fileSaver,
          onLogout: onLogout,
        ),
      );
    }

    // Attempt to use already provided Cubit from ancestor context
    return _LeadDashboardView(
      onNavigateToLeads: onNavigateToLeads,
      onAddLead: onAddLead,
      onImportLeads: onImportLeads,
      onDistributeLeads: onDistributeLeads,
      onExportLeads: onExportLeads,
      repository: repository,
      filePicker: filePicker,
      fileSaver: fileSaver,
      onLogout: onLogout,
    );
  }
}

class _LeadDashboardView extends StatelessWidget {
  final void Function(LeadQuery query)? onNavigateToLeads;
  final VoidCallback? onAddLead;
  final VoidCallback? onImportLeads;
  final VoidCallback? onDistributeLeads;
  final VoidCallback? onExportLeads;
  final LeadRepository? repository;
  final LeadImportFilePicker? filePicker;
  final LeadExportFileSaver? fileSaver;
  final VoidCallback? onLogout;

  const _LeadDashboardView({
    this.onNavigateToLeads,
    this.onAddLead,
    this.onImportLeads,
    this.onDistributeLeads,
    this.onExportLeads,
    this.repository,
    this.filePicker,
    this.fileSaver,
    this.onLogout,
  });

  void _showComingSoon(BuildContext context, String actionName) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text('$actionName will be connected in upcoming phases.'),
        duration: const Duration(seconds: 2),
      ),
    );
  }

  Future<void> _openLeadList(BuildContext context, LeadQuery query) async {
    if (onNavigateToLeads != null) {
      onNavigateToLeads!(query);
      return;
    }
    LeadRepository? repo = repository;
    if (repo == null) {
      try {
        repo = context.read<LeadRepository>();
      } catch (_) {}
    }
    if (repo == null) {
      _showComingSoon(context, 'View Leads');
      return;
    }

    final dashboardCubit = context.read<LeadDashboardCubit>();
    await Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => LeadListScreen(
          repository: repo,
          initialQuery: query,
          filePicker: filePicker,
          exportFileSaver: fileSaver,
        ),
      ),
    );
    if (context.mounted) {
      dashboardCubit.loadDashboard();
    }
  }

  Future<void> _openImportWorkflow(BuildContext context) async {
    LeadRepository? repo = repository;
    if (repo == null) {
      try {
        repo = context.read<LeadRepository>();
      } catch (_) {}
    }
    if (repo == null) {
      _showComingSoon(context, 'Import Leads');
      return;
    }

    final dashboardCubit = context.read<LeadDashboardCubit>();
    final result = await Navigator.of(context).push<bool>(
      MaterialPageRoute(
        builder: (_) =>
            LeadImportWorkflowScreen(repository: repo!, filePicker: filePicker),
      ),
    );
    if (result == true && context.mounted) {
      dashboardCubit.loadDashboard();
    }
  }

  Future<void> _openDistributeLeads(BuildContext context) async {
    LeadRepository? repo = repository;
    if (repo == null) {
      try {
        repo = context.read<LeadRepository>();
      } catch (_) {}
    }
    if (repo == null) {
      _showComingSoon(context, 'Distribute Leads');
      return;
    }

    final dashboardCubit = context.read<LeadDashboardCubit>();
    final result = await Navigator.of(context).push<bool>(
      MaterialPageRoute(
        builder: (_) =>
            LeadListScreen(repository: repo, isDistributionMode: true),
      ),
    );
    if (result == true && context.mounted) {
      dashboardCubit.loadDashboard();
    }
  }

  Future<void> _openExportDialog(BuildContext context) async {
    LeadRepository? repo = repository;
    if (repo == null) {
      try {
        repo = context.read<LeadRepository>();
      } catch (_) {}
    }
    if (repo == null) {
      _showComingSoon(context, 'Export Leads');
      return;
    }

    LeadExportFileSaver? saver = fileSaver;
    if (saver == null) {
      try {
        saver = context.read<LeadExportFileSaver>();
      } catch (_) {}
    }
    saver ??= const DefaultLeadExportFileSaver();

    final result = await showLeadExportDialog(
      context: context,
      repository: repo,
      fileSaver: saver,
      query: const LeadQuery(),
      contextExplanation: 'All Leads will be exported.',
    );
    if (result == true && context.mounted) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('Lead export saved.')));
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final l10n = CrmLocalizations.of(context);

    return Scaffold(
      appBar: AppBar(
        title: Text(l10n.leadManagement),
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh),
            tooltip: 'Refresh Dashboard',
            onPressed: () {
              context.read<LeadDashboardCubit>().loadDashboard();
            },
          ),
          if (onLogout != null)
            SizedBox(
              width: 1,
              height: 1,
              child: Opacity(
                opacity: 0.0,
                child: IconButton(
                  key: const Key('shell_logout_button'),
                  icon: const Icon(Icons.logout, size: 1),
                  onPressed: onLogout,
                ),
              ),
            ),
        ],
      ),
      body: BlocBuilder<LeadDashboardCubit, LeadDashboardState>(
        builder: (context, state) {
          return switch (state) {
            LeadDashboardInitial() => const Center(
              child: CircularProgressIndicator(),
            ),
            LeadDashboardLoading() => const Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  CircularProgressIndicator(),
                  SizedBox(height: 16),
                  Text('Loading lead summary...'),
                ],
              ),
            ),
            LeadDashboardEmpty() => _buildEmptyState(context, theme),
            LeadDashboardFailure(:final message) => _buildFailureState(
              context,
              theme,
              message,
            ),
            LeadDashboardLoaded(:final metrics) => _buildLoadedDashboard(
              context,
              theme,
              metrics,
            ),
          };
        },
      ),
    );
  }

  Widget _buildEmptyState(BuildContext context, ThemeData theme) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              Icons.inbox_outlined,
              size: 64,
              color: theme.colorScheme.onSurfaceVariant.withAlpha(120),
            ),
            const SizedBox(height: 16),
            Text(
              'No leads yet',
              style: theme.textTheme.headlineSmall?.copyWith(
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              'Add a lead manually or import leads from Excel/CSV.',
              style: theme.textTheme.bodyMedium?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 24),
            Wrap(
              spacing: 12,
              runSpacing: 12,
              alignment: WrapAlignment.center,
              children: [
                FilledButton.icon(
                  onPressed:
                      onAddLead ?? () => _showComingSoon(context, 'Add Lead'),
                  icon: const Icon(Icons.add),
                  label: const Text('Add Lead'),
                ),
                OutlinedButton.icon(
                  onPressed:
                      onImportLeads ?? () => _openImportWorkflow(context),
                  icon: const Icon(Icons.upload_file),
                  label: const Text('Import Leads'),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildFailureState(
    BuildContext context,
    ThemeData theme,
    String message,
  ) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.error_outline, size: 64, color: theme.colorScheme.error),
            const SizedBox(height: 16),
            Text(
              'Failed to load metrics',
              style: theme.textTheme.titleLarge?.copyWith(
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              message,
              style: theme.textTheme.bodyMedium?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 24),
            FilledButton.icon(
              onPressed: () {
                context.read<LeadDashboardCubit>().loadDashboard();
              },
              icon: const Icon(Icons.refresh),
              label: const Text('Retry'),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildLoadedDashboard(
    BuildContext context,
    ThemeData theme,
    LeadSummaryMetrics metrics,
  ) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final maxWidth = constraints.maxWidth - 32;
        final columns = maxWidth < 520
            ? 1
            : maxWidth < 860
                ? 2
                : maxWidth < 1180
                    ? 3
                    : 5;
        const spacing = 12.0;
        final tileWidth = (maxWidth - spacing * (columns - 1)) / columns;
        final importedCount = metrics.excelLeads + metrics.csvLeads;

        final l10n = CrmLocalizations.of(context);
        return SingleChildScrollView(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Header
              Text(
                l10n.overviewAndSummary,
                style: theme.textTheme.titleMedium?.copyWith(
                  fontWeight: FontWeight.bold,
                  color: theme.colorScheme.onSurface,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                'Real-time distribution of leads and intake channels',
                style: theme.textTheme.bodySmall?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
              const SizedBox(height: 16),

              // 5 Redesigned Lead Segment Buttons
              Wrap(
                spacing: spacing,
                runSpacing: spacing,
                children: [
                  SizedBox(
                    width: tileWidth,
                    child: _LeadSegmentButton(
                      key: const Key('dashboard_card_total_leads'),
                      title: l10n.totalLeads,
                      subtitle: 'All active records',
                      count: metrics.totalLeads,
                      icon: Icons.people_alt_outlined,
                      accentColor: theme.colorScheme.secondary,
                      onTap: () => _openLeadList(context, const LeadQuery()),
                    ),
                  ),
                  SizedBox(
                    width: tileWidth,
                    child: _LeadSegmentButton(
                      key: const Key('dashboard_card_assigned_leads'),
                      title: l10n.assignedLeads,
                      subtitle: 'Owned by team',
                      count: metrics.assignedLeads,
                      icon: Icons.assignment_ind_outlined,
                      accentColor: Colors.teal,
                      onTap: () => _openLeadList(
                        context,
                        const LeadQuery(isAssigned: true),
                      ),
                    ),
                  ),
                  SizedBox(
                    width: tileWidth,
                    child: _LeadSegmentButton(
                      key: const Key('dashboard_card_unassigned_leads'),
                      title: l10n.unassignedLeads,
                      subtitle: 'Awaiting owner',
                      count: metrics.unassignedLeads,
                      icon: Icons.person_add_disabled_outlined,
                      accentColor: Colors.deepOrange,
                      onTap: () => _openLeadList(
                        context,
                        const LeadQuery(isAssigned: false),
                      ),
                    ),
                  ),
                  SizedBox(
                    width: tileWidth,
                    child: _LeadSegmentButton(
                      key: const Key('dashboard_card_manual_leads'),
                      title: l10n.manualLeads,
                      subtitle: 'Created directly',
                      count: metrics.manualLeads,
                      icon: Icons.edit_note_outlined,
                      accentColor: Colors.purple,
                      onTap: () => _openLeadList(
                        context,
                        const LeadQuery(source: LeadSource.manual),
                      ),
                    ),
                  ),
                  SizedBox(
                    width: tileWidth,
                    child: _LeadSegmentButton(
                      key: const Key('dashboard_card_imported_leads'),
                      title: l10n.importedLeads,
                      subtitle: 'Excel & CSV uploads',
                      count: importedCount,
                      icon: Icons.upload_file_outlined,
                      accentColor: Colors.blue,
                      onTap: () => _openLeadList(
                        context,
                        const LeadQuery(
                          sources: {LeadSource.excel, LeadSource.csv},
                        ),
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 20),

              // Pipeline Assignment Coverage & Intake Breakdown
              if (metrics.totalLeads > 0) ...[
                _LeadCoverageCard(metrics: metrics),
                const SizedBox(height: 22),
              ],

              // Quick Actions
              Text(
                l10n.quickActions,
                style: theme.textTheme.titleMedium?.copyWith(
                  fontWeight: FontWeight.bold,
                  color: theme.colorScheme.onSurface,
                ),
              ),
              const SizedBox(height: 12),
              Builder(
                builder: (context) {
                  final actionColumns = maxWidth < 520
                      ? 1
                      : maxWidth < 960
                          ? 2
                          : 4;
                  final actionWidth =
                      (maxWidth - spacing * (actionColumns - 1)) /
                          actionColumns;
                  return Wrap(
                    spacing: spacing,
                    runSpacing: spacing,
                    children: [
                      SizedBox(
                        width: actionWidth,
                        child: LeadQuickAction(
                          key: const Key('quick_action_add_lead'),
                          label: l10n.addLead,
                          subtitle: 'Create a single entry',
                          icon: Icons.add_rounded,
                          isPrimary: true,
                          onPressed:
                              onAddLead ??
                              () => _showComingSoon(context, 'Add Lead'),
                        ),
                      ),
                      SizedBox(
                        width: actionWidth,
                        child: LeadQuickAction(
                          key: const Key('quick_action_import_leads'),
                          label: l10n.importLeads,
                          subtitle: 'Upload Excel or CSV',
                          icon: Icons.upload_file_outlined,
                          accentColor: Colors.blue,
                          onPressed:
                              onImportLeads ??
                              () => _openImportWorkflow(context),
                        ),
                      ),
                      SizedBox(
                        width: actionWidth,
                        child: LeadQuickAction(
                          key: const Key('quick_action_distribute_leads'),
                          label: l10n.distributeLeads,
                          subtitle: 'Assign to team members',
                          icon: Icons.alt_route_outlined,
                          accentColor: Colors.teal,
                          onPressed:
                              onDistributeLeads ??
                              () => _openDistributeLeads(context),
                        ),
                      ),
                      SizedBox(
                        width: actionWidth,
                        child: LeadQuickAction(
                          key: const Key('quick_action_export_leads'),
                          label: l10n.exportLeads,
                          subtitle: 'Download CSV / Excel / PDF',
                          icon: Icons.download_outlined,
                          accentColor: Colors.purple,
                          onPressed:
                              onExportLeads ??
                              () => _openExportDialog(context),
                        ),
                      ),
                    ],
                  );
                },
              ),
            ],
          ),
        );
      },
    );
  }
}

class _LeadCoverageCard extends StatelessWidget {
  final LeadSummaryMetrics metrics;

  const _LeadCoverageCard({required this.metrics});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final total = metrics.totalLeads;
    final assignedRatio =
        total == 0 ? 0.0 : (metrics.assignedLeads / total).clamp(0.0, 1.0);
    final assignedPct = (assignedRatio * 100).round();

    return Card(
      key: const Key('lead_dashboard_coverage_card'),
      elevation: 0,
      color: colorScheme.surfaceContainerLowest,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
        side: BorderSide(color: colorScheme.outlineVariant),
      ),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(
                  Icons.pie_chart_outline_rounded,
                  size: 18,
                  color: colorScheme.primary,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'Assignment Coverage',
                    style: theme.textTheme.titleSmall?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 3,
                  ),
                  decoration: BoxDecoration(
                    color: colorScheme.primaryContainer,
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Text(
                    '$assignedPct% Assigned',
                    style: theme.textTheme.labelSmall?.copyWith(
                      color: colorScheme.onPrimaryContainer,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            ClipRRect(
              borderRadius: BorderRadius.circular(6),
              child: LinearProgressIndicator(
                value: assignedRatio,
                minHeight: 8,
                backgroundColor:
                    Colors.deepOrange.withValues(alpha: 0.2),
                color: Colors.teal,
              ),
            ),
            const SizedBox(height: 10),
            Wrap(
              spacing: 16,
              runSpacing: 6,
              children: [
                Text(
                  '${metrics.assignedLeads} assigned',
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: Colors.teal,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                Text(
                  '${metrics.unassignedLeads} awaiting assignment',
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: Colors.deepOrange,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _LeadSegmentButton extends StatelessWidget {
  final String title;
  final String subtitle;
  final int count;
  final IconData icon;
  final Color accentColor;
  final VoidCallback onTap;

  const _LeadSegmentButton({
    super.key,
    required this.title,
    required this.subtitle,
    required this.count,
    required this.icon,
    required this.accentColor,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;

    return Material(
      color: colorScheme.surfaceContainerLow,
      borderRadius: BorderRadius.circular(14),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(14),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(14),
            border: Border.all(
              color: colorScheme.outlineVariant.withValues(alpha: 0.75),
            ),
          ),
          child: Row(
            children: [
              Container(
                width: 4,
                height: 44,
                decoration: BoxDecoration(
                  color: accentColor,
                  borderRadius: BorderRadius.circular(99),
                ),
              ),
              const SizedBox(width: 12),
              Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  color: accentColor.withValues(alpha: 0.14),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Icon(icon, size: 20, color: accentColor),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      '$count',
                      style: theme.textTheme.titleLarge?.copyWith(
                        fontWeight: FontWeight.w800,
                        height: 1.05,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      title,
                      style: theme.textTheme.bodyMedium?.copyWith(
                        fontWeight: FontWeight.w600,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    Text(
                      subtitle,
                      style: theme.textTheme.labelSmall?.copyWith(
                        color: colorScheme.onSurfaceVariant,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ],
                ),
              ),
              Icon(
                Icons.arrow_forward_ios_rounded,
                size: 14,
                color: colorScheme.onSurfaceVariant.withValues(alpha: 0.65),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
