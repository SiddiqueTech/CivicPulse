import 'package:civic_pulse/config/notification_config.dart';
import 'package:civic_pulse/models/city_stats.dart';
import 'package:civic_pulse/screens/admin/analytics_screen.dart';
import 'package:civic_pulse/services/firestore_service.dart';
import 'package:civic_pulse/services/push_notification_service.dart';
import 'package:civic_pulse/theme/app_theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('worker task transitions', () {
    test('submit is allowed from Accepted and In progress', () {
      expect(FirestoreService.canSubmitForVerification('Accepted'), isTrue);
      expect(FirestoreService.canSubmitForVerification('In progress'), isTrue);
      expect(
        FirestoreService.canTransition(
          'Accepted',
          'Submitted for verification',
        ),
        isTrue,
      );
      expect(
        FirestoreService.canTransition(
          'In progress',
          'Submitted for verification',
        ),
        isTrue,
      );
    });

    test('submit is not allowed before acceptance or after submission', () {
      expect(FirestoreService.canSubmitForVerification('Assigned'), isFalse);
      expect(FirestoreService.canSubmitForVerification('Reported'), isFalse);
      expect(
        FirestoreService.canSubmitForVerification('Submitted for verification'),
        isFalse,
      );
      expect(FirestoreService.canSubmitForVerification('Resolved'), isFalse);
    });

    test('decline path is separate from terminal rejection', () {
      // Declining uses declineAssignedTask (Assigned -> Verified with the
      // assignment cleared), not the generic status updater.
      expect(FirestoreService.canTransition('Assigned', 'Verified'), isFalse);
      expect(FirestoreService.canTransition('Assigned', 'Accepted'), isTrue);
      // Admin can still send submitted work back to the worker.
      expect(
        FirestoreService.canTransition(
          'Submitted for verification',
          'In progress',
        ),
        isTrue,
      );
      expect(
        FirestoreService.canTransition(
          'Submitted for verification',
          'Resolved',
        ),
        isTrue,
      );
    });
  });

  group('push notification config', () {
    test('push sending is enabled with the deployed worker URL', () {
      expect(notificationWorkerUrl, startsWith('https://'));
      expect(isPushSendingEnabled, isTrue);
      expect(notificationWorkerNotifyUri.toString(),
          '$notificationWorkerUrl/notify');
    });

    test('status changes map to the right push events', () {
      expect(
        PushNotificationService.eventForStatus('Submitted for verification'),
        'work_submitted',
      );
      expect(
        PushNotificationService.eventForStatus('Resolved'),
        'report_resolved',
      );
      expect(
        PushNotificationService.eventForStatus('Rejected'),
        'report_rejected',
      );
      expect(
        PushNotificationService.eventForStatus('In progress'),
        'status_changed',
      );
    });
  });

  testWidgets('statistics view fits 320dp at 1.3x text', (tester) async {
    tester.view.physicalSize = const Size(320, 640);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    const stats = CityStats(
      totalReports: 42,
      reportedCount: 5,
      verifiedCount: 6,
      assignedCount: 4,
      acceptedCount: 3,
      inProgressCount: 7,
      submittedForVerificationCount: 2,
      resolvedCount: 12,
      rejectedCount: 3,
      categoryCounts: {'Road Damage': 15, 'Garbage': 12, 'Water Leakage': 15},
      departmentCounts: {
        'Roads Department': DepartmentStats(
          total: 15,
          assigned: 2,
          inProgress: 4,
          resolved: 7,
        ),
        'Sanitation': DepartmentStats(total: 12, inProgress: 2, resolved: 5),
      },
    );

    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        darkTheme: AppTheme.dark,
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(
            context,
          ).copyWith(textScaler: const TextScaler.linear(1.3)),
          child: child!,
        ),
        home: const Scaffold(
          body: StatisticsView(
            stats: stats,
            reportsLast7Days: 9,
            reportsLast30Days: 25,
          ),
        ),
      ),
    );
    await tester.pump();

    expect(find.text('Total Reports'), findsOneWidget);
    expect(find.text('42'), findsOneWidget);
    expect(tester.takeException(), isNull);

    await tester.scrollUntilVisible(
      find.text('Reports by Status'),
      300,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.text('Reports by Status'), findsOneWidget);
    expect(tester.takeException(), isNull);

    await tester.scrollUntilVisible(
      find.text('Reports by Department'),
      300,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.text('Reports by Department'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
