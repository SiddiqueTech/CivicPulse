import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// v20: every missing notification scenario is wired in the app.
/// Server-side recipient derivation is covered by the notifications
/// Worker tests (notifications-worker/test/helpers.test.mjs); these
/// checks pin the app call sites so a scenario cannot silently drop.
void main() {
  String read(String path) => File(path).readAsStringSync();

  test('pending worker signup announces registration to admins', () {
    final source = read('lib/services/firestore_service.dart');
    // createUserProfile is the single path for email + Google/Facebook
    // worker signup, so the announce lives there exactly once.
    expect(source.contains("event: 'worker_registered'"), isTrue);
    expect(source.contains('_auth.currentUser?.uid == uid'), isTrue);
  });

  test('admin send-back notifies the assigned worker', () {
    final source = read('lib/services/firestore_service.dart');
    expect(source.contains("event: 'work_sent_back'"), isTrue);
    // Only Submitted -> In progress (send back), not worker Start.
    expect(
      source.contains("previousStatus == 'Submitted for verification'"),
      isTrue,
    );
  });

  test('worker approve/reject sends push via server event', () {
    final source = read('lib/screens/admin/worker_management_screen.dart');
    expect(
      source.contains(
        "event: approve ? 'worker_approved' : 'worker_rejected'",
      ),
      isTrue,
    );
    expect(source.contains('workerUid: worker.id'), isTrue);
    // In-app record is created server-side now; no duplicate app write.
    expect(source.contains('createNotification('), isFalse);
  });

  test('notifyEvent supports account events without a report', () {
    final source = read('lib/services/push_notification_service.dart');
    expect(source.contains('String? reportId'), isTrue);
    expect(source.contains('String? workerUid'), isTrue);
    expect(source.contains("'workerUid': workerUid"), isTrue);
  });

  test('new notification types have bell icons', () {
    final source = read('lib/screens/shared/app_screens.dart');
    expect(source.contains("case 'worker_registered':"), isTrue);
    expect(source.contains("case 'work_sent_back':"), isTrue);
    expect(source.contains("case 'report_submitted':"), isTrue);
  });
}
