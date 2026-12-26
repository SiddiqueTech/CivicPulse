import 'dart:async';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart' show debugPrint;

import 'push_notification_service.dart';

/// A report-status problem with a clear, user-facing explanation.
class ReportStatusException implements Exception {
  const ReportStatusException(this.message);

  final String message;

  @override
  String toString() => message;
}

/// Firestore service for CivicPulse.
class FirestoreService {
  /// Canonical status transitions. Worker decline is handled separately by
  /// [declineAssignedTask] because it returns the report to the admin queue
  /// instead of terminally rejecting the citizen's report.
  static const Map<String, List<String>> allowedStatusTransitions =
      <String, List<String>>{
        'Reported': ['Verified', 'Rejected'],
        'Verified': ['Assigned', 'Rejected'],
        'Assigned': ['Accepted', 'Rejected'],
        'Accepted': ['In progress', 'Submitted for verification', 'Rejected'],
        'In progress': ['Submitted for verification', 'Rejected'],
        'Submitted for verification': ['Resolved', 'In progress', 'Rejected'],
        'Resolved': [],
        'Rejected': [],
      };

  static bool canTransition(String from, String to) =>
      (allowedStatusTransitions[from] ?? const <String>[]).contains(to);

  /// Worker may submit completed work from either of these statuses.
  static bool canSubmitForVerification(String status) =>
      status == 'Accepted' || status == 'In progress';

  /// Converts backend errors into short messages that explain what to do,
  /// instead of a generic "try again" that hides the real problem.
  static String friendlyError(Object error) {
    if (error is ReportStatusException) return error.message;
    if (error is TimeoutException) {
      return 'The server took too long to respond. Check the report status '
          'before trying again, in case it already updated.';
    }
    if (error is FirebaseException) {
      switch (error.code) {
        case 'permission-denied':
          return 'Permission denied. Your account may not be approved for '
              'this action, or the latest Firestore rules have not been '
              'deployed yet.';
        case 'unavailable':
        case 'deadline-exceeded':
          return 'Network/server unavailable. Check your internet and try again.';
        case 'not-found':
          return 'This report could not be found. It may have been removed.';
        default:
          return error.message ?? 'Something went wrong (${error.code}).';
      }
    }
    final text = error.toString().replaceFirst('Exception: ', '');
    return text.isEmpty ? 'Something went wrong. Please try again.' : text;
  }

  FirestoreService._();

  static final FirestoreService instance = FirestoreService._();

  FirebaseFirestore? _dbInstance;
  FirebaseFirestore get _db => _dbInstance ??= FirebaseFirestore.instance;

  FirebaseAuth? _authInstance;
  FirebaseAuth get _auth => _authInstance ??= FirebaseAuth.instance;

  // Collection references

  CollectionReference get _users => _db.collection('users');
  CollectionReference get _departments => _db.collection('departments');
  CollectionReference get _reports => _db.collection('reports');
  CollectionReference get _assignments => _db.collection('assignments');
  CollectionReference get _notifications => _db.collection('notifications');
  CollectionReference get _reportHistory => _db.collection('report_history');
  CollectionReference get _cityStats => _db.collection('city_stats');

  // Users

  Future<void> saveUserProfile({
    required String uid,
    required String name,
    required String email,
    required String role,
    String? phone,
    String? profileImageUrl,
    bool isActive = true,
    DateTime? createdAt,
    DateTime? updatedAt,
    String? address,
    String? department,
    String? departmentId,
    String? departmentName,
    bool? workerApproved,
    bool? emailVerified,
    String? status,
    String? adminLevel,
    bool? adminAuthorized,
  }) async {
    final now = DateTime.now();

    final data = <String, dynamic>{
      'uid': uid,
      'name': name,
      'email': email,
      'role': role,
      'isActive': isActive,
      'createdAt': createdAt ?? now,
      'updatedAt': updatedAt ?? now,
    };

    if (phone != null) data['phone'] = phone;
    if (emailVerified != null) {
      data['emailVerified'] = emailVerified;
    }
    if (status != null) data['status'] = status;

    if (role == 'Citizen' && address != null) {
      data['address'] = address;
    } else if (role == 'Worker') {
      if (department != null) data['department'] = department;
      if (departmentId != null) {
        data['departmentId'] = departmentId;
      }
      if (departmentName != null) {
        data['departmentName'] = departmentName;
      }
      if (workerApproved != null) {
        data['workerApproved'] = workerApproved;
      }
    } else if (role == 'Admin') {
      if (adminLevel != null) data['adminLevel'] = adminLevel;
      if (adminAuthorized != null) {
        data['adminAuthorized'] = adminAuthorized;
      }
    }

    if (profileImageUrl != null && profileImageUrl.isNotEmpty) {
      data['profileImageUrl'] = profileImageUrl;
    }

    await _users.doc(uid).set(data, SetOptions(merge: true));
  }

