// v21: real Firestore departments + rejected-worker re-apply.
import 'dart:async';
import 'dart:io';

import 'package:civic_pulse/models/city_stats.dart';
import 'package:civic_pulse/models/department.dart';
import 'package:civic_pulse/screens/admin/department_management_screen.dart';
import 'package:civic_pulse/screens/auth/worker_pending_approval_screen.dart';
import 'package:civic_pulse/services/worker_approval.dart';
import 'package:civic_pulse/theme/app_theme.dart';
import 'package:civic_pulse/widgets/department_dropdown.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'firebase_test_setup.dart';

void main() {
  setUpAll(initializeTestFirebase);

  group('canonical department ids / legacy aliases', () {
    test('old worker display names map to report department ids', () {
      expect(canonicalDepartmentId('Water'), 'water');
      expect(canonicalDepartmentId('Water Supply'), 'water');
      expect(canonicalDepartmentId('water'), 'water');
      expect(canonicalDepartmentId('Roads & Infrastructure'), 'roads');
      expect(canonicalDepartmentId('Roads'), 'roads');
      expect(canonicalDepartmentId('Road Maintenance'), 'roads');
      expect(canonicalDepartmentId('Public Safety'), 'public_safety');
      expect(canonicalDepartmentId('Parks & Gardens'), 'parks_and_gardens');
    });

    test('worker matching works across historical fields', () {
      expect(
        workerBelongsToDepartment({'department': 'Water'}, 'water'),
        isTrue,
      );
      expect(
        workerBelongsToDepartment({'departmentName': 'Water Supply'}, 'water'),
        isTrue,
      );
      expect(
        workerBelongsToDepartment({'departmentId': 'roads'}, 'roads'),
        isTrue,
      );
      expect(
        workerBelongsToDepartment({'department': 'Gas'}, 'water'),
        isFalse,
      );
    });

    test('renamed department still matches via alias catalog', () {
      const renamed = CivicDepartment(
        id: 'water',
        name: 'Water & Sewerage',
        aliases: ['Water'],
      );
      expect(
        workerBelongsToDepartment(
          {'department': 'Water'},
          'water',
          departments: [renamed],
        ),
        isTrue,
      );
      expect(
        canonicalDepartmentId('Water & Sewerage', departments: [renamed]),
        'water',
      );
    });
  });

  group('category routing', () {
    test('all nine citizen categories route to existing departments', () {
      final builtInIds = builtInDepartments.map((d) => d.id).toSet();
      for (final category in reportCategories) {
        expect(
          builtInIds.contains(departmentIdForCategory(category)),
          isTrue,
          reason: category,
        );
      }
      expect(departmentIdForCategory('Road Maintenance'), 'roads');
      expect(departmentIdForCategory('Street Lights'), 'electricity');
      expect(departmentIdForCategory('Public Property'), 'roads');
      expect(departmentIdForCategory('Drainage'), 'water');
    });
  });

  group('catalog resolution + seeding', () {
    test('empty collection falls back to six built-ins', () {
      final catalog = resolveDepartmentCatalog(const []);
      expect(catalog.departments.length, 6);
      expect(catalog.fromFirestore, isFalse);
    });

    test('partial old seed is completed with missing built-ins', () {
      final catalog = resolveDepartmentCatalog([
        (id: 'water', data: {'departmentId': 'water', 'name': 'Water Supply'}),
      ]);
      expect(catalog.departments.map((d) => d.id), contains('public_safety'));
      expect(catalog.departments.length, 6);
      // Live (renamed) name wins over the built-in name.
      expect(
        catalog.departments.firstWhere((d) => d.id == 'water').name,
        'Water Supply',
      );
    });

    test('after seeding, deletions stay deleted', () {
      final catalog = resolveDepartmentCatalog([
        (id: '_seed', data: {'type': 'seed', 'seededVersion': 1}),
        (id: 'water', data: {'departmentId': 'water', 'name': 'Water'}),
        (
          id: 'parks_and_gardens',
          data: {
            'departmentId': 'parks_and_gardens',
            'name': 'Parks & Gardens',
          },
        ),
      ]);
      expect(catalog.seeded, isTrue);
      expect(catalog.departments.map((d) => d.id), [
        'water',
        'parks_and_gardens',
      ]);
    });

    test('seed planning is idempotent', () {
      expect(
        departmentsToSeed(existingIds: const {}, seededVersion: 0).length,
        6,
      );
      expect(
        departmentsToSeed(
          existingIds: const {'water', 'gas'},
          seededVersion: 0,
        ).map((d) => d.id),
        isNot(contains('water')),
      );
      expect(
        departmentsToSeed(existingIds: const {}, seededVersion: 1),
        isEmpty,
      );
    });
  });

  group('delete guard', () {
    const parks = CivicDepartment(id: 'parks_and_gardens', name: 'Parks');
    test('unused custom department can be deleted', () {
      expect(
        departmentDeleteBlockReason(
          parks,
          workers: const [],
          reports: const [],
        ),
        isNull,
      );
    });
    test('worker in department blocks deletion', () {
      final reason = departmentDeleteBlockReason(
        parks,
        workers: [
          {'department': 'Parks'},
        ],
        reports: const [],
        departments: const [parks],
      );
      expect(reason, contains('1 worker'));
    });
    test('open report blocks, resolved history does not', () {
      expect(
        departmentDeleteBlockReason(
          parks,
          workers: const [],
          reports: [
            {'departmentId': 'parks_and_gardens', 'status': 'Verified'},
          ],
        ),
        contains('1 open report'),
      );
      expect(
        departmentDeleteBlockReason(
          parks,
          workers: const [],
          reports: [
            {'departmentId': 'parks_and_gardens', 'status': 'Resolved'},
          ],
        ),
        isNull,
      );
    });
    test('category routing target cannot be deleted', () {
      final reason = departmentDeleteBlockReason(
        builtInDepartmentById('water')!,
        workers: const [],
        reports: const [],
      );
      expect(reason, contains('routed to it'));
    });
  });

  group('statistics department keys', () {
    test('legacy names collapse into canonical keys', () {
      final stats = CityStats.fromReportMaps([
        {
          'status': 'Resolved',
          'category': 'Water Supply',
          'department': 'Water Supply',
        },
        {
          'status': 'In progress',
          'category': 'Drainage',
          'departmentId': 'water',
        },
        {'status': 'Reported', 'category': 'Road Maintenance'},
      ]);
      expect(stats.departmentCounts['water']!.total, 2);
      expect(stats.departmentCounts['roads']!.total, 1);
      expect(stats.statsForDepartment('Water').total, 2);
      expect(stats.statsForDepartment('Roads & Infrastructure').total, 1);
    });
  });

  group('rejected worker re-apply update', () {
    final rejected = <String, dynamic>{
      'role': 'Worker',
      'email': 'worker@example.com',
      'status': 'Rejected',
      'workerApproved': false,
      'isActive': false,
      'registrationAdminNotified': true,
    };

    test('moves Rejected to Pending and resets admin notification', () {
      final update = buildWorkerReapplyUpdate(
        profile: rejected,
        name: ' Ali ',
        phone: '03001234567',
        departmentId: 'gas',
        departmentName: 'Gas',
      );
      expect(update['status'], 'Pending');
      expect(update['workerApproved'], isFalse);
      expect(update['isActive'], isFalse);
      expect(update['registrationAdminNotified'], isFalse);
      expect(update['departmentId'], 'gas');
      expect(update['department'], 'Gas');
      expect(update.containsKey('role'), isFalse);
      expect(update.containsKey('email'), isFalse);
    });

    test('pending/approved/citizen cannot use re-apply', () {
      for (final profile in [
        {'role': 'Worker', 'status': 'Pending', 'workerApproved': false},
        {'role': 'Worker', 'status': 'Active', 'workerApproved': true},
        {'role': 'Citizen', 'status': 'Rejected'},
      ]) {
        expect(
          () => buildWorkerReapplyUpdate(
            profile: profile,
            name: 'Ali',
            phone: '03001234567',
            departmentId: 'gas',
            departmentName: 'Gas',
          ),
          throwsArgumentError,
        );
      }
    });
  });

  group('rules + wiring pins', () {
    String read(String path) => File(path).readAsStringSync();

    test('rules allow only Rejected to Pending self re-apply', () {
      final rules = read('firestore.rules');
      expect(rules.contains('function isWorkerReapply()'), isTrue);
      expect(
        rules.contains("request.resource.data.status == 'Pending'"),
        isTrue,
      );
      expect(
        rules.contains('request.resource.data.workerApproved == false'),
        isTrue,
      );
      expect(
        rules.contains('request.resource.data.email == resource.data.email'),
        isTrue,
      );
      expect(rules.contains("'registrationAdminNotified'"), isTrue);
    });

    test('departments are public-read, admin-write', () {
      final rules = read('firestore.rules');
      expect(rules.contains('match /departments/{departmentId}'), isTrue);
      expect(rules.contains('allow read: if true;'), isTrue);
      expect(rules.contains('allow delete: if isAdmin()'), isTrue);
    });

    test('signup screens use the live department dropdown', () {
      for (final path in [
        'lib/screens/auth/signup_screen.dart',
        'lib/screens/auth/complete_social_profile_screen.dart',
      ]) {
        final source = read(path);
        expect(source.contains('DepartmentDropdown('), isTrue, reason: path);
        expect(source.contains('selectedDepartment?.id'), isTrue, reason: path);
      }
    });

    test('re-apply announces registration to admins again', () {
      final source = read('lib/services/firestore_service.dart');
      expect(source.contains('Future<void> reapplyAsWorker'), isTrue);
      expect(source.contains("event: 'worker_registered'"), isTrue);
    });
  });

  testWidgets('department dropdown shows live custom department', (
    tester,
  ) async {
    CivicDepartment? chosen;
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        home: Scaffold(
          body: DepartmentDropdown(
            selectedDepartmentId: null,
            onChanged: (d) => chosen = d,
            departmentsStream: Stream.value(
              const DepartmentCatalog(
                departments: [
                  ...builtInDepartments,
                  CivicDepartment(
                    id: 'parks_and_gardens',
                    name: 'Parks & Gardens',
                    sortOrder: 70,
                  ),
                ],
                seeded: true,
                fromFirestore: true,
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pump();
    await tester.tap(find.byType(DropdownButtonFormField<String>));
    await tester.pumpAndSettle();
    expect(find.text('Parks & Gardens'), findsWidgets);
    await tester.tap(find.text('Parks & Gardens').last);
    await tester.pumpAndSettle();
    expect(chosen?.id, 'parks_and_gardens');
  });

  testWidgets('admin departments screen lists live departments', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        home: DepartmentManagementScreen(
          departmentsStream: Stream.value(
            const DepartmentCatalog(
              departments: [
                ...builtInDepartments,
                CivicDepartment(
                  id: 'parks_and_gardens',
                  name: 'Parks & Gardens',
                  sortOrder: 70,
                ),
              ],
              seeded: true,
              fromFirestore: true,
            ),
          ),
        ),
      ),
    );
    await tester.pump();
    expect(find.text('Departments'), findsOneWidget);
    expect(find.text('Water'), findsOneWidget);
    expect(find.text('Add'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('rejected worker can apply again from holding screen', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(360, 800);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    final controller = StreamController<Map<String, dynamic>?>();
    addTearDown(controller.close);
    Map<String, dynamic>? submitted;
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        home: WorkerPendingApprovalScreen(
          name: 'Test Worker',
          department: 'Water',
          profileStream: controller.stream,
          onReapply:
              ({
                required String name,
                required String phone,
                required CivicDepartment department,
              }) async {
                submitted = {
                  'name': name,
                  'phone': phone,
                  'departmentId': department.id,
                };
              },
        ),
      ),
    );
    controller.add({
      'role': 'Worker',
      'name': 'Test Worker',
      'phone': '03001234567',
      'department': 'Water',
      'departmentId': 'water',
      'departmentName': 'Water',
      'workerApproved': false,
      'status': 'Rejected',
    });
    await tester.pump();
    expect(find.text('Registration Not Approved'), findsOneWidget);
    expect(find.text('Apply Again'), findsOneWidget);
    await tester.ensureVisible(find.text('Apply Again'));
    await tester.tap(find.text('Apply Again'));
    await tester.pump();
    expect(submitted?['departmentId'], 'water');
    expect(find.text('Approval Pending'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
