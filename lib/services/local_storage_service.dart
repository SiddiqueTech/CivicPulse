import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import '../models/local_issue_report.dart';
import '../models/report_history_entry.dart';
import '../models/worker.dart';

/// Persists CivicPulse demo data locally using SharedPreferences.
///
/// This is a lightweight local key-value store suitable for demonstration
/// purposes. No external database or cloud service is used.
///
/// The following data is persisted:
/// - Registered user accounts (demo + newly registered)
/// - Worker records (including approval/rejection status)
/// - Citizen reports (without photo bytes — photos are session-only)
/// - Report status history entries
///
/// Photos (Uint8List) are intentionally not persisted to SharedPreferences
/// because they are binary and bulky. They remain available for the current
/// app session only.
class LocalStorageService {
  LocalStorageService._();
  static final LocalStorageService instance = LocalStorageService._();

  static const String _keyAccounts = 'civic_pulse_accounts';
  static const String _keyWorkers = 'civic_pulse_workers';
  static const String _keyReports = 'civic_pulse_reports';
  static const String _keyPendingWorkers = 'civic_pulse_pending_workers';
  static const String _keyOnboardingCompleted =
      'civic_pulse_onboarding_completed';
  static const String _keyWelcomeSeen = 'civic_pulse_welcome_seen';

  SharedPreferences? _prefs;

  /// Initialize SharedPreferences. Safe to call multiple times.
  Future<void> init() async {
    _prefs = await SharedPreferences.getInstance();
  }

  /// Returns the SharedPreferences instance, or null if not initialized.
  /// Persistence methods are no-ops when null (e.g., in tests).
  SharedPreferences? get _p => _prefs;

  // -----------------------------------------------------------------------
  // Accounts
  // -----------------------------------------------------------------------

  /// Save the full list of accounts (demo + registered) to persistence.
  Future<void> saveAccounts(List<Map<String, dynamic>> accounts) async {
    final prefs = _p;
    if (prefs == null) return;
    await prefs.setString(_keyAccounts, jsonEncode(accounts));
  }

  /// Load all accounts from persistence. Returns empty list if none stored.
  List<Map<String, dynamic>> loadAccounts() {
    final prefs = _p;
    if (prefs == null) return <Map<String, dynamic>>[];
    final raw = prefs.getString(_keyAccounts);
    if (raw == null || raw.isEmpty) return <Map<String, dynamic>>[];
    final List<dynamic> decoded = jsonDecode(raw) as List<dynamic>;
    return decoded.cast<Map<String, dynamic>>();
  }

  // -----------------------------------------------------------------------
  // Workers
  // -----------------------------------------------------------------------

  /// Save the full list of workers to persistence.
  Future<void> saveWorkers(List<Map<String, dynamic>> workers) async {
    final prefs = _p;
    if (prefs == null) return;
    await prefs.setString(_keyWorkers, jsonEncode(workers));
  }

  /// Load all workers from persistence. Returns empty list if none stored.
  List<Map<String, dynamic>> loadWorkers() {
    final prefs = _p;
    if (prefs == null) return <Map<String, dynamic>>[];
    final raw = prefs.getString(_keyWorkers);
    if (raw == null || raw.isEmpty) return <Map<String, dynamic>>[];
    final List<dynamic> decoded = jsonDecode(raw) as List<dynamic>;
    return decoded.cast<Map<String, dynamic>>();
  }

  // -----------------------------------------------------------------------
  // Reports
  // -----------------------------------------------------------------------

  /// Save reports to persistence (photo bytes excluded).
  Future<void> saveReports(List<Map<String, dynamic>> reports) async {
    final prefs = _p;
    if (prefs == null) return;
    await prefs.setString(_keyReports, jsonEncode(reports));
  }

  /// Load reports from persistence. Returns empty list if none stored.
  List<Map<String, dynamic>> loadReports() {
    final prefs = _p;
    if (prefs == null) return <Map<String, dynamic>>[];
    final raw = prefs.getString(_keyReports);
    if (raw == null || raw.isEmpty) return <Map<String, dynamic>>[];
    final List<dynamic> decoded = jsonDecode(raw) as List<dynamic>;
    return decoded.cast<Map<String, dynamic>>();
  }

  // -----------------------------------------------------------------------
  // Pending worker registrations
  // -----------------------------------------------------------------------

  /// Save pending worker registrations to persistence.
  Future<void> savePendingWorkers(List<Map<String, dynamic>> pending) async {
    final prefs = _p;
    if (prefs == null) return;
    await prefs.setString(_keyPendingWorkers, jsonEncode(pending));
  }

  /// Load pending worker registrations from persistence.
  List<Map<String, dynamic>> loadPendingWorkers() {
    final prefs = _p;
    if (prefs == null) return <Map<String, dynamic>>[];
    final raw = prefs.getString(_keyPendingWorkers);
    if (raw == null || raw.isEmpty) return <Map<String, dynamic>>[];
    final List<dynamic> decoded = jsonDecode(raw) as List<dynamic>;
    return decoded.cast<Map<String, dynamic>>();
  }

  // -----------------------------------------------------------------------
  // Onboarding
  // -----------------------------------------------------------------------

