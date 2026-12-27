import 'package:civic_pulse/models/city_stats.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('CityStats aggregation', () {
    test('empty stats default safely to zeroes', () {
      final stats = CityStats.empty();

      expect(stats.totalReports, 0);
      expect(stats.statusSum, 0);
      expect(stats.resolvedCount, 0);
      expect(stats.rejectedCount, 0);
      expect(stats.submittedForVerificationCount, 0);
      expect(stats.resolutionRate, 0.0);
      expect(stats.formattedResolutionRate, '0%');
    });

    test(
      'aggregates Citizen A (3) + Citizen B (5) into city-wide 8 reports',
      () {
        final allReports = <Map<String, dynamic>>[
          // Citizen A (3 reports)
          {
            'citizenId': 'citizenA',
            'status': 'Reported',
            'category': 'Water Supply',
            'departmentId': 'water',
          },
          {
            'citizenId': 'citizenA',
            'status': 'In progress',
            'category': 'Roads',
            'departmentId': 'roads',
          },
          {
            'citizenId': 'citizenA',
            'status': 'Resolved',
            'category': 'Water Supply',
            'departmentId': 'water',
          },
          // Citizen B (5 reports)
          {
            'citizenId': 'citizenB',
            'status': 'Verified',
            'category': 'Electricity',
            'departmentId': 'electricity',
          },
          {
            'citizenId': 'citizenB',
            'status': 'Assigned',
            'category': 'Roads',
            'departmentId': 'roads',
          },
          {
            'citizenId': 'citizenB',
            'status': 'Accepted',
            'category': 'Sanitation',
            'departmentId': 'sanitation',
          },
          {
            'citizenId': 'citizenB',
            'status': 'Submitted for verification',
            'category': 'Water Supply',
            'departmentId': 'water',
          },
          {
            'citizenId': 'citizenB',
            'status': 'Rejected',
            'category': 'Gas',
            'departmentId': 'gas',
          },
        ];

        final stats = CityStats.fromReportMaps(allReports);

        expect(stats.totalReports, 8);
        expect(stats.reportedCount, 1);
        expect(stats.verifiedCount, 1);
        expect(stats.assignedCount, 1);
        expect(stats.acceptedCount, 1);
        expect(stats.inProgressCount, 1);
        expect(stats.submittedForVerificationCount, 1);
        expect(stats.resolvedCount, 1);
        expect(stats.rejectedCount, 1);
        expect(stats.otherStatusCount, 0);
        expect(stats.statusSum, stats.totalReports);
        expect(stats.pendingCount, 2);

        // Category counts
        expect(stats.categoryCounts['Water Supply'], 3);
        expect(stats.categoryCounts['Roads'], 2);
        expect(stats.categoryCounts['Electricity'], 1);
        expect(stats.categoryCounts['Sanitation'], 1);
        expect(stats.categoryCounts['Gas'], 1);

        // Resolution rate: 1 / 8 = 12.5 -> rounds to 13.0%
        expect(stats.formattedResolutionRate, '13.0%');

        // Personal subsets remain strictly separate (3 and 5)
        final citizenAReports = allReports
            .where((r) => r['citizenId'] == 'citizenA')
            .toList();
        final citizenBReports = allReports
            .where((r) => r['citizenId'] == 'citizenB')
            .toList();
        expect(citizenAReports.length, 3);
        expect(citizenBReports.length, 5);
      },
    );

    test('captures unknown statuses without double-counting or dropping', () {
      final stats = CityStats.fromReportMaps([
        {'status': 'Resolved', 'departmentId': 'water'},
        {'status': 'UnknownLegacyStatus', 'departmentId': 'water'},
        {'departmentId': 'roads'},
      ]);

      expect(stats.totalReports, 3);
      expect(stats.resolvedCount, 1);
      expect(stats.otherStatusCount, 2);
      expect(stats.statusSum, 3);
    });

    test('reflects status updates accurately when recomputed', () {
      final reports = <Map<String, dynamic>>[
        {'status': 'Reported', 'departmentId': 'water'},
        {'status': 'Submitted for verification', 'departmentId': 'water'},
      ];

      final before = CityStats.fromReportMaps(reports);
      expect(before.totalReports, 2);
      expect(before.resolvedCount, 0);
      expect(before.submittedForVerificationCount, 1);

      // Update second report to Resolved
      reports[1]['status'] = 'Resolved';
      final after = CityStats.fromReportMaps(reports);
      expect(after.totalReports, 2);
      expect(after.resolvedCount, 1);
      expect(after.submittedForVerificationCount, 0);
      expect(after.formattedResolutionRate, '50.0%');
      expect(after.statusSum, after.totalReports);
    });

    test(
      'five overview categories are mutually exclusive and sum to total',
      () {
        final stats = CityStats.fromReportMaps([
          {'status': 'Reported'},
          {'status': 'Pending'},
          {'status': 'Submitted'},
          {'status': 'Submitted for verification'},
          {'status': 'Verified'},
          {'status': 'Assigned'},
          {'status': 'Accepted'},
          {'status': 'In progress'},
          {'status': 'Resolved'},
          {'status': 'Solved'},
          {'status': 'Rejected'},
        ]);

        expect(stats.reportedCount, 3);
        expect(stats.submittedForVerificationCount, 1);
        expect(stats.submittedOrPendingCount, 7);
        expect(stats.activeInProgressCount, 1);
        expect(stats.resolvedCount, 2);
        expect(stats.rejectedCount, 1);
        expect(stats.totalReports, 11);
        expect(
          stats.submittedOrPendingCount +
              stats.activeInProgressCount +
              stats.resolvedCount +
              stats.rejectedCount,
          stats.totalReports,
        );
        expect(stats.pendingCount, 4);
        expect(stats.hasValidOverviewTotal, isTrue);
        expect(CityStats.isPendingAdminReview('Reported'), isTrue);
        expect(
          CityStats.isPendingAdminReview('Submitted for verification'),
          isTrue,
        );
        expect(CityStats.isPendingAdminReview('Verified'), isFalse);
        expect(CityStats.isPendingAdminReview('In progress'), isFalse);
        expect(CityStats.isPendingAdminReview('Pending'), isFalse);
        expect(CityStats.isPendingAdminReview('Submitted'), isFalse);
      },
    );

    test('parses Firestore map payload and resolves department stats', () {
      final stats = CityStats.fromMap({
        'totalReports': 4,
        'reportedCount': 1,
        'verifiedCount': 0,
        'assignedCount': 1,
        'acceptedCount': 0,
        'inProgressCount': 1,
        'submittedForVerificationCount': 0,
        'resolvedCount': 1,
        'rejectedCount': 0,
        'otherStatusCount': 0,
        'categoryCounts': {'Water Supply': 3, 'Roads': 1},
        'departmentCounts': {
          'water': {
            'total': 3,
            'assigned': 1,
            'inProgress': 1,
            'submittedForVerification': 0,
            'resolved': 1,
            'rejected': 0,
            'other': 0,
          },
          'roads': {
            'total': 1,
            'assigned': 0,
            'inProgress': 0,
            'submittedForVerification': 0,
            'resolved': 0,
            'rejected': 0,
            'other': 0,
          },
        },
      });

      final waterStats = stats.statsForDepartment('Water');
      expect(waterStats.total, 3);
      expect(waterStats.assigned, 1);
      expect(waterStats.inProgress, 1);
      expect(waterStats.resolved, 1);

      final allStats = stats.statsForDepartment('Unassigned');
      expect(allStats.total, 4);
      expect(allStats.resolved, 1);
    });
  });
}