  Future<void> createUserProfile({
    required String uid,
    required String name,
    required String email,
    required String role,
    String? phone,
    String? department,
    String? departmentName,
    String? departmentId,
    bool? workerApproved,
    bool emailVerified = false,
    bool isActive = true,
    String? status,
    bool merge = true,
  }) async {
    if (uid.trim().isEmpty) {
      throw ArgumentError(
        'Cannot create a user profile without a Firebase UID.',
      );
    }

    if (role != 'Citizen' && role != 'Worker' && role != 'Admin') {
      throw ArgumentError('Unknown role "$role".');
    }

    final isWorker = role == 'Worker';

    final data = <String, dynamic>{
      'uid': uid,
      'name': name,
      'email': email,
      'role': role,
      'emailVerified': emailVerified,
      'status': status ?? (isWorker ? 'Pending' : 'Active'),
      'isActive': isActive,
      'createdAt': FieldValue.serverTimestamp(),
      'updatedAt': FieldValue.serverTimestamp(),
    };

    if (phone != null && phone.isNotEmpty) {
      data['phone'] = phone;
    }

    if (isWorker) {
      if (department != null) {
        data['department'] = department;
      }
      if (departmentId != null) {
        data['departmentId'] = departmentId;
      }
      if (departmentName != null) {
        data['departmentName'] = departmentName;
      }

      data['workerApproved'] = workerApproved ?? false;
    }

    await _users.doc(uid).set(data, merge ? SetOptions(merge: true) : null);
  }

  Future<bool> profileExists(String uid) async {
    final doc = await _users.doc(uid).get();
    return doc.exists;
  }

  Future<void> updateEmailVerificationStatus(
    String uid,
    bool emailVerified,
  ) async {
    final ref = _users.doc(uid);
    final snap = await ref.get();

    if (!snap.exists) return;

    await ref.update({
      'emailVerified': emailVerified,
      'updatedAt': FieldValue.serverTimestamp(),
    });
  }

  Future<Map<String, dynamic>?> getUserProfile(String uid) async {
    final doc = await _users.doc(uid).get();

    if (!doc.exists) return null;

    return doc.data() as Map<String, dynamic>?;
  }

  Future<Map<String, dynamic>?> getCurrentUserProfile() async {
    final user = _auth.currentUser;

    if (user == null) return null;

    return getUserProfile(user.uid);
  }

  Future<void> updateUserProfile({
    required String uid,
    String? name,
    String? email,
    String? phone,
    String? profileImageUrl,
    bool? isActive,
    String? address,
    String? departmentId,
    String? departmentName,
    bool? workerApproved,
    String? adminLevel,
  }) async {
    final updates = <String, dynamic>{
      'updatedAt': FieldValue.serverTimestamp(),
    };

    if (name != null) updates['name'] = name;
    if (email != null) updates['email'] = email;
    if (phone != null) updates['phone'] = phone;

    if (profileImageUrl != null && profileImageUrl.isNotEmpty) {
      updates['profileImageUrl'] = profileImageUrl;
    }

    if (isActive != null) updates['isActive'] = isActive;
    if (address != null) updates['address'] = address;

    if (departmentId != null) {
      updates['departmentId'] = departmentId;
    }

    if (departmentName != null) {
      updates['departmentName'] = departmentName;
    }

    if (workerApproved != null) {
      updates['workerApproved'] = workerApproved;
    }

    if (adminLevel != null) updates['adminLevel'] = adminLevel;

    await _users.doc(uid).update(updates);
  }

  // Departments

