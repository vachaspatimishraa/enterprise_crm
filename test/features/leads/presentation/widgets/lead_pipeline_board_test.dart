import 'package:enterprise_crm/features/leads/data/repositories/mock_lead_repository.dart';
import 'package:enterprise_crm/features/leads/domain/entities/lead.dart';
import 'package:enterprise_crm/features/leads/domain/entities/lead_source.dart';
import 'package:enterprise_crm/features/leads/domain/entities/lead_status.dart';
import 'package:enterprise_crm/features/leads/presentation/screens/lead_dashboard_screen.dart';
import 'package:enterprise_crm/features/leads/presentation/screens/lead_list_screen.dart';
import 'package:enterprise_crm/features/leads/presentation/widgets/lead_pipeline_board.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('LeadPipelineBoard & Lead Dashboard Coverage Tests', () {
    testWidgets('LeadPipelineBoard groups leads by status stage and triggers tap', (
      tester,
    ) async {
      Lead? tappedLead;
      final leads = [
        const Lead(
          id: 'l-1',
          name: 'Alice Corp',
          phone: '1112223334',
          status: LeadStatus('New'),
          source: LeadSource.manual,
        ),
        const Lead(
          id: 'l-2',
          name: 'Bob Traders',
          phone: '5556667778',
          status: LeadStatus('Qualified'),
          source: LeadSource.portal,
        ),
      ];

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: LeadPipelineBoard(
              leads: leads,
              onViewLead: (l) => tappedLead = l,
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.byKey(const Key('lead_pipeline_column_New')), findsOneWidget);
      expect(
        find.byKey(const Key('lead_pipeline_column_Qualified')),
        findsOneWidget,
      );
      expect(find.text('Alice Corp'), findsOneWidget);
      expect(find.text('Bob Traders'), findsOneWidget);

      await tester.tap(find.byKey(const Key('lead_pipeline_card_l-1')));
      expect(tappedLead?.id, 'l-1');
    });

    testWidgets('LeadListScreen toggles cleanly between Table and Pipeline views', (
      tester,
    ) async {
      final repo = MockLeadRepository();

      await tester.pumpWidget(
        MaterialApp(
          home: LeadListScreen(repository: repo),
        ),
      );
      await tester.pumpAndSettle();

      final toggle = find.byKey(const Key('lead_view_mode_toggle'));
      expect(toggle, findsOneWidget);
      expect(find.byType(LeadPipelineBoard), findsNothing);

      await tester.tap(toggle);
      await tester.pumpAndSettle();

      expect(find.byType(LeadPipelineBoard), findsOneWidget);

      await tester.tap(toggle);
      await tester.pumpAndSettle();

      expect(find.byType(LeadPipelineBoard), findsNothing);
    });

    testWidgets('LeadDashboardScreen renders Assignment Coverage card', (
      tester,
    ) async {
      final repo = MockLeadRepository();

      await tester.pumpWidget(
        MaterialApp(
          home: LeadDashboardScreen(repository: repo),
        ),
      );
      await tester.pumpAndSettle();

      expect(
        find.byKey(const Key('lead_dashboard_coverage_card')),
        findsOneWidget,
      );
      expect(find.text('Assignment Coverage'), findsOneWidget);
    });
  });
}