  /// Whether the first-launch onboarding carousel has already been completed.
  ///
  /// Defaults to `false`, so a fresh install (or cleared app data) always
  /// plays Splash -> Onboarding 1 -> 2 -> 3 -> Login exactly once, while a
  /// returning user skips straight to Login.
  bool get hasCompletedOnboarding =>
      _prefs?.getBool(_keyOnboardingCompleted) ?? false;

  /// Persist that onboarding finished so returning users do not see it again.
  Future<void> markOnboardingCompleted() async {
    final prefs = _p;
    if (prefs == null) return;
    await prefs.setBool(_keyOnboardingCompleted, true);
  }

  /// Whether the first-launch welcome screen has already been seen.
  ///
  /// Set when the user taps Get Started, so killing the app during
  /// onboarding does not replay the welcome screen.
  bool get hasSeenWelcome => _prefs?.getBool(_keyWelcomeSeen) ?? false;

  /// Persist that the welcome screen was seen.
  Future<void> markWelcomeSeen() async {
    final prefs = _p;
    if (prefs == null) return;
    await prefs.setBool(_keyWelcomeSeen, true);
  }

  // -----------------------------------------------------------------------
  // Serialization helpers
  // -----------------------------------------------------------------------

  /// Serialize a [Worker] to a JSON-compatible map.
  static Map<String, dynamic> workerToJson(Worker w) => <String, dynamic>{
    'id': w.id,
    'name': w.name,
    'email': w.email,
    'department': w.department,
    'status': w.status,
    'assignedTaskCount': w.assignedTaskCount,
    'completedTaskCount': w.completedTaskCount,
    'phone': w.phone,
  };

  /// Deserialize a [Worker] from a JSON-compatible map.
  static Worker workerFromJson(Map<String, dynamic> json) => Worker(
    id: json['id'] as String,
    name: json['name'] as String,
    email: json['email'] as String,
    department: json['department'] as String? ?? '',
    status: json['status'] as String? ?? 'pending',
    assignedTaskCount: json['assignedTaskCount'] as int? ?? 0,
    completedTaskCount: json['completedTaskCount'] as int? ?? 0,
    phone: json['phone'] as String?,
  );

  /// Serialize a [ReportHistoryEntry] to a JSON-compatible map.
  static Map<String, dynamic> historyEntryToJson(ReportHistoryEntry e) =>
      <String, dynamic>{
        'action': e.action,
        'timestamp': e.timestamp.toIso8601String(),
        'actor': e.actor,
        'details': e.details,
        'reportId': e.reportId,
      };

  /// Deserialize a [ReportHistoryEntry] from a JSON-compatible map.
  static ReportHistoryEntry historyEntryFromJson(Map<String, dynamic> json) =>
      ReportHistoryEntry(
        action: json['action'] as String,
        timestamp: DateTime.parse(json['timestamp'] as String),
        actor: json['actor'] as String?,
        details: json['details'] as String?,
        reportId: json['reportId'] as String?,
      );

  /// Serialize a [LocalIssueReport] to a JSON-compatible map (without photos).
  static Map<String, dynamic> reportToJson(LocalIssueReport r) =>
      <String, dynamic>{
        'id': r.id,
        'category': r.category,
        'description': r.description,
        'address': r.address,
        'createdAt': r.createdAt.toIso8601String(),
        'status': r.status,
        'assignedTo': r.assignedTo,
        'assignedWorkerName': r.assignedWorkerName,
        'department': r.department,
        'priority': r.priority,
        'completionNote': r.completionNote,
        'completedAt': r.completedAt?.toIso8601String(),
        'verifiedBy': r.verifiedBy,
        'verifiedAt': r.verifiedAt?.toIso8601String(),
        'rejectionReason': r.rejectionReason,
        'citizenName': r.citizenName,
        'citizenEmail': r.citizenEmail,
        'citizenId': r.citizenId,
        'history': r.history.map(historyEntryToJson).toList(),
      };

  /// Deserialize a [LocalIssueReport] from a JSON-compatible map (without photos).
  static LocalIssueReport reportFromJson(Map<String, dynamic> json) =>
      LocalIssueReport(
        id: json['id'] as String,
        category: json['category'] as String,
        description: json['description'] as String,
        address: json['address'] as String,
        createdAt: DateTime.parse(json['createdAt'] as String),
        status: json['status'] as String,
        assignedTo: json['assignedTo'] as String?,
        assignedWorkerName: json['assignedWorkerName'] as String?,
        department: json['department'] as String?,
        priority: json['priority'] as String?,
        completionNote: json['completionNote'] as String?,
        completedAt: json['completedAt'] != null
            ? DateTime.parse(json['completedAt'] as String)
            : null,
        verifiedBy: json['verifiedBy'] as String?,
        verifiedAt: json['verifiedAt'] != null
            ? DateTime.parse(json['verifiedAt'] as String)
            : null,
        rejectionReason: json['rejectionReason'] as String?,
        citizenName: json['citizenName'] as String?,
        citizenEmail: json['citizenEmail'] as String?,
        citizenId: json['citizenId'] as String?,
        history:
            (json['history'] as List<dynamic>?)
                ?.map((e) => historyEntryFromJson(e as Map<String, dynamic>))
                .toList() ??
            [],
      );
}