  Future<void> seedDepartments() async {
    final departments = <Map<String, dynamic>>[
      {
        'departmentId': 'water',
        'name': 'Water Supply',
        'description': 'Water infrastructure and resources',
        'isActive': true,
        'createdAt': FieldValue.serverTimestamp(),
        'updatedAt': FieldValue.serverTimestamp(),
      },
      {
        'departmentId': 'gas',
        'name': 'Gas',
        'description': 'Gas network and infrastructure',
        'isActive': true,
        'createdAt': FieldValue.serverTimestamp(),
        'updatedAt': FieldValue.serverTimestamp(),
      },
      {
        'departmentId': 'electricity',
        'name': 'Electricity',
        'description': 'Power grid and electrical infrastructure',
        'isActive': true,
        'createdAt': FieldValue.serverTimestamp(),
        'updatedAt': FieldValue.serverTimestamp(),
      },
      {
        'departmentId': 'sanitation',
        'name': 'Sanitation',
        'description': 'Waste management and sanitation services',
        'isActive': true,
        'createdAt': FieldValue.serverTimestamp(),
        'updatedAt': FieldValue.serverTimestamp(),
      },
      {
        'departmentId': 'roads',
        'name': 'Roads',
        'description': 'Road maintenance and infrastructure',
        'isActive': true,
        'createdAt': FieldValue.serverTimestamp(),
        'updatedAt': FieldValue.serverTimestamp(),
      },
    ];

    final batch = _db.batch();

    for (final dept in departments) {
      final id = dept['departmentId'] as String;
      batch.set(_departments.doc(id), dept);
    }

    await batch.commit();
  }

  Future<bool> departmentsExist() async {
    final snapshot = await _departments.limit(1).get();
    return snapshot.docs.isNotEmpty;
  }

  Future<List<QueryDocumentSnapshot>> getDepartments() async {
    final snapshot = await _departments.get();
    return snapshot.docs;
  }

  Future<DocumentSnapshot?> getDepartment(String departmentId) async {
    final doc = await _departments.doc(departmentId).get();

    if (!doc.exists) return null;

    return doc;
  }

  // Reports

  Future<String> createReport({
    required String citizenId,
    required String citizenName,
    required String category,
    required String description,
    double latitude = 0.0,
    double longitude = 0.0,
    required String address,
    required String departmentId,
  }) async {
    final reportId = 'REP-${DateTime.now().millisecondsSinceEpoch}';

    await _reports
        .doc(reportId)
        .set({
          'reportId': reportId,
          'citizenId': citizenId,
          'citizenName': citizenName,
          'category': category,
          'description': description,
          'location': {
            'latitude': latitude,
            'longitude': longitude,
            'address': address,
          },
          'departmentId': departmentId,
          'status': 'Reported',
          'assignedWorkerId': null,
          'createdAt': FieldValue.serverTimestamp(),
          'updatedAt': FieldValue.serverTimestamp(),
        })
        .timeout(const Duration(seconds: 15));

    // Free push to admins (fire-and-forget; never blocks report creation).
    PushNotificationService.instance.notifyEventInBackground(
      event: 'new_report',
      reportId: reportId,
    );

    return reportId;
  }

  /// Single report document stream (fast detail screens).
  Stream<DocumentSnapshot> getReportStream(String reportId) {
    return _reports.doc(reportId).snapshots();
  }

  Stream<QuerySnapshot> getReportsByCitizen(String citizenId) {
    return _reports
        .where('citizenId', isEqualTo: citizenId)
        .orderBy('createdAt', descending: true)
        .snapshots();
  }

  /// All reports, newest first. [limit] bounds how many documents are
  /// streamed at once (data itself is never deleted or hidden permanently;
  /// callers can raise the limit / load more to reach older reports).
  Stream<QuerySnapshot> getAllReports({int? limit}) {
    Query query = _reports.orderBy('createdAt', descending: true);
    if (limit != null) query = query.limit(limit);
    return query.snapshots();
  }

  Stream<QuerySnapshot> getReportsByStatus(String status, {int? limit}) {
    Query query = _reports
        .where('status', isEqualTo: status)
        .orderBy('createdAt');
    if (limit != null) query = query.limit(limit);
    return query.snapshots();
  }

  Stream<QuerySnapshot> getReportsByWorker(String workerId) {
    return _reports.where('assignedWorkerId', isEqualTo: workerId).snapshots();
  }

  /// Streams aggregated city-wide report statistics from `city_stats/overview`.
  ///
  /// Contains only non-personal aggregate counts so citizens and workers
  /// receive city-wide totals without reading private report documents.
  Stream<DocumentSnapshot> getCityStatsStream() {
    return _cityStats.doc('overview').snapshots();
  }

