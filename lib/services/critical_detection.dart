import 'dart:math' as math;

/// Civic Pulse — AI Smart Critical Detection (Phase 1).
///
/// Phase 1 is an explainable scoring engine, not a trained ML model:
/// report data is still limited, so the system combines geospatial
/// clustering, category severity, distinct reporters and growth rate
/// into a 0–100 risk score. Every alert can explain WHY it fired,
/// which is what an admin (and a viva examiner) actually needs.
/// Phase 2 can train a model on the alerts/reports this collects.
///
/// The same constants/logic are mirrored in the Cloudflare Worker
/// (`notifications-worker/src/index.js`), which runs detection
/// server-side on every new report because Firestore rules rightly
/// stop a citizen reading other citizens' reports. Keep both in sync.
class CriticalDetectionConfig {
  const CriticalDetectionConfig._();

  /// Reports further apart than this are not the same incident area.
  static const double clusterRadiusMeters = 500;

  /// Only reports this recent count towards a cluster.
  static const Duration timeWindow = Duration(hours: 2);

  /// Reports in the last 30 minutes count as "growing fast".
  static const Duration recentWindow = Duration(minutes: 30);

  /// Critical needs at least this many reports in the cluster…
  static const int criticalMinReports = 4;

  /// …and at least this risk score.
  static const double criticalMinScore = 55;

  /// Exception: fewer reports can still be Critical when they are
  /// individually dangerous (e.g. 3 Electricity reports = live wires).
  static const int severeMinReports = 3;
  static const double severeAvgSeverity = 9;
  static const double severeMinScore = 60;

  /// A very high score is Critical regardless of the count rules.
  static const double criticalScoreAlone = 75;

  /// Watch = worth an admin's eye, not yet an emergency.
  static const int watchMinReports = 3;
  static const double watchMinScore = 40;

  /// Category severity 0–10. Electricity / Public Safety can kill,
  /// water/drainage damage property fast, garbage is a nuisance.
  /// Aliases cover older category names already in the database.
  static const Map<String, double> categorySeverity = {
    'electricity': 10,
    'public safety': 10,
    'gas': 9,
    'water supply': 8,
    'water': 8,
    'water leakage': 8,
    'drainage': 8,
    'road maintenance': 5,
    'road damage': 5,
    'roads': 5,
    'street lights': 5,
    'street light': 5,
    'public property': 4,
    'sanitation': 3,
    'garbage': 3,
    'other': 3,
  };

  static double severityFor(String category) =>
      categorySeverity[category.trim().toLowerCase()] ?? 3;
}

enum CriticalLevel { normal, watch, critical }

/// One report reduced to what detection needs. Pure data, no Firestore.
class CriticalReportInput {
  const CriticalReportInput({
    required this.id,
    required this.category,
    required this.createdAt,
    this.latitude,
    this.longitude,
    this.reporterId,
    this.status = 'Reported',
    this.address = '',
    this.departmentId,
  });

  final String id;
  final String category;
  final DateTime createdAt;
  final double? latitude;
  final double? longitude;
  final String? reporterId;
  final String status;
  final String address;
  final String? departmentId;

  bool get hasUsableLocation =>
      latitude != null &&
      longitude != null &&
      !(latitude == 0 && longitude == 0) &&
      latitude!.abs() <= 90 &&
      longitude!.abs() <= 180;

  bool get isOpen {
    final s = status.trim().toLowerCase();
    return s != 'resolved' && s != 'rejected';
  }
}

/// Result of evaluating one cluster around a seed report.
class CriticalClusterResult {
  const CriticalClusterResult({
    required this.level,
    required this.riskScore,
    required this.reports,
    required this.distinctReporters,
    required this.dominantCategory,
    required this.centerLatitude,
    required this.centerLongitude,
    required this.radiusMeters,
    required this.spanMinutes,
    required this.explanation,
    required this.dedupeKey,
  });

  final CriticalLevel level;

