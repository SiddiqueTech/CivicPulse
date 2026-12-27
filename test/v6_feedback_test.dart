import 'package:civic_pulse/models/city_stats.dart';
import 'package:civic_pulse/models/local_issue_report.dart';
import 'package:civic_pulse/theme/app_palette.dart';
import 'package:civic_pulse/theme/app_theme.dart';
import 'package:civic_pulse/widgets/stat_card.dart';
import 'package:civic_pulse/widgets/status_filter_chips.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('rejected counter math', () {
    test('deleted rejected reports still count in totals', () {
      final stats = CityStats.fromReportMaps([
        {'status': 'Resolved', 'category': 'Roads'},
        {'status': 'Reported', 'category': 'Roads'},
        {'status': 'Rejected', 'category': 'Roads'},
      ], rejectedDeletedCount: 4);
      // 1 rejected document still present + 4 already deleted.
      expect(stats.rejectedCount, 5);
      expect(stats.rejectedDeletedCount, 4);
      expect(stats.totalReports, 7);
      expect(stats.hasValidOverviewTotal, isTrue);
    });

    test('fromMap keeps total when only the deleted counter exists', () {
      final stats = CityStats.fromMap({
        'resolvedCount': 2,
        'rejectedDeletedCount': 3,
      });
      expect(stats.rejectedCount, 3);
      expect(stats.totalReports, 5);
    });

    test('fromMap does not double count stored total + counter', () {
      final stats = CityStats.fromMap({
        'resolvedCount': 2,
        'rejectedCount': 5,
        'rejectedDeletedCount': 3,
      });
      expect(stats.rejectedCount, 5);
      expect(stats.totalReports, 7);
      expect(stats.toMap()['rejectedDeletedCount'], 3);
    });
  });

  group('safe report parsing', () {
    test('missing priority does not throw', () {
      final report = LocalIssueReport.fromMap('r1', {
        'category': 'Roads',
        'description': 'Pothole',
        'status': 'Submitted for verification',
      });
      expect(report.priority, isNull);
      expect(report.status, 'Submitted for verification');
      expect(report.address, '');
    });

    test('empty map yields defaults', () {
      final report = LocalIssueReport.fromMap('r2', const {});
      expect(report.id, 'r2');
      expect(report.status, 'Reported');
      expect(report.priority, isNull);
    });
  });

  group('shared theme widgets', () {
    testWidgets('stat card uses theme primary, not multicolour', (
      tester,
    ) async {
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light,
          home: const Scaffold(
            body: CivicStatCard(
              value: '12',
              label: 'Pending Verification',
              icon: Icons.pending_outlined,
            ),
          ),
        ),
      );
      final icon = tester.widget<Icon>(find.byIcon(Icons.pending_outlined));
      expect(icon.color, AppPalette.light.primary);
      expect(find.text('12'), findsOneWidget);
      expect(find.text('Pending Verification'), findsOneWidget);
    });

    testWidgets('status filter chips render horizontally and select', (
      tester,
    ) async {
      var selected = 'All';
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light,
          home: Scaffold(
            body: StatefulBuilder(
              builder: (context, setState) => StatusFilterChips(
                options: StatusFilterChips.reportStatuses,
                selected: selected,
                onSelected: (v) => setState(() => selected = v),
              ),
            ),
          ),
        ),
      );
      expect(find.byType(ChoiceChip), findsWidgets);
      await tester.tap(find.text('Verified'));
      await tester.pump();
      expect(selected, 'Verified');
    });
  });
}