  /// Writes aggregate-only city statistics to `city_stats/overview`.
  ///
  /// Permitted exclusively for authorized admins per Firestore security rules.
  ///
  /// The persistent `rejectedDeletedCount` counter is never reset by a
  /// sync: the higher of the stored counter and the incoming one wins,
  /// and the rejected/total counts are adjusted to match, so deleting
  /// rejected report documents never shrinks the statistics.
  Future<void> updateCityStats(Map<String, dynamic> statsMap) async {
    final ref = _cityStats.doc('overview');
    await _db
        .runTransaction((transaction) async {
          final snap = await transaction.get(ref);
          final existing = snap.exists
              ? (snap.data() as Map<String, dynamic>? ?? <String, dynamic>{})
              : <String, dynamic>{};
          int readInt(dynamic v) => v is num ? v.toInt() : 0;
          final storedDeleted = readInt(existing['rejectedDeletedCount']);
          final incomingDeleted = readInt(statsMap['rejectedDeletedCount']);
          final effectiveDeleted = storedDeleted > incomingDeleted
              ? storedDeleted
              : incomingDeleted;
          final delta = effectiveDeleted - incomingDeleted;
          final merged = <String, dynamic>{
            ...statsMap,
            'rejectedDeletedCount': effectiveDeleted,
            'rejectedCount': readInt(statsMap['rejectedCount']) + delta,
            'totalReports': readInt(statsMap['totalReports']) + delta,
            'updatedAt': FieldValue.serverTimestamp(),
          };
          transaction.set(ref, merged);
        })
        .timeout(const Duration(seconds: 15));
  }

  bool _rejectedMigrationRunning = false;

  /// Deletes any existing 'Rejected' report documents, counting each one
  /// into the persistent `rejectedDeletedCount` counter first.
  ///
  /// Safe to call repeatedly and from several admin screens: each report
  /// is handled in its own transaction that re-checks the status, so a
  /// report can never be counted twice. Returns how many were removed.
  Future<int> migrateRejectedReportsToCounter() async {
    if (_rejectedMigrationRunning) return 0;
    _rejectedMigrationRunning = true;
    var removed = 0;
    try {
      final snap = await _reports
          .where('status', whereIn: const ['Rejected', 'rejected'])
          .limit(100)
          .get();
      for (final doc in snap.docs) {
        final didRemove = await _deleteRejectedReport(doc.id);
        if (didRemove) removed++;
      }
    } catch (error) {
      debugPrint('Rejected-report cleanup skipped: $error');
    } finally {
      _rejectedMigrationRunning = false;
    }
    return removed;
  }

  /// Counts [reportId] into the rejected counter and deletes the report
  /// (plus its assignment records) in one transaction. Returns false when
  /// the report is missing or no longer rejected (already handled).
  Future<bool> _deleteRejectedReport(String reportId) async {
    final assignmentSnap = await _assignments
        .where('reportId', isEqualTo: reportId)
        .get();
    final assignmentRefs = assignmentSnap.docs
        .map((doc) => doc.reference)
        .toList();
    return _db.runTransaction<bool>((transaction) async {
      final reportRef = _reports.doc(reportId);
      final statsRef = _cityStats.doc('overview');
      final reportSnap = await transaction.get(reportRef);
      final statsSnap = await transaction.get(statsRef);
      if (!reportSnap.exists) return false;
      final report = reportSnap.data() as Map<String, dynamic>;
      final status = report['status']?.toString().trim().toLowerCase();
      if (status != 'rejected') return false;
      final stats = statsSnap.exists
          ? (statsSnap.data() as Map<String, dynamic>? ?? <String, dynamic>{})
          : <String, dynamic>{};
      final counter = stats['rejectedDeletedCount'];
      transaction.set(statsRef, {
        'rejectedDeletedCount': (counter is num ? counter.toInt() : 0) + 1,
        'updatedAt': FieldValue.serverTimestamp(),
      }, SetOptions(merge: true));
      for (final ref in assignmentRefs) {
        transaction.delete(ref);
      }
      transaction.delete(reportRef);
      return true;
    });
  }

