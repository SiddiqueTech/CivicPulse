import 'dart:io';

import 'package:civic_pulse/models/city_stats.dart';
import 'package:civic_pulse/screens/auth/signup_screen.dart';
import 'package:civic_pulse/theme/app_theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

/// v19: Citizen header is the gradient card, the "Report an Issue"
/// banner is gone (FAB + drawer remain), "(optional)" wording removed,
/// and In Progress counts ONLY status 'In progress' (worker tapped
/// Start) — Assigned/Accepted stay pending.
void main() {
  test('City Overview In Progress is Start-only', () {
    final stats = CityStats.fromReportMaps([
      {'status': 'Reported'},
      {'status': 'Verified'},
      {'status': 'Assigned'},
      {'status': 'Accepted'},
      {'status': 'In progress'},
      {'status': 'in_progress'},
      {'status': 'Submitted for verification'},
      {'status': 'Resolved'},
    ]);

    expect(stats.inProgressCount, 2);
    expect(stats.activeInProgressCount, 2);
    // Not-started reports stay in Submitted / Pending.
    expect(stats.submittedOrPendingCount, 5);
    expect(
      stats.submittedOrPendingCount +
          stats.activeInProgressCount +
          stats.resolvedCount +
          stats.rejectedCount,
      stats.totalReports,
    );
    expect(stats.hasValidOverviewTotal, isTrue);
  });

  testWidgets('signup photo text has no "(optional)"', (tester) async {
    await tester.pumpWidget(
      MaterialApp(theme: AppTheme.light, home: const SignupScreen()),
    );
    await tester.pump();
    expect(find.text('Add profile photo'), findsOneWidget);
    expect(find.textContaining('(optional)'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  test('citizen dashboard: gradient header, no banner, FAB + drawer stay', () {
    final source = File(
      'lib/screens/citizen/citizen_dashboard_screen.dart',
    ).readAsStringSync();

    // Banner card removed; drawer tile and FAB remain.
    expect(source.contains('Prominent Report an Issue Banner'), isFalse);
    expect(source.contains("label: 'Report an Issue'"), isTrue);
    expect(source.contains('FloatingActionButton.extended'), isTrue);
    expect(source.contains("'Report Issue'"), isTrue);

    // Header uses the gradient card style.
    final welcome = source.substring(source.indexOf('class _WelcomeSection'));
    expect(welcome.contains('LinearGradient'), isTrue);
    expect(welcome.contains('BorderRadius.circular(22)'), isTrue);
    expect(welcome.contains('Good day,'), isTrue);

    // Citizen My Reports has an In Progress card (Start-only count).
    expect(source.contains("label: 'In Progress'"), isTrue);
    expect(source.contains("_countByStatus(const ['In progress'])"), isTrue);
  });

  test('complete social profile text has no "(optional)"', () {
    final source = File(
      'lib/screens/auth/complete_social_profile_screen.dart',
    ).readAsStringSync();
    expect(source.contains("'Add your own photo'"), isTrue);
    expect(source.contains('(optional)'), isFalse);
  });
}
