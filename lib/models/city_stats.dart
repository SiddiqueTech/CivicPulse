import 'package:cloud_firestore/cloud_firestore.dart';

import 'department.dart';

/// Aggregated city-wide statistics stored at `city_stats/overview`.
///
/// Contains only non-personal aggregate counts. No citizen identifiers,
/// contact details, or private report fields are ever included.
class DepartmentStats {
  const DepartmentStats({
    this.total = 0,
    this.assigned = 0,
    this.inProgress = 0,
    this.submittedForVerification = 0,
    this.resolved = 0,
    this.rejected = 0,
    this.other = 0,
  });

  final int total;
  final int assigned;
  final int inProgress;
  final int submittedForVerification;
  final int resolved;
  final int rejected;
  final int other;

  Map<String, dynamic> toMap() => <String, dynamic>{
    'total': total,
    'assigned': assigned,
    'inProgress': inProgress,
    'submittedForVerification': submittedForVerification,
    'resolved': resolved,
    'rejected': rejected,
    'other': other,
  };

  factory DepartmentStats.fromMap(Map<String, dynamic> map) {
    return DepartmentStats(
      total: _readInt(map['total']),
      assigned: _readInt(map['assigned']),
      inProgress: _readInt(map['inProgress']),
      submittedForVerification: _readInt(map['submittedForVerification']),
      resolved: _readInt(map['resolved']),
      rejected: _readInt(map['rejected']),
      other: _readInt(map['other']),
    );
  }

  DepartmentStats merge(DepartmentStats otherStats) {
    return DepartmentStats(
      total: total + otherStats.total,
      assigned: assigned + otherStats.assigned,
      inProgress: inProgress + otherStats.inProgress,
      submittedForVerification:
          submittedForVerification + otherStats.submittedForVerification,
      resolved: resolved + otherStats.resolved,
      rejected: rejected + otherStats.rejected,
      other: other + otherStats.other,
    );
  }

  static int _readInt(dynamic value) {
    if (value is int) return value;
    if (value is num) return value.toInt();
    return 0;
  }
}

class CityStats {
  const CityStats({
    this.totalReports = 0,
    this.reportedCount = 0,
    this.verifiedCount = 0,
    this.assignedCount = 0,
    this.acceptedCount = 0,
    this.inProgressCount = 0,
    this.submittedForVerificationCount = 0,
    this.resolvedCount = 0,
    this.rejectedCount = 0,
    this.rejectedDeletedCount = 0,
    this.otherStatusCount = 0,
    this.categoryCounts = const <String, int>{},
    this.departmentCounts = const <String, DepartmentStats>{},
  });

  /// Existing CivicPulse report statuses in exact database spelling.
  static const List<String> knownStatuses = <String>[
    'Reported',
    'Verified',
    'Assigned',
    'Accepted',
    'In progress',
    'Submitted for verification',
    'Resolved',
    'Rejected',
  ];

  /// Normalizes a raw Firestore status string into one of the canonical
  /// CivicPulse status values so capitalization, extra spaces, or legacy
  /// synonyms never hide or double-count a report.
  static String normalizeStatus(String? rawStatus) {
    final normalized = (rawStatus ?? '')
        .trim()
        .toLowerCase()
        .replaceAll('_', ' ')
        .replaceAll(RegExp(r'\s+'), ' ');

    switch (normalized) {
      case '':
        return 'Other';
      case 'reported':
      case 'pending':
      case 'submitted':
      case 'new':
      case 'pending approval':
        return 'Reported';
      case 'verified':
        return 'Verified';
      case 'assigned':
        return 'Assigned';
      case 'accepted':
        return 'Accepted';
      case 'in progress':
      case 'inprogress':
        return 'In progress';
      case 'submitted for verification':
      case 'awaiting verification':
      case 'pending verification':
        return 'Submitted for verification';
      case 'resolved':
      case 'solved':
      case 'completed':
        return 'Resolved';
      case 'rejected':
        return 'Rejected';
      default:
        return 'Other';
    }
  }

  /// Returns true when a report is awaiting admin verification or approval
  /// (either newly submitted `'Reported'` or worker `'Submitted for verification'`).
  static bool isPendingAdminReview(String? rawStatus) {
    final status = (rawStatus ?? '')
        .trim()
        .toLowerCase()
        .replaceAll('_', ' ')
        .replaceAll(RegExp(r'\s+'), ' ');
    return status == 'reported' ||
        status == 'submitted for verification' ||
        status == 'awaiting verification' ||
        status == 'pending verification';
  }

  final int totalReports;
  final int reportedCount;
  final int verifiedCount;
  final int assignedCount;
  final int acceptedCount;
  final int inProgressCount;
  final int submittedForVerificationCount;
  final int resolvedCount;

  /// Total rejected reports, including ones already deleted from the
  /// database (see [rejectedDeletedCount]).
  final int rejectedCount;

  /// How many rejected reports have been deleted from Firestore. The
  /// count is kept forever in `city_stats/overview` so statistics totals
  /// never shrink when a rejected report document is removed.
  final int rejectedDeletedCount;
  final int otherStatusCount;
  final Map<String, int> categoryCounts;
  final Map<String, DepartmentStats> departmentCounts;