  /// Updates report status, saves decision notes and notifies the citizen.
  Future<String?> updateReportStatus({
    required String reportId,
    required String newStatus,
    required String changedByUid,
    required String changedByName,
    String? note,
  }) async {
    var rejectedCitizenId = '';
    final result = await _db
        .runTransaction<String>((transaction) async {
          final reportRef = _reports.doc(reportId);
          final statsRef = _cityStats.doc('overview');
          final reportSnap = await transaction.get(reportRef);
          // Read the stats doc up-front (transactions read before writing)
          // so a rejection can increment the deleted-rejected counter.
          final statsSnap = newStatus == 'Rejected'
              ? await transaction.get(statsRef)
              : null;

          if (!reportSnap.exists) {
            throw const ReportStatusException(
              'This report could not be found. It may have been removed.',
            );
          }

          final report = reportSnap.data() as Map<String, dynamic>;

          final currentStatus = report['status']?.toString() ?? 'Reported';

          if (!canTransition(currentStatus, newStatus)) {
            throw ReportStatusException(
              newStatus == 'Submitted for verification'
                  ? 'This task cannot be submitted from "$currentStatus" status. '
                        'Accept the task first, then submit the completed work.'
                  : 'This report is currently "$currentStatus", so it cannot '
                        'move to "$newStatus". Refresh and check its status.',
            );
          }

          final historyRef = _reportHistory.doc();
          final notificationRef = _notifications.doc();
          final now = FieldValue.serverTimestamp();

          final decisionNote = (note ?? '').trim().isNotEmpty
              ? note!.trim()
              : 'Status updated by $changedByName';

          final reportUpdates = <String, dynamic>{
            'status': newStatus,
            'updatedAt': now,
          };

          if (newStatus == 'Verified') {
            reportUpdates['verifiedBy'] = changedByUid;
            reportUpdates['verifiedAt'] = now;
            reportUpdates['rejectionReason'] = FieldValue.delete();
          }

          // Rejection deletes the report document (owner's requirement);
          // only the persistent counter, history and the citizen
          // notification remain.
          final isRejection = newStatus == 'Rejected';

          if (newStatus == 'Resolved') {
            reportUpdates['completedAt'] = now;
            reportUpdates['verifiedBy'] = changedByUid;
            reportUpdates['verifiedAt'] = now;
          }

          if (isRejection) {
            final stats = statsSnap != null && statsSnap.exists
                ? (statsSnap.data() as Map<String, dynamic>? ??
                      <String, dynamic>{})
                : <String, dynamic>{};
            final counter = stats['rejectedDeletedCount'];
            transaction.set(statsRef, {
              'rejectedDeletedCount':
                  (counter is num ? counter.toInt() : 0) + 1,
              'updatedAt': now,
            }, SetOptions(merge: true));
            transaction.delete(reportRef);
          } else {
            transaction.update(reportRef, reportUpdates);
          }

          transaction.set(historyRef, {
            'historyId': historyRef.id,
            'reportId': reportId,
            'changedByUid': changedByUid,
            'oldStatus': currentStatus,
            'newStatus': newStatus,
            'note': decisionNote,
            'createdAt': now,
          });

          final citizenId = report['citizenId']?.toString().trim() ?? '';
          rejectedCitizenId = citizenId;

          // In-app notice goes to the citizen who owns the report. Rules allow
          // this for admins and for the assigned worker; push alerts for other
          // roles (admins/worker) are sent by the free worker after success.
          final targetUid = citizenId;

          if (targetUid.isNotEmpty) {
            final message = newStatus == 'Rejected'
                ? 'Report $reportId was rejected. Reason: $decisionNote'
                : 'Report $reportId status changed to $newStatus.';

            transaction.set(notificationRef, {
              'notificationId': notificationRef.id,
              'recipientUid': targetUid,
              'title': newStatus == 'Rejected'
                  ? 'Report Rejected'
                  : 'Report Status Updated',
              'message': message,
              'type': PushNotificationService.eventForStatus(newStatus),
              'relatedReportId': reportId,
              'isRead': false,
              'createdAt': now,
            });
          }

          return newStatus;
        })
        .timeout(const Duration(seconds: 15));

    PushNotificationService.instance.notifyEventInBackground(
      event: PushNotificationService.eventForStatus(newStatus),
      reportId: reportId,
      // A rejected report document is deleted, so the worker cannot look
      // the citizen up from it; the admin caller passes the recipient.
      recipientUid: newStatus == 'Rejected' && rejectedCitizenId.isNotEmpty
          ? rejectedCitizenId
          : null,
    );
    return result;
  }