  /// 0–100.
  final double riskScore;
  final List<CriticalReportInput> reports;
  final int distinctReporters;
  final String dominantCategory;
  final double centerLatitude;
  final double centerLongitude;

  /// Furthest report from the centre, metres.
  final double radiusMeters;

  /// Minutes between oldest and newest report in the cluster.
  final int spanMinutes;

  /// Human-readable WHY, e.g. "5 Water Supply reports within 400 m
  /// in 90 min, reported by 4 citizens".
  final String explanation;

  /// Stable id for the same area+category+time bucket, so repeated
  /// reports update one alert instead of spamming new ones.
  final String dedupeKey;

  int get reportCount => reports.length;
  bool get isCritical => level == CriticalLevel.critical;
}

class CriticalDetectionEngine {
  const CriticalDetectionEngine._();

  /// Great-circle distance in metres.
  static double haversineMeters(
    double lat1,
    double lng1,
    double lat2,
    double lng2,
  ) {
    const earthRadius = 6371000.0;
    final dLat = _rad(lat2 - lat1);
    final dLng = _rad(lng2 - lng1);
    final a =
        math.sin(dLat / 2) * math.sin(dLat / 2) +
        math.cos(_rad(lat1)) *
            math.cos(_rad(lat2)) *
            math.sin(dLng / 2) *
            math.sin(dLng / 2);
    return earthRadius * 2 * math.atan2(math.sqrt(a), math.sqrt(1 - a));
  }

  static double _rad(double deg) => deg * math.pi / 180;

  /// Dedupe key: location rounded to ~500 m grid, dominant category,
  /// and a 2-hour time bucket. Same street flooding again next bucket
  /// is a new alert; the 5th report in the same bucket is not.
  static String dedupeKey({
    required double latitude,
    required double longitude,
    required String category,
    required DateTime at,
  }) {
    final latCell = (latitude * 200).round(); // ~0.005° ≈ 550 m
    final lngCell = (longitude * 200).round();
    final bucket =
        at.millisecondsSinceEpoch ~/
        CriticalDetectionConfig.timeWindow.inMilliseconds;
    final cat = category.trim().toLowerCase().replaceAll(
      RegExp(r'[^a-z0-9]+'),
      '_',
    );
    return 'crit_${latCell}_${lngCell}_${cat}_$bucket';
  }

