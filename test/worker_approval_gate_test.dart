// Worker admin-approval gate: a Worker is held until Admin approves.
import 'dart:async';

import 'package:civic_pulse/screens/auth/worker_pending_approval_screen.dart';
import 'package:civic_pulse/services/worker_approval.dart';
import 'package:civic_pulse/theme/app_theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'firebase_test_setup.dart';

void main() {
  setUpAll(initializeTestFirebase);

  group('resolveWorkerApproval', () {
    test('pending worker (false + Pending) is gated', () {
      expect(
        resolveWorkerApproval(
          role: 'Worker',
          workerApproved: false,
          status: 'Pending',
        ),
        WorkerApprovalState.pending,
      );
    });

    test('explicit false alone is gated', () {
      expect(
        resolveWorkerApproval(
          role: 'Worker',
          workerApproved: false,
          status: null,
        ),
        WorkerApprovalState.pending,
      );
    });

    test('approved worker (true + Active) may enter', () {
      expect(
        resolveWorkerApproval(
          role: 'Worker',
          workerApproved: true,
          status: 'Active',
        ),
        WorkerApprovalState.approved,
      );
    });

    test('status Approved/Active counts as approved', () {
      expect(
        resolveWorkerApproval(
          role: 'Worker',
          workerApproved: null,
          status: 'Approved',
        ),
        WorkerApprovalState.approved,
      );
      expect(
        resolveWorkerApproval(
          role: 'Worker',
          workerApproved: false,
          status: 'Active',
        ),
        WorkerApprovalState.approved,
      );
    });

    test('rejected worker is held as rejected', () {
      expect(
        resolveWorkerApproval(
          role: 'Worker',
          workerApproved: false,
          status: 'Rejected',
        ),
        WorkerApprovalState.rejected,
      );
    });

    test('citizen and admin are not gated', () {
      expect(
        resolveWorkerApproval(
          role: 'Citizen',
          workerApproved: null,
          status: 'Active',
        ),
        WorkerApprovalState.notWorker,
      );
      expect(
        resolveWorkerApproval(
          role: 'Admin',
          workerApproved: null,
          status: 'Active',
        ),
        WorkerApprovalState.notWorker,
      );
    });

    test('legacy worker with neither field is not trapped', () {
      expect(
        resolveWorkerApproval(
          role: 'Worker',
          workerApproved: null,
          status: null,
        ),
        WorkerApprovalState.approved,
      );
      expect(
        workerApprovalFromProfile({'role': 'Worker', 'name': 'Old Worker'}),
        WorkerApprovalState.approved,
      );
    });

    test('profile map from social worker signup is pending', () {
      expect(
        workerApprovalFromProfile({
          'role': 'Worker',
          'workerApproved': false,
          'status': 'Pending',
        }),
        WorkerApprovalState.pending,
      );
    });
  });

  testWidgets('approval pending screen fits 320dp at 1.3x text', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(320, 640);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    final controller = StreamController<Map<String, dynamic>?>();
    addTearDown(controller.close);

    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        home: MediaQuery(
          data: const MediaQueryData(
            size: Size(320, 640),
            textScaler: TextScaler.linear(1.3),
          ),
          child: WorkerPendingApprovalScreen(
            name: 'Muhammad Siddique',
            department: 'Water Supply',
            profileStream: controller.stream,
          ),
        ),
      ),
    );
    controller.add({
      'role': 'Worker',
      'workerApproved': false,
      'status': 'Pending',
    });
    await tester.pump();

    expect(find.text('Approval Pending'), findsOneWidget);
    expect(find.text('Check Again'), findsOneWidget);
    expect(find.text('Logout'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('rejected state shows rejected message', (tester) async {
    final controller = StreamController<Map<String, dynamic>?>();
    addTearDown(controller.close);

    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        home: WorkerPendingApprovalScreen(
          name: 'Test Worker',
          department: 'Roads',
          profileStream: controller.stream,
        ),
      ),
    );
    controller.add({
      'role': 'Worker',
      'workerApproved': false,
      'status': 'Rejected',
    });
    await tester.pump();

    expect(find.text('Registration Not Approved'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