  /// Worker declines an assigned task: the report returns to 'Verified'
  /// (unassigned) so an admin can reassign it. The citizen's report is NOT
  /// rejected, and the decline reason is kept in history.
  Future<String> declineAssignedTask({
    required String reportId,
    required String workerUid,
    required String workerName,
    required String reason,
  }) async {
    final trimmedReason = reason.trim();
    if (trimmedReason.isEmpty) {
      throw const ReportStatusException(
        'Please write a reason for declining this task.',
      );
    }

    // Find this worker's assignment record(s) first so they can be marked
    // declined in the same transaction.
    final assignmentSnap = await _assignments
        .where('reportId', isEqualTo: reportId)
        .where('workerId', isEqualTo: workerUid)
        .get()
        .timeout(const Duration(seconds: 15));
    final assignmentRefs = assignmentSnap.docs
        .map((doc) => doc.reference)
        .toList();

    final result = await _db
        .runTransaction<String>((transaction) async {
          final reportRef = _reports.doc(reportId);
          final reportSnap = await transaction.get(reportRef);
          if (!reportSnap.exists) {
            throw const ReportStatusException(
              'This report could not be found. It may have been removed.',
            );
          }
          final report = reportSnap.data() as Map<String, dynamic>;
          final currentStatus = report['status']?.toString() ?? 'Reported';
          final assignedWorkerId =
              report['assignedWorkerId']?.toString().trim() ?? '';

          if (currentStatus != 'Assigned') {
            throw ReportStatusException(
              'This task is currently "$currentStatus", so it can no longer '
              'be declined.',
            );
          }
          if (assignedWorkerId != workerUid) {
            throw const ReportStatusException(
              'This task is not assigned to you, so you cannot decline it.',
            );
          }

          final now = FieldValue.serverTimestamp();
          transaction.update(reportRef, {
            'status': 'Verified',
            'assignedWorkerId': null,
            'assignedWorkerName': FieldValue.delete(),
            'declineReason': trimmedReason,
            'lastDeclinedBy': workerUid,
            'lastDeclinedAt': now,
            'updatedAt': now,
          });

          for (final ref in assignmentRefs) {
            transaction.update(ref, {
              'status': 'Declined',
              'declineReason': trimmedReason,
              'updatedAt': now,
            });
          }

          final historyRef = _reportHistory.doc();
          transaction.set(historyRef, {
            'historyId': historyRef.id,
            'reportId': reportId,
            'changedByUid': workerUid,
            'oldStatus': currentStatus,
            'newStatus': 'Verified',
            'note':
                'Task declined by $workerName. Reason: $trimmedReason. '
                'Returned to admin queue for reassignment.',
            'createdAt': now,
          });

          return 'Verified';
        })
        .timeout(const Duration(seconds: 15));

    PushNotificationService.instance.notifyEventInBackground(
      event: 'task_declined',
      reportId: reportId,
    );
    return result;
  }

  Future<void> createNotification({
    required String recipientUid,
    required String title,
    required String message,
    required String type,
    required String? relatedReportId,
  }) async {
    await _notifications.add({
      'notificationId': DateTime.now().millisecondsSinceEpoch.toString(),
      'recipientUid': recipientUid,
      'title': title,
      'message': message,
      'type': type,
      'relatedReportId': relatedReportId,
      'isRead': false,
      'createdAt': FieldValue.serverTimestamp(),
    });
  }

  // Assignments

  Stream<QuerySnapshot> getWorkersStream() {
    return _users.where('role', isEqualTo: 'Worker').snapshots();
  }

  /// The screen can filter the returned workers by department.
  Stream<QuerySnapshot> getWorkersByDepartment(String departmentId) {
    return getWorkersStream();
  }

  String _departmentNameFromId(String departmentId) {
    const map = <String, String>{
      'water': 'Water Supply',
      'gas': 'Gas',
      'electricity': 'Electricity',
      'sanitation': 'Sanitation',
      'roads': 'Roads',
    };

    return map[departmentId] ?? departmentId;
  }

  String _normalizeDepartment(String? value) {
    return (value ?? '').trim().toLowerCase();
  }