  /// Evaluate the cluster around [seed] from [candidates].
  /// Returns null when the seed has no usable location.
  static CriticalClusterResult? evaluateAround(
    CriticalReportInput seed,
    List<CriticalReportInput> candidates, {
    DateTime? now,
  }) {
    if (!seed.hasUsableLocation) return null;
    final at = now ?? DateTime.now();
    final windowStart = at.subtract(CriticalDetectionConfig.timeWindow);

    final cluster = <CriticalReportInput>[];
    final seen = <String>{};
    for (final r in [seed, ...candidates]) {
      if (!seen.add(r.id)) continue;
      if (!r.isOpen || !r.hasUsableLocation) continue;
      if (r.createdAt.isBefore(windowStart)) continue;
      final dist = haversineMeters(
        seed.latitude!,
        seed.longitude!,
        r.latitude!,
        r.longitude!,
      );
      if (dist <= CriticalDetectionConfig.clusterRadiusMeters) {
        cluster.add(r);
      }
    }
    if (cluster.isEmpty) return null;
    cluster.sort((a, b) => a.createdAt.compareTo(b.createdAt));

    final count = cluster.length;
    final reporters = cluster
        .map((r) => r.reporterId)
        .whereType<String>()
        .where((id) => id.isNotEmpty)
        .toSet();
    final distinctReporters = reporters.isEmpty ? 1 : reporters.length;

    final categoryCounts = <String, int>{};
    var severitySum = 0.0;
    for (final r in cluster) {
      categoryCounts[r.category] = (categoryCounts[r.category] ?? 0) + 1;
      severitySum += CriticalDetectionConfig.severityFor(r.category);
    }
    final dominant = categoryCounts.entries.reduce(
      (a, b) => b.value > a.value ? b : a,
    );
    final avgSeverity = severitySum / count;
    final recentCount = cluster
        .where(
          (r) => r.createdAt.isAfter(
            at.subtract(CriticalDetectionConfig.recentWindow),
          ),
        )
        .length;

    // Risk score 0–100, five explainable parts:
    //   how many reports        up to 35
    //   how dangerous           up to 25
    //   how many citizens       up to 20 (one spammer ≠ emergency)
    //   how fast it is growing  up to 10
    //   same problem repeating  up to 10 (5 water = burst pipe)
    final score =
        (math.min(count, 8) / 8 * 35) +
        (avgSeverity / 10 * 25) +
        (math.min(distinctReporters, 6) / 6 * 20) +
        (recentCount / count * 10) +
        (dominant.value / count * 10);
    final riskScore = double.parse(score.clamp(0, 100).toStringAsFixed(1));

    final level = _levelFor(count, riskScore, avgSeverity);

    final centerLat =
        cluster.map((r) => r.latitude!).reduce((a, b) => a + b) / count;
    final centerLng =
        cluster.map((r) => r.longitude!).reduce((a, b) => a + b) / count;
    var radius = 0.0;
    for (final r in cluster) {
      radius = math.max(
        radius,
        haversineMeters(centerLat, centerLng, r.latitude!, r.longitude!),
      );
    }
    final spanMinutes = cluster.last.createdAt
        .difference(cluster.first.createdAt)
        .inMinutes;

    final explanation =
        '$count ${dominant.key} report${count == 1 ? '' : 's'} within '
        '${radius.round()} m in ${spanMinutes == 0 ? 'under a minute' : '$spanMinutes min'}, '
        'reported by $distinctReporters citizen${distinctReporters == 1 ? '' : 's'}';

    return CriticalClusterResult(
      level: level,
      riskScore: riskScore,
      reports: cluster,
      distinctReporters: distinctReporters,
      dominantCategory: dominant.key,
      centerLatitude: centerLat,
      centerLongitude: centerLng,
      radiusMeters: radius,
      spanMinutes: spanMinutes,
      explanation: explanation,
      dedupeKey: dedupeKey(
        latitude: centerLat,
        longitude: centerLng,
        category: dominant.key,
        at: at,
      ),
    );
  }

  static CriticalLevel _levelFor(int count, double score, double avgSeverity) {
    final critical =
        (count >= CriticalDetectionConfig.criticalMinReports &&
            score >= CriticalDetectionConfig.criticalMinScore) ||
        (count >= CriticalDetectionConfig.severeMinReports &&
            avgSeverity >= CriticalDetectionConfig.severeAvgSeverity &&
            score >= CriticalDetectionConfig.severeMinScore) ||
        score >= CriticalDetectionConfig.criticalScoreAlone;
    if (critical) return CriticalLevel.critical;
    // A single report is never a "zone", however severe: Watch needs
    // at least 2 reports (3 by count alone, or 2 with a high score).
    if (count >= CriticalDetectionConfig.watchMinReports ||
        (count >= 2 && score >= CriticalDetectionConfig.watchMinScore)) {
      return CriticalLevel.watch;
    }
    return CriticalLevel.normal;
  }

  /// Find all Watch/Critical clusters in [reports] (admin-side scan).
  /// Greedy: evaluate around each report, keep the strongest result
  /// per dedupe key.
  static List<CriticalClusterResult> detectClusters(
    List<CriticalReportInput> reports, {
    DateTime? now,
  }) {
    final byKey = <String, CriticalClusterResult>{};
    for (final seed in reports) {
      final result = evaluateAround(seed, reports, now: now);
      if (result == null || result.level == CriticalLevel.normal) continue;
      final existing = byKey[result.dedupeKey];
      if (existing == null || result.riskScore > existing.riskScore) {
        byKey[result.dedupeKey] = result;
      }
    }
    final results = byKey.values.toList()
      ..sort((a, b) => b.riskScore.compareTo(a.riskScore));
    return results;
  }
}