  /// Sum of all mutually exclusive status buckets retained for diagnostics.
  int get statusSum =>
      submittedOrPendingCount +
      activeInProgressCount +
      resolvedCount +
      rejectedCount;

  /// Pending / review count using existing statuses.
  int get pendingCount => reportedCount + submittedForVerificationCount;

  /// Mutually exclusive Citizen City Overview category: Submitted /
  /// Pending — everything not started yet (`Reported`, `Verified`,
  /// `Assigned`, `Accepted`, `Submitted for verification`, unknown).
  /// A report only leaves this bucket when work actually starts or ends.
  int get submittedOrPendingCount =>
      reportedCount +
      verifiedCount +
      assignedCount +
      acceptedCount +
      submittedForVerificationCount +
      otherStatusCount;

  /// Citizen City Overview "In Progress": ONLY reports whose status is
  /// exactly `In progress` — i.e. the worker has tapped Start.
  /// Assigned/Accepted reports are not counted here.
  int get activeInProgressCount => inProgressCount;

  /// The overview always exposes exactly five mutually exclusive buckets.
  /// Unknown legacy statuses are included in Submitted / Pending so no report
  /// is dropped and the aggregate total remains consistent.
  bool get hasValidOverviewTotal => totalReports == statusSum;

  /// Percentage of resolved reports out of [totalReports] (0 when empty).
  double get resolutionRate =>
      totalReports > 0 ? (resolvedCount / totalReports * 100) : 0.0;

  /// Formatted resolution rate matching the existing Citizen Dashboard card.
  String get formattedResolutionRate =>
      totalReports > 0 ? '${resolutionRate.roundToDouble()}%' : '0%';

  /// Deterministic signature used to avoid redundant Firestore writes when
  /// aggregate counts have not changed.
  String get signature {
    final sortedCategories = categoryCounts.keys.toList()..sort();
    final sortedDepartments = departmentCounts.keys.toList()..sort();
    final catPart = sortedCategories
        .map((k) => '$k:${categoryCounts[k]}')
        .join(',');
    final deptPart = sortedDepartments
        .map((k) {
          final d = departmentCounts[k]!;
          return '$k:${d.total}/${d.assigned}/${d.inProgress}/${d.submittedForVerification}/${d.resolved}/${d.rejected}/${d.other}';
        })
        .join(',');
    return '$totalReports|$reportedCount|$verifiedCount|$assignedCount|$acceptedCount|$inProgressCount|$submittedForVerificationCount|$resolvedCount|$rejectedCount|$rejectedDeletedCount|$otherStatusCount|$catPart|$deptPart';
  }

  /// Serializes only aggregate counts (no PII) for `city_stats/overview`.
  Map<String, dynamic> toMap() => <String, dynamic>{
    'totalReports': totalReports,
    'reportedCount': reportedCount,
    'verifiedCount': verifiedCount,
    'assignedCount': assignedCount,
    'acceptedCount': acceptedCount,
    'inProgressCount': inProgressCount,
    'submittedForVerificationCount': submittedForVerificationCount,
    'resolvedCount': resolvedCount,
    'rejectedCount': rejectedCount,
    'rejectedDeletedCount': rejectedDeletedCount,
    'otherStatusCount': otherStatusCount,
    'categoryCounts': categoryCounts,
    'departmentCounts': departmentCounts.map(
      (key, value) => MapEntry(key, value.toMap()),
    ),
  };

  /// Returns aggregated stats for [department], or all departments when
  /// [department] is empty or `'Unassigned'`.
  DepartmentStats statsForDepartment(String department) {
    final normalized = canonicalDepartmentId(department);
    if (normalized.isEmpty || normalized == 'unassigned') {
      return departmentCounts.values.fold(
        const DepartmentStats(),
        (acc, item) => acc.merge(item),
      );
    }

    var merged = const DepartmentStats();
    for (final entry in departmentCounts.entries) {
      if (canonicalDepartmentId(entry.key) == normalized) {
        merged = merged.merge(entry.value);
      }
    }
    return merged;
  }

  factory CityStats.empty() => const CityStats();