  bool _workerBelongsToDepartment(
    Map<String, dynamic> worker,
    String departmentId,
  ) {
    final departmentName = _departmentNameFromId(departmentId);

    final possibleValues = [
      worker['departmentId'],
      worker['department'],
      worker['departmentName'],
    ];

    final expectedId = _normalizeDepartment(departmentId);
    final expectedName = _normalizeDepartment(departmentName);

    return possibleValues.any((value) {
      final actual = _normalizeDepartment(value?.toString());

      return actual.isNotEmpty &&
          (actual == expectedId || actual == expectedName);
    });
  }

  /// Assigns a verified report to an approved worker.
  Future<String> assignWorkerToReport({
    required String reportId,
    required String workerId,
    required String departmentId,
    required String assignedByUid,
    required String assignedByName,
  }) async {
    if (reportId.trim().isEmpty ||
        workerId.trim().isEmpty ||
        departmentId.trim().isEmpty ||
        assignedByUid.trim().isEmpty) {
      throw ArgumentError('Assignment information is incomplete.');
    }

    final assignmentRef = _assignments.doc();
    final reportRef = _reports.doc(reportId);
    final workerRef = _users.doc(workerId);
    final historyRef = _reportHistory.doc();
    final workerNotificationRef = _notifications.doc();
    final adminNotificationRef = _notifications.doc();

    await _db
        .runTransaction((transaction) async {
          final reportSnap = await transaction.get(reportRef);
          final workerSnap = await transaction.get(workerRef);

          if (!reportSnap.exists) {
            throw Exception('Report not found.');
          }

          if (!workerSnap.exists) {
            throw Exception('Worker account not found.');
          }

          final report = reportSnap.data() as Map<String, dynamic>;
          final worker = workerSnap.data() as Map<String, dynamic>;

          final currentStatus = report['status']?.toString() ?? 'Reported';

          if (currentStatus != 'Verified') {
            throw Exception(
              'Only verified reports can be assigned to workers.',
            );
          }

          final alreadyAssigned = (report['assignedWorkerId']?.toString() ?? '')
              .trim();

          if (alreadyAssigned.isNotEmpty) {
            throw Exception('This report is already assigned.');
          }

          if (worker['role'] != 'Worker') {
            throw Exception('Selected account is not a worker.');
          }

          if (worker['workerApproved'] != true) {
            throw Exception('This worker is not approved yet.');
          }

          if (worker['isActive'] == false) {
            throw Exception('This worker account is inactive.');
          }

          if (!_workerBelongsToDepartment(worker, departmentId)) {
            throw Exception('Worker does not belong to the report department.');
          }

          final workerName = worker['name']?.toString() ?? 'Worker';
          final now = FieldValue.serverTimestamp();

          transaction.set(assignmentRef, {
            'assignmentId': assignmentRef.id,
            'reportId': reportId,
            'workerId': workerId,
            'workerName': workerName,
            'departmentId': departmentId,
            'assignedBy': assignedByUid,
            'assignedByName': assignedByName,
            'status': 'Assigned',
            'assignedAt': now,
            'updatedAt': now,
          });

          transaction.update(reportRef, {
            'assignedWorkerId': workerId,
            'assignedWorkerName': workerName,
            'status': 'Assigned',
            'updatedAt': now,
          });

          transaction.set(historyRef, {
            'historyId': historyRef.id,
            'reportId': reportId,
            'changedByUid': assignedByUid,
            'oldStatus': currentStatus,
            'newStatus': 'Assigned',
            'note': 'Assigned to $workerName',
            'createdAt': now,
          });

          transaction.set(workerNotificationRef, {
            'notificationId': workerNotificationRef.id,
            'recipientUid': workerId,
            'title': 'New Assignment',
            'message': 'You have been assigned report $reportId.',
            'type': 'worker_assigned',
            'relatedReportId': reportId,
            'isRead': false,
            'createdAt': now,
          });

          transaction.set(adminNotificationRef, {
            'notificationId': adminNotificationRef.id,
            'recipientUid': assignedByUid,
            'title': 'Assignment Created',
            'message': 'Report $reportId assigned to $workerName.',
            'type': 'assignment_created',
            'relatedReportId': reportId,
            'isRead': false,
            'createdAt': now,
          });
        })
        .timeout(const Duration(seconds: 15));

    PushNotificationService.instance.notifyEventInBackground(
      event: 'worker_assigned',
      reportId: reportId,
    );
    return assignmentRef.id;
  }

