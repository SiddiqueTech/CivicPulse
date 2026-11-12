import 'dart:typed_data';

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
    List<ReportHistoryEntry>? history,
  }) : history = history ?? const [];

  final String id;
  final String category;
  final String description;
  final String address;
  final DateTime createdAt;

  /// Current lifecycle status: Reported, Verified, Assigned, Accepted,
  /// In progress, Submitted for verification, Resolved, Rejected.
  String status;

  /// Id or name of the assigned worker (legacy field, kept for compatibility).
  String? assignedTo;

  /// Display name of the assigned worker.
  String? assignedWorkerName;

  /// Department responsible for this incident (Water, Electricity, etc.).
  String? department;

  /// Priority level if set (Low, Medium, High, Critical).
  String? priority;

  /// Worker's completion note (set when submitting for verification).
  String? completionNote;

  /// Photo taken before work started (worker evidence).
  Uint8List? beforePhotoBytes;

  /// Photo taken after work completed (worker evidence).
  Uint8List? afterPhotoBytes;

  /// Citizen-submitted photo from the original report.
  Uint8List? photoBytes;

  /// When the worker marked the work as completed.
  DateTime? completedAt;

  /// Admin who verified/rejected the report or completion.
  String? verifiedBy;

  /// When verification happened.
  DateTime? verifiedAt;

  /// Reason for rejection (if the report or completion was rejected).
  String? rejectionReason;

  /// Audit trail of status and assignment changes.
  final List<ReportHistoryEntry> history;

  factory LocalIssueReport.fromDraft(String id, IssueReportDraft draft) =>
      LocalIssueReport(
        id: id,
        category: draft.category,
        description: draft.description,
        address: draft.address,
        createdAt: DateTime.now(),
        photoBytes: draft.photoBytes,
        history: [
          ReportHistoryEntry(
            action: 'Reported by citizen',
            timestamp: DateTime.now(),
            actor: 'Citizen',
            details: 'Issue submitted via CivicPulse app',
          ),
        ],
      );

  /// Adds an entry to the audit trail and notifies listeners via the store.
  void addHistoryEntry(ReportHistoryEntry entry) {
    history.add(ReportHistoryEntry(
      action: entry.action,
      timestamp: entry.timestamp,
      actor: entry.actor,
      details: entry.details,
      reportId: id,
    ));
  }

  @override
  String toString() => 'LocalIssueReport($id, $category, $status)';
}
