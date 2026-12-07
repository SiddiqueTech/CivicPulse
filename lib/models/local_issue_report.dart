import 'dart:typed_data';

import 'package:cloud_firestore/cloud_firestore.dart';

import 'issue_report_draft.dart';
import 'report_history_entry.dart';

class LocalIssueReport {
  LocalIssueReport({
    required this.id,
    required this.category,
    required this.description,
    required this.address,
    required this.createdAt,
    this.status = 'Reported',
    this.assignedTo,
    this.assignedWorkerName,
    this.department,
    this.priority,
    this.completionNote,
    this.beforePhotoBytes,
    this.afterPhotoBytes,
    this.photoBytes,
    this.completedAt,
    this.verifiedBy,
    this.verifiedAt,
    this.rejectionReason,
    this.citizenName,
    this.citizenEmail,
    this.citizenId,
    List<ReportHistoryEntry>? history,
  }) : history = history ?? <ReportHistoryEntry>[];

  /// Current lifecycle status.
  String status;

  String? citizenName;
  String? citizenEmail;
  String? citizenId;
  String? assignedTo;
  String? assignedWorkerName;
  String? department;
  String? priority;
  String? completionNote;

  Uint8List? beforePhotoBytes;
  Uint8List? afterPhotoBytes;
  Uint8List? photoBytes;

  DateTime? completedAt;
  String? verifiedBy;
  DateTime? verifiedAt;
  String? rejectionReason;

  final List<ReportHistoryEntry> history;

  final String id;
  final String category;
  final String description;
  final String address;
  final DateTime createdAt;

  factory LocalIssueReport.fromDraft(
      String id,
      IssueReportDraft draft, {
        String? citizenName,
        String? citizenEmail,
        String? citizenId,
      }) {
    final now = DateTime.now();

    return LocalIssueReport(
      id: id,
      category: draft.category,
      description: draft.description,
      address: draft.address,
      createdAt: now,
      photoBytes: draft.photoBytes,
      citizenName: citizenName,
      citizenEmail: citizenEmail,
      citizenId: citizenId,
      history: [
        ReportHistoryEntry(
          action: 'Reported by citizen',
          timestamp: now,
          actor: citizenName ?? 'Citizen',
          details: 'Issue submitted via CivicPulse app',
        ),
      ],
    );
  }

  /// Creates a LocalIssueReport from a Firestore document.
  ///
  /// Reads fields from doc.data() so missing optional fields
  /// do not throw a DocumentSnapshot field exception.
  factory LocalIssueReport.fromFirestore(
      QueryDocumentSnapshot<Object?> doc, {
        required String citizenId,
      }) {
    final rawData = doc.data();

    final data = rawData is Map<String, dynamic>
        ? rawData
        : <String, dynamic>{};

    final rawLocation = data['location'];

    final location = rawLocation is Map
        ? rawLocation
        : const <dynamic, dynamic>{};

    return LocalIssueReport(
      id: doc.id,
      category: _stringValue(data['category']) ?? '',
      description: _stringValue(data['description']) ?? '',
      address: _stringValue(location['address']) ?? '',
      createdAt: _parseTimestamp(data['createdAt']),
      status: _stringValue(data['status']) ?? 'Reported',
      assignedTo: data['assignedWorkerId']?.toString(),
      assignedWorkerName:
      _stringValue(data['assignedWorkerName']),
      department: _stringValue(data['departmentId']),
      citizenName: _stringValue(data['citizenName']),
      citizenEmail: _stringValue(data['citizenEmail']),
      citizenId: citizenId,
      completionNote: _stringValue(data['completionNote']),
      priority: _stringValue(data['priority']),
      verifiedBy: _stringValue(data['verifiedBy']),
      verifiedAt: _parseOptionalTimestamp(data['verifiedAt']),
      rejectionReason: _stringValue(data['rejectionReason']),
      history: _parseHistory(data['history']),
    );
  }

  /// Adds an entry to the audit trail.
  void addHistoryEntry(ReportHistoryEntry entry) {
    history.add(
      ReportHistoryEntry(
        action: entry.action,
        timestamp: entry.timestamp,
        actor: entry.actor,
        details: entry.details,
        reportId: id,
      ),
    );
  }

  @override
  String toString() => 'LocalIssueReport($id, $category, $status)';

  static String? _stringValue(dynamic value) {
    if (value is String) return value;
    return null;
  }

  static DateTime _parseTimestamp(dynamic value) {
    return _parseOptionalTimestamp(value) ?? DateTime.now();
  }

  static DateTime? _parseOptionalTimestamp(dynamic value) {
    if (value is DateTime) return value;

    if (value is Timestamp) {
      return value.toDate();
    }

    if (value is int) {
      return DateTime.fromMillisecondsSinceEpoch(value);
    }

    if (value is double) {
      return DateTime.fromMillisecondsSinceEpoch(value.toInt());
    }

    return null;
  }

  static List<ReportHistoryEntry> _parseHistory(dynamic value) {
    if (value is! List) {
      return <ReportHistoryEntry>[];
    }

    final parsedEntries = <ReportHistoryEntry>[];

    for (final entry in value) {
      if (entry is! Map) continue;

      try {
        parsedEntries.add(
          ReportHistoryEntry(
            action: _stringValue(entry['action']) ?? '',
            timestamp: _parseTimestamp(entry['timestamp']),
            actor: _stringValue(entry['actor']),
            details: _stringValue(entry['details']),
            reportId: _stringValue(entry['reportId']),
          ),
        );
      } catch (error) {
        // Ignore an invalid history entry.
      }
    }

    return parsedEntries;
  }
}