  /// Compatibility method for existing screens.
  Future<String> createAssignment({
    required String reportId,
    required String workerId,
    required String departmentId,
    required String assignedByUid,
    required String assignedByName,
  }) {
    return assignWorkerToReport(
      reportId: reportId,
      workerId: workerId,
      departmentId: departmentId,
      assignedByUid: assignedByUid,
      assignedByName: assignedByName,
    );
  }

  /// Compatibility method for existing screens.
  Future<void> syncAssignmentToReport({
    required String reportId,
    required String workerId,
    required String departmentId,
    required String assignedBy,
  }) async {
    final adminProfile = await getUserProfile(assignedBy);
    final adminName = adminProfile?['name']?.toString() ?? 'Admin';

    await assignWorkerToReport(
      reportId: reportId,
      workerId: workerId,
      departmentId: departmentId,
      assignedByUid: assignedBy,
      assignedByName: adminName,
    );
  }

  Stream<QuerySnapshot> getAssignmentsByWorker(String workerId) {
    return _assignments
        .where('workerId', isEqualTo: workerId)
        .orderBy('assignedAt')
        .snapshots();
  }

  Stream<QuerySnapshot> getAssignmentsByReport(String reportId) {
    return _assignments
        .where('reportId', isEqualTo: reportId)
        .orderBy('assignedAt')
        .snapshots();
  }

  // Notifications

  Stream<QuerySnapshot> getNotifications(
    String recipientUid, {
    int limit = 100,
  }) {
    // No orderBy here: avoids requiring a composite Firestore index.
    // The UI sorts newest-first on the client.
    return _notifications
        .where('recipientUid', isEqualTo: recipientUid)
        .limit(limit)
        .snapshots();
  }

  Future<void> markNotificationAsRead(String notificationId) {
    return _notifications.doc(notificationId).update({'isRead': true});
  }

  Future<void> markAllNotificationsAsRead(String recipientUid) async {
    // Only unread notifications need updating; already-read ones are
    // left untouched so this stays fast as history grows.
    final snapshot = await _notifications
        .where('recipientUid', isEqualTo: recipientUid)
        .where('isRead', isEqualTo: false)
        .get();

    final batch = _db.batch();

    for (final doc in snapshot.docs) {
      batch.update(doc.reference, {'isRead': true});
    }

    await batch.commit();
  }

  // Report History

  Future<String> createHistoryEntry({
    required String reportId,
    required String changedByUid,
    required String oldStatus,
    required String newStatus,
    required String note,
  }) async {
    final historyRef = _reportHistory.doc();

    await historyRef.set({
      'historyId': historyRef.id,
      'reportId': reportId,
      'changedByUid': changedByUid,
      'oldStatus': oldStatus,
      'newStatus': newStatus,
      'note': note,
      'createdAt': FieldValue.serverTimestamp(),
    });

    return historyRef.id;
  }

  Stream<QuerySnapshot> getHistoryByReport(String reportId) {
    return _reportHistory.where('reportId', isEqualTo: reportId).snapshots();
  }

  // Authentication and registration

  Future<UserCredential?> registerUser({
    required String email,
    required String password,
    required String name,
    required String role,
    String? department,
  }) async {
    if (role != 'Citizen' && role != 'Worker') {
      throw ArgumentError('Signup only allows Citizen and Worker roles.');
    }

    final userCredential = await _auth.createUserWithEmailAndPassword(
      email: email,
      password: password,
    );

    final uid = userCredential.user!.uid;

    await createUserProfile(
      uid: uid,
      name: name,
      email: email,
      role: role,
      department: department,
      departmentName: role == 'Worker' && department != null
          ? _departmentNameFromId(department)
          : null,
      workerApproved: role == 'Worker' ? false : null,
      emailVerified: userCredential.user?.emailVerified ?? false,
    );

    return userCredential;
  }

  // Department mapping

  String categoryToDepartmentId(String category) {
    const map = <String, String>{
      'Water': 'water',
      'Water Supply': 'water',
      'Electricity': 'electricity',
      'Sanitation': 'sanitation',
      'Roads & Infrastructure': 'roads',
      'Roads': 'roads',
      'Gas': 'gas',
      'Drainage': 'water',
      'Streetlights': 'electricity',
      'Public Safety': 'roads',
      'Other': 'water',
    };

    return map[category] ?? 'water';
  }
}
