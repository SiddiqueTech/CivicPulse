import 'package:cloud_firestore/cloud_firestore.dart';

/// A critical-zone alert created by Smart Critical Detection.
///
/// Written server-side by the free Cloudflare Worker when a new report
/// completes a critical cluster; admins read/acknowledge/resolve them.
/// Citizen/Worker never see this collection (Firestore rules).
class CriticalAlert {
  const CriticalAlert({
    required this.id,
    required this.status,
    required this.level,
    required this.riskScore,
    required this.reportCount,
    required this.distinctReporters,
    required this.dominantCategory,
    required this.centerLatitude,
    required this.centerLongitude,
    required this.radiusMeters,
    required this.reportIds,
    required this.explanation,
    this.departmentId,
    this.areaAddress = '',
    this.firstDetectedAt,
    this.lastDetectedAt,
  });

  final String id;

  /// active | acknowledged | resolved
  final String status;

  /// critical | watch
  final String level;
  final double riskScore;
  final int reportCount;
  final int distinctReporters;
  final String dominantCategory;
  final double centerLatitude;
  final double centerLongitude;
  final double radiusMeters;
  final List<String> reportIds;

  /// Why this fired, e.g. "5 Water Supply reports within 400 m in
  /// 90 min, reported by 4 citizens".
  final String explanation;
  final String? departmentId;
  final String areaAddress;
  final DateTime? firstDetectedAt;
  final DateTime? lastDetectedAt;

  bool get isActive => status == 'active';
  bool get isCritical => level == 'critical';

  factory CriticalAlert.fromMap(String id, Map<String, dynamic> data) {
    double num_(dynamic v) => v is num ? v.toDouble() : 0;
    DateTime? date(dynamic v) =>
        v is Timestamp ? v.toDate() : (v is DateTime ? v : null);
    final ids = data['reportIds'];
    return CriticalAlert(
      id: id,
      status: (data['status'] ?? 'active').toString(),
      level: (data['level'] ?? 'critical').toString(),
      riskScore: num_(data['riskScore']),
      reportCount: num_(data['reportCount']).round(),
      distinctReporters: num_(data['distinctReporters']).round(),
      dominantCategory: (data['dominantCategory'] ?? '').toString(),
      centerLatitude: num_(data['centerLatitude']),
      centerLongitude: num_(data['centerLongitude']),
      radiusMeters: num_(data['radiusMeters']),
      reportIds: ids is List
          ? ids.map((e) => e.toString()).where((e) => e.isNotEmpty).toList()
          : const [],
      explanation: (data['explanation'] ?? '').toString(),
      departmentId: data['departmentId']?.toString(),
      areaAddress: (data['areaAddress'] ?? '').toString(),
      firstDetectedAt: date(data['firstDetectedAt']),
      lastDetectedAt: date(data['lastDetectedAt']),
    );
  }

  factory CriticalAlert.fromFirestore(QueryDocumentSnapshot<Object?> doc) {
    final raw = doc.data();
    final data = raw is Map<String, dynamic> ? raw : <String, dynamic>{};
    return CriticalAlert.fromMap(doc.id, data);
  }
}
