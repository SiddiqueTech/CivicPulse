
/// A single entry in an incident's audit / history trail.
///
/// Each entry records what changed, when, who did it, and optional details.
/// This is a local demo store; a real backend would persist these records.
class ReportHistoryEntry {
  const ReportHistoryEntry({
    required this.action,
    required this.timestamp,
    this.actor,
    this.details,
    this.reportId,
  });

  /// Human-readable action, e.g. 'Verified', 'Assigned to worker', 'Completed'.
  final String action;

  /// When the action occurred.
  final DateTime timestamp;

  /// Name or id of the user who performed the action (if known).
  final String? actor;

  /// Additional details about the action (optional).
  final String? details;

  /// The report this entry belongs to (set when added to a report).
  final String? reportId;

  String get shortTimestamp =>
      '${timestamp.hour.toString().padLeft(2, '0')}:${timestamp.minute.toString().padLeft(2, '0')}';

  String get dateOnly =>
      '${timestamp.year}-${timestamp.month.toString().padLeft(2, '0')}-${timestamp.day.toString().padLeft(2, '0')}';
}
