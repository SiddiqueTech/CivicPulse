import 'package:civic_pulse/models/critical_alert.dart';
import 'package:civic_pulse/screens/admin/critical_alerts_screen.dart';
import 'package:civic_pulse/services/critical_detection.dart';
import 'package:civic_pulse/theme/app_theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'firebase_test_setup.dart';

void main() {
  setUpAll(initializeTestFirebase);
  final now = DateTime(2026, 12, 26, 14, 0);
  // Sahiwal-ish base point; 0.001° lat ≈ 111 m.
  CriticalReportInput report(
    String id, {
    String category = 'Water Supply',
    double latOffset = 0,
    double lngOffset = 0,
    int minutesAgo = 10,
    String reporter = 'citizen1',
    String status = 'Reported',
    bool noCoords = false,
  }) {
    return CriticalReportInput(
      id: id,
      category: category,
      createdAt: now.subtract(Duration(minutes: minutesAgo)),
      latitude: noCoords ? null : 30.6700 + latOffset,
      longitude: noCoords ? null : 73.1000 + lngOffset,
      reporterId: reporter,
      status: status,
    );
  }

  group('CriticalDetectionEngine', () {
    test('haversine: 0.001 degree latitude is about 111 m', () {
      final d = CriticalDetectionEngine.haversineMeters(
        30.67,
        73.10,
        30.671,
        73.10,
      );
      expect(d, closeTo(111, 2));
    });

    test('4 water reports same area, 4 citizens => Critical', () {
      final reports = [
        report('r1', reporter: 'a', minutesAgo: 50),
        report('r2', reporter: 'b', minutesAgo: 35, latOffset: 0.001),
        report('r3', reporter: 'c', minutesAgo: 20, latOffset: 0.002),
        report('r4', reporter: 'd', minutesAgo: 5, latOffset: 0.0015),
      ];
      final result = CriticalDetectionEngine.evaluateAround(
        reports.last,
        reports,
        now: now,
      )!;
      expect(result.level, CriticalLevel.critical);
      expect(result.reportCount, 4);
      expect(result.distinctReporters, 4);
      expect(result.riskScore, greaterThanOrEqualTo(55));
      expect(result.explanation, contains('4 Water Supply reports'));
      expect(result.explanation, contains('4 citizens'));
    });

    test('reports beyond 500 m do not cluster', () {
      final reports = [
        report('r1', reporter: 'a'),
        report('r2', reporter: 'b', latOffset: 0.01), // ~1.1 km away
        report('r3', reporter: 'c', latOffset: 0.02),
        report('r4', reporter: 'd', latOffset: 0.03),
      ];
      final result = CriticalDetectionEngine.evaluateAround(
        reports.first,
        reports,
        now: now,
      )!;
      expect(result.reportCount, 1);
      expect(result.level, CriticalLevel.normal);
    });

    test('reports older than 2 hours are ignored', () {
      final reports = [
        report('r1', reporter: 'a', minutesAgo: 200),
        report('r2', reporter: 'b', minutesAgo: 180),
        report('r3', reporter: 'c', minutesAgo: 150),
        report('r4', reporter: 'd', minutesAgo: 5),
      ];
      final result = CriticalDetectionEngine.evaluateAround(
        reports.last,
        reports,
        now: now,
      )!;
      expect(result.reportCount, 1);
      expect(result.level, CriticalLevel.normal);
    });

    test('3 electricity reports are Critical (severe category)', () {
      final reports = [
        report('r1', category: 'Electricity', reporter: 'a', minutesAgo: 40),
        report(
          'r2',
          category: 'Electricity',
          reporter: 'b',
          minutesAgo: 25,
          latOffset: 0.001,
        ),
        report(
          'r3',
          category: 'Electricity',
          reporter: 'c',
          minutesAgo: 10,
          latOffset: 0.002,
        ),
      ];
      final result = CriticalDetectionEngine.evaluateAround(
        reports.last,
        reports,
        now: now,
      )!;
      expect(result.level, CriticalLevel.critical);
    });

    test('one citizen spamming garbage is not Critical', () {
      final reports = [
        for (var i = 0; i < 4; i++)
          report(
            'r$i',
            category: 'Sanitation',
            reporter: 'same-person',
            minutesAgo: 40 - i * 10,
            latOffset: i * 0.001,
          ),
      ];
      final result = CriticalDetectionEngine.evaluateAround(
        reports.last,
        reports,
        now: now,
      )!;
      expect(result.level, isNot(CriticalLevel.critical));
      expect(result.distinctReporters, 1);
    });

    test('resolved and rejected reports are ignored', () {
      final reports = [
        report('r1', reporter: 'a', status: 'Resolved'),
        report('r2', reporter: 'b', status: 'Rejected', latOffset: 0.001),
        report('r3', reporter: 'c', latOffset: 0.002),
        report('r4', reporter: 'd', latOffset: 0.001),
      ];
      final result = CriticalDetectionEngine.evaluateAround(
        reports.last,
        reports,
        now: now,
      )!;
      expect(result.reportCount, 2);
      expect(result.level, isNot(CriticalLevel.critical));
    });

    test('missing coordinates are handled gracefully', () {
      expect(
        CriticalDetectionEngine.evaluateAround(report('r1', noCoords: true), [
          report('r2'),
        ], now: now),
        isNull,
      );
      final result = CriticalDetectionEngine.evaluateAround(report('r1'), [
        report('r2', noCoords: true),
        report('r3', latOffset: 0.001),
      ], now: now)!;
      expect(result.reportCount, 2);
    });

    test('dedupe key stable in same bucket, changes next bucket', () {
      final a = CriticalDetectionEngine.dedupeKey(
        latitude: 30.6701,
        longitude: 73.1001,
        category: 'Water Supply',
        at: now,
      );
      final b = CriticalDetectionEngine.dedupeKey(
        latitude: 30.6704,
        longitude: 73.1003,
        category: 'Water Supply',
        at: now.add(const Duration(minutes: 20)),
      );
      final c = CriticalDetectionEngine.dedupeKey(
        latitude: 30.6701,
        longitude: 73.1001,
        category: 'Water Supply',
        at: now.add(const Duration(hours: 3)),
      );
      expect(a, b);
      expect(a, isNot(c));
    });

    test('severity weights: electricity > water > garbage', () {
      expect(
        CriticalDetectionConfig.severityFor('Electricity'),
        greaterThan(CriticalDetectionConfig.severityFor('Water Supply')),
      );
      expect(
        CriticalDetectionConfig.severityFor('Water Supply'),
        greaterThan(CriticalDetectionConfig.severityFor('Sanitation')),
      );
    });

    test('detectClusters finds the critical zone once', () {
      final reports = [
        report('r1', reporter: 'a', minutesAgo: 50),
        report('r2', reporter: 'b', minutesAgo: 35, latOffset: 0.001),
        report('r3', reporter: 'c', minutesAgo: 20, latOffset: 0.002),
        report('r4', reporter: 'd', minutesAgo: 5, latOffset: 0.0015),
        report('far', reporter: 'e', latOffset: 0.05),
      ];
      final clusters = CriticalDetectionEngine.detectClusters(
        reports,
        now: now,
      );
      expect(clusters.length, 1);
      expect(clusters.first.isCritical, isTrue);
    });
  });

  group('CriticalAlert model', () {
    test('parses worker-written alert map safely', () {
      final alert = CriticalAlert.fromMap('crit_1', {
        'status': 'active',
        'level': 'critical',
        'riskScore': 71.5,
        'reportCount': 5,
        'distinctReporters': 4,
        'dominantCategory': 'Water Supply',
        'centerLatitude': 30.67,
        'centerLongitude': 73.10,
        'radiusMeters': 400,
        'reportIds': ['a', 'b'],
        'explanation': '5 Water Supply reports within 400 m in 90 min',
      });
      expect(alert.isCritical, isTrue);
      expect(alert.isActive, isTrue);
      expect(alert.reportIds, ['a', 'b']);
      expect(alert.riskScore, 71.5);
    });
  });

  testWidgets('critical alerts screen renders at 320dp / 1.3x text', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(320, 640);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        home: MediaQuery(
          data: const MediaQueryData(
            size: Size(320, 640),
            textScaler: TextScaler.linear(1.3),
          ),
          child: const CriticalAlertsScreen(),
        ),
      ),
    );
    await tester.pump();
    expect(find.text('Critical Alerts'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