  factory CityStats.fromMap(Map<String, dynamic> data) {
    final rawCategories = data['categoryCounts'];
    final categories = <String, int>{};
    if (rawCategories is Map) {
      for (final entry in rawCategories.entries) {
        final key = entry.key.toString();
        final val = entry.value;
        if (val is num) {
          categories[key] = val.toInt();
        }
      }
    }

    final rawDepartments = data['departmentCounts'];
    final departments = <String, DepartmentStats>{};
    if (rawDepartments is Map) {
      for (final entry in rawDepartments.entries) {
        final key = entry.key.toString();
        final val = entry.value;
        if (val is Map) {
          departments[key] = DepartmentStats.fromMap(
            Map<String, dynamic>.from(val),
          );
        }
      }
    }

    final reported = _readInt(data['reportedCount']);
    final verified = _readInt(data['verifiedCount']);
    final assigned = _readInt(data['assignedCount']);
    final accepted = _readInt(data['acceptedCount']);
    final inProgress = _readInt(data['inProgressCount']);
    final submitted = _readInt(data['submittedForVerificationCount']);
    final resolved = _readInt(data['resolvedCount']);
    final rejectedDeleted = _readInt(data['rejectedDeletedCount']);
    // Stored rejectedCount is the total (including deleted). If only the
    // deleted counter exists so far, it is the total.
    final storedRejected = _readInt(data['rejectedCount']);
    final rejected = storedRejected > rejectedDeleted
        ? storedRejected
        : rejectedDeleted;
    final other = _readInt(data['otherStatusCount']);

    final stats = CityStats(
      totalReports: 0,
      reportedCount: reported,
      verifiedCount: verified,
      assignedCount: assigned,
      acceptedCount: accepted,
      inProgressCount: inProgress,
      submittedForVerificationCount: submitted,
      resolvedCount: resolved,
      rejectedCount: rejected,
      rejectedDeletedCount: rejectedDeleted,
      otherStatusCount: other,
      categoryCounts: categories,
      departmentCounts: departments,
    );
    final total = stats.statusSum;

    return CityStats(
      totalReports: total,
      reportedCount: reported,
      verifiedCount: verified,
      assignedCount: assigned,
      acceptedCount: accepted,
      inProgressCount: inProgress,
      submittedForVerificationCount: submitted,
      resolvedCount: resolved,
      rejectedCount: rejected,
      rejectedDeletedCount: rejectedDeleted,
      otherStatusCount: other,
      categoryCounts: categories,
      departmentCounts: departments,
    );
  }

  factory CityStats.fromFirestore(DocumentSnapshot<Object?> doc) {
    if (!doc.exists) return CityStats.empty();
    final raw = doc.data();
    if (raw is Map<String, dynamic>) {
      return CityStats.fromMap(raw);
    }
    if (raw is Map) {
      return CityStats.fromMap(Map<String, dynamic>.from(raw));
    }
    return CityStats.empty();
  }

  /// Computes mutually exclusive city-wide stats from raw report maps.
  ///
  /// [rejectedDeletedCount] is the persistent counter of rejected reports
  /// already deleted from Firestore; it is added to the rejected total
  /// (and the grand total) so deleting rejected documents never shrinks
  /// the statistics.
  factory CityStats.fromReportMaps(
    Iterable<Map<String, dynamic>> reports, {
    int rejectedDeletedCount = 0,
  }) {
    var reported = 0;
    var verified = 0;
    var assigned = 0;
    var accepted = 0;
    var inProgress = 0;
    var submitted = 0;
    var resolved = 0;
    var rejected = 0;
    var other = 0;

    final categories = <String, int>{};
    final deptTotals = <String, _MutableDeptStats>{};

    for (final report in reports) {
      final status = normalizeStatus(report['status']?.toString());
      final category = (report['category']?.toString() ?? '').trim();
      final department = reportDepartmentId(report);

      if (category.isNotEmpty) {
        categories[category] = (categories[category] ?? 0) + 1;
      }

      final deptKey = department;
      final dept = deptTotals.putIfAbsent(deptKey, _MutableDeptStats.new);
      dept.total++;

      switch (status) {
        case 'Reported':
          reported++;
          break;
        case 'Verified':
          verified++;
          break;
        case 'Assigned':
          assigned++;
          dept.assigned++;
          break;
        case 'Accepted':
          accepted++;
          dept.assigned++;
          break;
        case 'In progress':
          inProgress++;
          dept.inProgress++;
          break;
        case 'Submitted for verification':
          submitted++;
          dept.submittedForVerification++;
          break;
        case 'Resolved':
          resolved++;
          dept.resolved++;
          break;
        case 'Rejected':
          rejected++;
          dept.rejected++;
          break;
        default:
          other++;
          dept.other++;
          break;
      }
    }

    final total =
        reported +
        submitted +
        other +
        verified +
        assigned +
        accepted +
        inProgress +
        resolved +
        rejected +
        rejectedDeletedCount;

    return CityStats(
      totalReports: total,
      reportedCount: reported,
      verifiedCount: verified,
      assignedCount: assigned,
      acceptedCount: accepted,
      inProgressCount: inProgress,
      submittedForVerificationCount: submitted,
      resolvedCount: resolved,
      rejectedCount: rejected + rejectedDeletedCount,
      rejectedDeletedCount: rejectedDeletedCount,
      otherStatusCount: other,
      categoryCounts: categories,
      departmentCounts: deptTotals.map(
        (key, value) => MapEntry(key, value.toImmutable()),
      ),
    );
  }

  static int _readInt(dynamic value) {
    if (value is int) return value;
    if (value is num) return value.toInt();
    return 0;
  }
}

class _MutableDeptStats {
  int total = 0;
  int assigned = 0;
  int inProgress = 0;
  int submittedForVerification = 0;
  int resolved = 0;
  int rejected = 0;
  int other = 0;

  DepartmentStats toImmutable() {
    return DepartmentStats(
      total: total,
      assigned: assigned,
      inProgress: inProgress,
      submittedForVerification: submittedForVerification,
      resolved: resolved,
      rejected: rejected,
      other: other,
    );
  }
}
