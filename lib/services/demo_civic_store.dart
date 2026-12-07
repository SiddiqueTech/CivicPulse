import 'package:flutter/foundation.dart';

import '../models/issue_report_draft.dart';
import '../models/local_issue_report.dart';
import '../models/report_history_entry.dart';
import '../models/worker.dart';
import 'local_storage_service.dart';

/// In-memory project demo data with local persistence.
///
/// Replace with an authenticated repository/API before using this app for
/// real civic reports or operational decisions.
///
/// All mutation methods notify listeners so screens using [AnimatedBuilder]
/// rebuild automatically. Data is persisted to SharedPreferences via
/// [LocalStorageService] so it survives app restarts.
class DemoCivicStore extends ChangeNotifier {
  DemoCivicStore._();
  static final DemoCivicStore instance = DemoCivicStore._();

  final LocalStorageService _storage = LocalStorageService.instance;

  final List<LocalIssueReport> reports = [];
  final List<Worker> workers = [];
  int _nextId = 1043;

  /// Pending worker registrations awaiting Admin approval.
  final List<Worker> pendingWorkers = [];

  /// Default issue categories kept in sync with the Citizen category screen.
  static const List<String> defaultCategories = <String>[
    'Water',
    'Electricity',
    'Sanitation',
    'Roads & Infrastructure',
    'Gas',
    'Drainage',
    'Streetlights',
    'Public Safety',
  ];

  final List<String> _categories = List<String>.from(defaultCategories);

  /// Read-only view of supported categories/departments.
  List<String> get categories => List.unmodifiable(_categories);

  /// Initialize the store: load persisted data, then seed demo data if empty.
  Future<void> initialize() async {
    await _loadFromPersistence();
    _ensureDemoData();
    notifyListeners();
  }

  /// Load all persisted data from SharedPreferences.
  Future<void> _loadFromPersistence() async {
    // Load workers
    final workerMaps = _storage.loadWorkers();
    workers
      ..clear
      ..addAll(workerMaps.map(LocalStorageService.workerFromJson));

    // Load pending workers
    final pendingMaps = _storage.loadPendingWorkers();
    pendingWorkers
      ..clear
      ..addAll(pendingMaps.map(LocalStorageService.workerFromJson));

    // Load reports
    final reportMaps = _storage.loadReports();
    reports
      ..clear
      ..addAll(reportMaps.map(LocalStorageService.reportFromJson));

    // Recalculate next ID based on loaded reports
    if (reports.isNotEmpty) {
      _nextId =
          reports
              .map((r) => int.tryParse(r.id.split('-').last) ?? 0)
              .reduce((a, b) => a > b ? a : b) +
          1;
    }
  }

  /// Persist workers, pending workers, and reports to SharedPreferences.
  Future<void> _persist() async {
    await _storage.saveWorkers(
      workers.map(LocalStorageService.workerToJson).toList(),
    );
    await _storage.savePendingWorkers(
      pendingWorkers.map(LocalStorageService.workerToJson).toList(),
    );
    await _storage.saveReports(
      reports.map(LocalStorageService.reportToJson).toList(),
    );
  }

  /// Seed demo workers and sample reports so all dashboards are populated.
  /// Only seeds when the store is empty (no persisted data).
  void _ensureDemoData() {
    if (workers.isEmpty && pendingWorkers.isEmpty) {
      workers.add(
        Worker(
          id: 'W-001',
          name: 'Saifullah',
          email: 'saifullah.worker@civicpulse.demo',
          department: 'Water Supply',
          status: 'approved',
          assignedTaskCount: 0,
          completedTaskCount: 0,
          phone: '+91 00000 00001',
        ),
      );
      workers.add(
        Worker(
          id: 'W-002',
          name: 'Junaid',
          email: 'junaid.worker@civicpulse.demo',
          department: 'Electricity',
          status: 'approved',
          assignedTaskCount: 0,
          completedTaskCount: 0,
          phone: '+91 00000 00002',
        ),
      );
      workers.add(
        Worker(
          id: 'W-003',
          name: 'Saeed',
          email: 'saeed.worker@civicpulse.demo',
          department: 'Sanitation',
          status: 'approved',
          assignedTaskCount: 0,
          completedTaskCount: 0,
          phone: '+91 00000 00003',
        ),
      );
      workers.add(
        Worker(
          id: 'W-004',
          name: 'Hasnain Shafique',
          email: 'hasnain.worker@civicpulse.demo',
          department: 'Road Maintenance',
          status: 'approved',
          assignedTaskCount: 0,
          completedTaskCount: 0,
          phone: '+91 00000 00004',
        ),
      );
    }

    if (reports.isEmpty) {
      final now = DateTime.now();
      reports.add(
        LocalIssueReport(
          id: 'CP-2026-1001',
          category: 'Water',
          description:
              'Water leakage near the main market area, flooding the street.',
          address: 'Main Market, Sahiwal, Punjab',
          createdAt: now.subtract(const Duration(days: 5)),
          status: 'Verified',
          department: 'Water Supply',
          assignedTo: 'Saifullah',
          assignedWorkerName: 'Saifullah',
          citizenName: 'Ali Raza',
          citizenEmail: 'ali.citizen@civicpulse.demo',
          citizenId: 'C-001',
          priority: 'High',
          history: [
            ReportHistoryEntry(
              action: 'Reported by citizen',
              timestamp: now.subtract(const Duration(days: 5)),
              actor: 'Ali Raza',
              details: 'Issue submitted via CivicPulse app',
            ),
            ReportHistoryEntry(
              action: 'Verified',
              timestamp: now.subtract(const Duration(days: 4)),
              actor: 'Admin',
              details: 'Admin verified the incident',
            ),
            ReportHistoryEntry(
              action: 'Assigned to worker',
              timestamp: now.subtract(const Duration(days: 3)),
              actor: 'Admin',
              details: 'Assigned to Saifullah (Water Supply)',
            ),
          ],
        ),
      );
      reports.add(
        LocalIssueReport(
          id: 'CP-2026-1002',
          category: 'Electricity',
          description:
              'Electricity outage in the residential block for over 6 hours.',
          address: 'Green Avenue, Sahiwal, Punjab',
          createdAt: now.subtract(const Duration(days: 4)),
          status: 'Assigned',
          department: 'Electricity',
          assignedTo: 'Junaid',
          assignedWorkerName: 'Junaid',
          citizenName: 'Ahmed Khan',
          citizenEmail: 'ahmed.citizen@civicpulse.demo',
          citizenId: 'C-002',
          priority: 'Critical',
          history: [
            ReportHistoryEntry(
              action: 'Reported by citizen',
              timestamp: now.subtract(const Duration(days: 4)),
              actor: 'Ahmed Khan',
              details: 'Issue submitted via CivicPulse app',
            ),
            ReportHistoryEntry(
              action: 'Verified',
              timestamp: now.subtract(const Duration(days: 3)),
              actor: 'Admin',
              details: 'Admin verified the incident',
            ),
            ReportHistoryEntry(
              action: 'Assigned to worker',
              timestamp: now.subtract(const Duration(days: 2)),
              actor: 'Admin',
              details: 'Assigned to Junaid (Electricity)',
            ),
          ],
        ),
      );
      reports.add(
        LocalIssueReport(
          id: 'CP-2026-1003',
          category: 'Sanitation',
          description:
              'Garbage collection not done for a week near the school.',
          address: 'Government School Road, Sahiwal, Punjab',
          createdAt: now.subtract(const Duration(days: 3)),
          status: 'Reported',
          department: 'Sanitation',
          citizenName: 'Hamza Malik',
          citizenEmail: 'hamza.citizen@civicpulse.demo',
          citizenId: 'C-003',
          priority: 'Medium',
          history: [
            ReportHistoryEntry(
              action: 'Reported by citizen',
              timestamp: now.subtract(const Duration(days: 3)),
              actor: 'Hamza Malik',
              details: 'Issue submitted via CivicPulse app',
            ),
          ],
        ),
      );
      reports.add(
        LocalIssueReport(
          id: 'CP-2026-1004',
          category: 'Streetlights',
          description:
              'Damaged streetlights on the main road, not working at night.',
          address: 'Main Road, Sahiwal, Punjab',
          createdAt: now.subtract(const Duration(days: 2)),
          status: 'Verified',
          department: 'Electricity',
          assignedTo: 'Junaid',
          assignedWorkerName: 'Junaid',
          citizenName: 'Usman Tariq',
          citizenEmail: 'usman.citizen@civicpulse.demo',
          citizenId: 'C-004',
          priority: 'Medium',
          history: [
            ReportHistoryEntry(
              action: 'Reported by citizen',
              timestamp: now.subtract(const Duration(days: 2)),
              actor: 'Usman Tariq',
              details: 'Issue submitted via CivicPulse app',
            ),
            ReportHistoryEntry(
              action: 'Verified',
              timestamp: now.subtract(const Duration(days: 1)),
              actor: 'Admin',
              details: 'Admin verified the incident',
            ),
            ReportHistoryEntry(
              action: 'Assigned to worker',
              timestamp: now.subtract(const Duration(hours: 12)),
              actor: 'Admin',
              details: 'Assigned to Junaid (Electricity)',
            ),
          ],
        ),
      );
      reports.add(
        LocalIssueReport(
          id: 'CP-2026-1005',
          category: 'Roads & Infrastructure',
          description: 'Large pothole on the highway causing traffic issues.',
          address: 'Highway Road, Sahiwal, Punjab',
          createdAt: now.subtract(const Duration(days: 1)),
          status: 'Reported',
          department: 'Road Maintenance',
          citizenName: 'Ayesha Noor',
          citizenEmail: 'ayesha.citizen@civicpulse.demo',
          citizenId: 'C-005',
          priority: 'High',
          history: [
            ReportHistoryEntry(
              action: 'Reported by citizen',
              timestamp: now.subtract(const Duration(days: 1)),
              actor: 'Ayesha Noor',
              details: 'Issue submitted via CivicPulse app',
            ),
          ],
        ),
      );
      reports.add(
        LocalIssueReport(
          id: 'CP-2026-1006',
          category: 'Drainage',
          description:
              'Blocked drainage causing water accumulation after rain.',
          address: 'Old City, Sahiwal, Punjab',
          createdAt: now.subtract(const Duration(hours: 12)),
          status: 'Submitted for verification',
          department: 'Water Supply',
          assignedTo: 'Saifullah',
          assignedWorkerName: 'Saifullah',
          citizenName: 'Fatima Zahra',
          citizenEmail: 'fatima.citizen@civicpulse.demo',
          citizenId: 'C-006',
          completionNote: 'Drainage cleared and water flow restored.',
          completedAt: now.subtract(const Duration(hours: 2)),
          beforePhotoBytes: null,
          afterPhotoBytes: null,
          history: [
            ReportHistoryEntry(
              action: 'Reported by citizen',
              timestamp: now.subtract(const Duration(hours: 12)),
              actor: 'Fatima Zahra',
              details: 'Issue submitted via CivicPulse app',
            ),
            ReportHistoryEntry(
              action: 'Verified',
              timestamp: now.subtract(const Duration(hours: 10)),
              actor: 'Admin',
              details: 'Admin verified the incident',
            ),
            ReportHistoryEntry(
              action: 'Assigned to worker',
              timestamp: now.subtract(const Duration(hours: 8)),
              actor: 'Admin',
              details: 'Assigned to Saifullah (Water Supply)',
            ),
            ReportHistoryEntry(
              action: 'Accepted',
              timestamp: now.subtract(const Duration(hours: 6)),
              actor: 'Saifullah',
              details: 'Task accepted by worker',
            ),
            ReportHistoryEntry(
              action: 'Status changed to In progress',
              timestamp: now.subtract(const Duration(hours: 4)),
              actor: 'Saifullah',
              details: 'Worker updated status to In progress',
            ),
            ReportHistoryEntry(
              action: 'Completion evidence submitted',
              timestamp: now.subtract(const Duration(hours: 2)),
              actor: 'Saifullah',
              details: 'Before/after photos and completion note recorded',
            ),
            ReportHistoryEntry(
              action: 'Status changed to Submitted for verification',
              timestamp: now.subtract(const Duration(hours: 2)),
              actor: 'Saifullah',
              details: 'Worker submitted completed work for admin verification',
            ),
          ],
        ),
      );
      reports.add(
        LocalIssueReport(
          id: 'CP-2026-1007',
          category: 'Water',
          description: 'Broken water pipeline leaking near the park.',
          address: 'Central Park, Sahiwal, Punjab',
          createdAt: now.subtract(const Duration(hours: 6)),
          status: 'Resolved',
          department: 'Water Supply',
          assignedTo: 'Saifullah',
          assignedWorkerName: 'Saifullah',
          citizenName: 'Ali Raza',
          citizenEmail: 'ali.citizen@civicpulse.demo',
          citizenId: 'C-001',
          completionNote: 'Pipeline replaced and leakage stopped.',
          completedAt: now.subtract(const Duration(hours: 3)),
          verifiedBy: 'Admin',
          verifiedAt: now.subtract(const Duration(hours: 1)),
          history: [
            ReportHistoryEntry(
              action: 'Reported by citizen',
              timestamp: now.subtract(const Duration(hours: 6)),
              actor: 'Ali Raza',
              details: 'Issue submitted via CivicPulse app',
            ),
            ReportHistoryEntry(
              action: 'Verified',
              timestamp: now.subtract(const Duration(hours: 5)),
              actor: 'Admin',
              details: 'Admin verified the incident',
            ),
            ReportHistoryEntry(
              action: 'Assigned to worker',
              timestamp: now.subtract(const Duration(hours: 4)),
              actor: 'Admin',
              details: 'Assigned to Saifullah (Water Supply)',
            ),
            ReportHistoryEntry(
              action: 'Accepted',
              timestamp: now.subtract(const Duration(hours: 3)),
              actor: 'Saifullah',
              details: 'Task accepted by worker',
            ),
            ReportHistoryEntry(
              action: 'Status changed to In progress',
              timestamp: now.subtract(const Duration(hours: 2)),
              actor: 'Saifullah',
              details: 'Worker updated status to In progress',
            ),
            ReportHistoryEntry(
              action: 'Completion evidence submitted',
              timestamp: now.subtract(const Duration(hours: 1)),
              actor: 'Saifullah',
              details: 'Before/after photos and completion note recorded',
            ),
            ReportHistoryEntry(
              action: 'Status changed to Submitted for verification',
              timestamp: now.subtract(const Duration(hours: 1)),
              actor: 'Saifullah',
              details: 'Worker submitted completed work for admin verification',
            ),
            ReportHistoryEntry(
              action: 'Resolved',
              timestamp: now.subtract(const Duration(minutes: 30)),
              actor: 'Admin',
              details: 'Admin approved completed work',
            ),
          ],
        ),
      );
      reports.add(
        LocalIssueReport(
          id: 'CP-2026-1008',
          category: 'Garbage',
          description:
              'Garbage piled up near the bus stand, creating a health hazard.',
          address: 'Bus Stand, Sahiwal, Punjab',
          createdAt: now.subtract(const Duration(hours: 3)),
          status: 'Reported',
          department: 'Sanitation',
          citizenName: 'Hamza Malik',
          citizenEmail: 'hamza.citizen@civicpulse.demo',
          citizenId: 'C-003',
          priority: 'Medium',
          history: [
            ReportHistoryEntry(
              action: 'Reported by citizen',
              timestamp: now.subtract(const Duration(hours: 3)),
              actor: 'Hamza Malik',
              details: 'Issue submitted via CivicPulse app',
            ),
          ],
        ),
      );
    }
    _persist();
  }

  // -----------------------------------------------------------------------
  // Citizen report submission (existing, unchanged behaviour)
  // -----------------------------------------------------------------------

  LocalIssueReport submitReport(
    IssueReportDraft draft, {
    String? citizenName,
    String? citizenEmail,
    String? citizenId,
  }) {
    final report = LocalIssueReport.fromDraft(
      'CP-${DateTime.now().year}-${_nextId++}',
      draft,
      citizenName: citizenName,
      citizenEmail: citizenEmail,
      citizenId: citizenId,
    );
    reports.insert(0, report);
    _persist();
    notifyListeners();
    return report;
  }

  // -----------------------------------------------------------------------
  // Privacy-aware report queries
  // -----------------------------------------------------------------------

  /// Returns reports submitted by a specific citizen (by email).
  List<LocalIssueReport> reportsByCitizen(String citizenEmail) =>
      reports.where((r) => r.citizenEmail == citizenEmail).toList();

  /// Returns reports submitted by a specific citizen (by citizenId).
  List<LocalIssueReport> reportsByCitizenId(String citizenId) =>
      reports.where((r) => r.citizenId == citizenId).toList();

  /// Returns reports submitted by a specific citizen (by name).
  List<LocalIssueReport> reportsByCitizenName(String citizenName) =>
      reports.where((r) => r.citizenName == citizenName).toList();

  /// Returns true if the citizen with [citizenId] owns [report].
  bool citizenOwnsReport(LocalIssueReport report, String citizenId) =>
      report.citizenId == citizenId;

  /// Returns statistics for reports submitted by a specific citizen (by citizenId).
  Map<String, int> citizenReportStatsById(String citizenId) {
    final citizenReports = reportsByCitizenId(citizenId);
    return {
      'total': citizenReports.length,
      'pending': citizenReports
          .where((r) => r.status == 'Reported' || r.status == 'Verified')
          .length,
      'inProgress': citizenReports
          .where((r) => r.status == 'In progress')
          .length,
      'resolved': citizenReports.where((r) => r.status == 'Resolved').length,
      'rejected': citizenReports.where((r) => r.status == 'Rejected').length,
    };
  }

  /// Returns statistics for reports submitted by a specific citizen (by email, kept for compatibility).
  Map<String, int> citizenReportStats(String citizenEmail) {
    final citizenReports = reportsByCitizen(citizenEmail);
    return {
      'total': citizenReports.length,
      'pending': citizenReports
          .where((r) => r.status == 'Reported' || r.status == 'Verified')
          .length,
      'inProgress': citizenReports
          .where((r) => r.status == 'In progress')
          .length,
      'resolved': citizenReports.where((r) => r.status == 'Resolved').length,
      'rejected': citizenReports.where((r) => r.status == 'Rejected').length,
    };
  }

  // -----------------------------------------------------------------------
  // Worker task filtering by assigned worker email
  // -----------------------------------------------------------------------

  /// Returns tasks assigned to a specific worker (by name).
  List<LocalIssueReport> tasksByWorkerName(String workerName) => reports
      .where(
        (r) =>
            (r.assignedTo == workerName ||
                r.assignedWorkerName == workerName) &&
            r.status != 'Resolved',
      )
      .toList();

  /// Returns worker task statistics.
  Map<String, int> workerTaskStats(String workerName) {
    final workerReports = tasksByWorkerName(workerName);
    return {
      'assigned': workerReports.where((r) => r.status == 'Assigned').length,
      'inProgress': workerReports
          .where((r) => r.status == 'In progress')
          .length,
      'pendingApproval': workerReports
          .where((r) => r.status == 'Submitted for verification')
          .length,
      'completed': workerReports.where((r) => r.status == 'Resolved').length,
      'total': workerReports.length,
    };
  }

  // -----------------------------------------------------------------------
  // Department statistics
  // -----------------------------------------------------------------------

  /// Returns department statistics for a given department.
  Map<String, int> departmentStats(String department) {
    final deptReports = reports
        .where((r) => r.department == department && r.status != 'Resolved')
        .toList();
    return {
      'total': deptReports.length,
      'assigned': deptReports.where((r) => r.status == 'Assigned').length,
      'inProgress': deptReports.where((r) => r.status == 'In progress').length,
      'pendingApproval': deptReports
          .where((r) => r.status == 'Submitted for verification')
          .length,
      'resolved': deptReports.where((r) => r.status == 'Resolved').length,
    };
  }

  // -----------------------------------------------------------------------
  // Global statistics for Admin
  // -----------------------------------------------------------------------

  /// Returns global statistics for the admin dashboard.
  Map<String, int> globalStats() {
    return {
      'totalReports': reports.length,
      'pendingReports': reports
          .where((r) => r.status == 'Reported' || r.status == 'Verified')
          .length,
      'assignedReports': reports.where((r) => r.status == 'Assigned').length,
      'inProgressReports': reports
          .where((r) => r.status == 'In progress')
          .length,
      'submittedForVerificationReports': reports
          .where((r) => r.status == 'Submitted for verification')
          .length,
      'resolvedReports': reports.where((r) => r.status == 'Resolved').length,
      'rejectedReports': reports.where((r) => r.status == 'Rejected').length,
      'totalWorkers': workers.where((w) => w.isApproved).length,
      'pendingWorkers': pendingWorkers.length,
    };
  }

  /// Returns reports grouped by category for analytics.
  Map<String, int> reportsByCategory() {
    final map = <String, int>{};
    for (final r in reports) {
      map[r.category] = (map[r.category] ?? 0) + 1;
    }
    return map;
  }

  /// Returns reports grouped by department for analytics.
  Map<String, int> reportsByDepartment() {
    final map = <String, int>{};
    for (final r in reports) {
      if (r.department != null) {
        map[r.department!] = (map[r.department!] ?? 0) + 1;
      }
    }
    return map;
  }

  /// Returns reports grouped by status for analytics.
  Map<String, int> reportsByStatus() {
    final map = <String, int>{};
    for (final r in reports) {
      map[r.status] = (map[r.status] ?? 0) + 1;
    }
    return map;
  }

  // -----------------------------------------------------------------------
  // Status transitions with workflow validation
  // -----------------------------------------------------------------------

  /// Valid status transitions for the CivicPulse incident lifecycle.
  ///
  /// Citizen submits → Admin verifies/rejects → Admin assigns → Worker accepts
  /// → Worker starts → Worker completes/submits → Admin verifies → Resolved.
  static final Map<String, List<String>> _allowedTransitions = {
    'Reported': <String>['Verified', 'Rejected'],
    'Verified': <String>['Assigned', 'Rejected'],
    'Assigned': <String>['Accepted', 'Rejected'],
    'Accepted': <String>['In progress', 'Rejected'],
    'In progress': <String>['Submitted for verification', 'Rejected'],
    'Submitted for verification': <String>['Resolved', 'Rejected'],
    'Resolved': <String>[],
    'Rejected': <String>['Reported'],
  };

  /// Returns true if [status] is a permitted next state from [current].
  bool canTransition(String current, String status) {
    final allowed = _allowedTransitions[current];
    if (allowed == null) return false;
    return allowed.contains(status);
  }

  /// Updates a report's status with workflow validation and history tracking.
  /// Returns false if the transition is not permitted.
  bool updateStatus(
    LocalIssueReport report,
    String status, {
    String? actor,
    String? details,
  }) {
    if (!canTransition(report.status, status)) {
      return false;
    }
    final previous = report.status;
    report.status = status;

    final entry = ReportHistoryEntry(
      action: status == 'Rejected' ? 'Rejected' : 'Status changed to $status',
      timestamp: DateTime.now(),
      actor: actor,
      details: details ?? '$previous → $status',
      reportId: report.id,
    );
    report.addHistoryEntry(entry);

    if (status == 'Submitted for verification') {
      report.completedAt = DateTime.now();
    } else if (status == 'Resolved') {
      report.verifiedAt = DateTime.now();
      if (report.assignedTo != null) {
        final worker = workers.firstWhere(
          (w) => w.name == report.assignedTo || w.email == report.assignedTo,
          orElse: () => Worker(
            id: 'unknown',
            name: report.assignedTo!,
            email: '',
            department: report.department ?? '',
            status: 'active',
          ),
        );
        worker.completedTaskCount++;
      }
    }
    _persist();
    notifyListeners();
    return true;
  }

  /// Worker accepts an assigned task. Only the assigned worker may do this.
  bool acceptTask(LocalIssueReport report, {String? actor}) {
    if (report.status != 'Assigned') return false;
    return updateStatus(
      report,
      'Accepted',
      actor: actor,
      details: 'Task accepted by worker',
    );
  }

  /// Worker rejects a task with a reason. Returns it to the queue.
  bool rejectTask(LocalIssueReport report, String reason, {String? actor}) {
    if (report.status != 'Assigned' && report.status != 'Accepted') {
      return false;
    }
    report.rejectionReason = reason;
    final ok = updateStatus(
      report,
      'Rejected',
      actor: actor,
      details: 'Task rejected: $reason',
    );
    if (ok) {
      report.assignedTo = null;
      report.assignedWorkerName = null;
    }
    return ok;
  }

  // -----------------------------------------------------------------------
  // Assignment
  // -----------------------------------------------------------------------

  /// Assigns a verified incident to a worker.
  ///
  /// [worker] must be approved and their [department] should match the
  /// report's [department] where one is set.
  bool assign(LocalIssueReport report, Worker worker, {String? actor}) {
    if (!worker.isApproved) return false;
    if (report.department != null && report.department != worker.department) {
      return false;
    }
    if (!canTransition(report.status, 'Assigned')) {
      return false;
    }

    report.assignedTo = worker.name;
    report.assignedWorkerName = worker.name;
    report.department = worker.department;
    report.status = 'Assigned';

    worker.assignedTaskCount++;

    report.addHistoryEntry(
      ReportHistoryEntry(
        action: 'Assigned to worker',
        timestamp: DateTime.now(),
        actor: actor,
        details: 'Assigned to ${worker.name} (${worker.department})',
        reportId: report.id,
      ),
    );
    _persist();
    notifyListeners();
    return true;
  }

  /// Unassigns a task (returns it to the unassigned pool).
  bool unassign(LocalIssueReport report, {String? actor}) {
    if (report.status != 'Assigned' && report.status != 'Accepted') {
      return false;
    }
    final previousWorker = workers.firstWhere(
      (w) => w.name == report.assignedTo,
      orElse: () => Worker(
        id: 'unknown',
        name: report.assignedTo ?? '',
        email: '',
        department: '',
        status: 'inactive',
      ),
    );
    if (previousWorker.assignedTaskCount > 0) {
      previousWorker.assignedTaskCount--;
    }

    report.assignedTo = null;
    report.assignedWorkerName = null;
    final previous = report.status;
    report.status = 'Verified'; // back to ready-for-assignment
    report.addHistoryEntry(
      ReportHistoryEntry(
        action: 'Unassigned',
        timestamp: DateTime.now(),
        actor: actor,
        details: '$previous → Verified (returned to queue)',
        reportId: report.id,
      ),
    );
    _persist();
    notifyListeners();
    return true;
  }

  // -----------------------------------------------------------------------
  // Worker completion evidence
  // -----------------------------------------------------------------------

  /// Records before/after photos and completion note for a task the worker
  /// is currently working on.
  void submitCompletionEvidence(
    LocalIssueReport report,
    String note, {
    Uint8List? beforePhoto,
    Uint8List? afterPhoto,
    String? actor,
  }) {
    if (report.status != 'In progress' && report.status != 'Accepted') {
      return;
    }
    // Auto-transition from Accepted to In progress when submitting evidence.
    if (report.status == 'Accepted') {
      report.status = 'In progress';
      report.addHistoryEntry(
        ReportHistoryEntry(
          action: 'Status changed to In progress',
          timestamp: DateTime.now(),
          actor: actor,
          details: 'Accepted → In progress (worker started work)',
          reportId: report.id,
        ),
      );
    }
    report.completionNote = note;
    if (beforePhoto != null) report.beforePhotoBytes = beforePhoto;
    if (afterPhoto != null) report.afterPhotoBytes = afterPhoto;
    report.completedAt = DateTime.now();

    report.addHistoryEntry(
      ReportHistoryEntry(
        action: 'Completion evidence submitted',
        timestamp: DateTime.now(),
        actor: actor,
        details: 'Before/after photos and completion note recorded',
        reportId: report.id,
      ),
    );
    _persist();
    notifyListeners();
  }

  /// Worker submits completed work for admin verification.
  /// Moves status to 'Submitted for verification'.
  bool submitForVerification(LocalIssueReport report, {String? actor}) {
    if (!canTransition(report.status, 'Submitted for verification')) {
      return false;
    }
    final ok = updateStatus(
      report,
      'Submitted for verification',
      actor: actor,
      details: 'Worker submitted completed work for admin verification',
    );
    return ok;
  }

  // -----------------------------------------------------------------------
  // Admin verification of completed work
  // -----------------------------------------------------------------------

  /// Admin approves completed work → 'Resolved'.
  bool approveCompletion(LocalIssueReport report, {String? actor}) {
    if (report.status != 'Submitted for verification') return false;
    final ok = updateStatus(
      report,
      'Resolved',
      actor: actor,
      details: 'Admin approved completed work',
    );
    if (ok) {
      report.verifiedBy = actor;
      report.verifiedAt = DateTime.now();
    }
    return ok;
  }

  /// Admin rejects completed work → back to 'In progress' for correction.
  bool rejectCompletion(
    LocalIssueReport report,
    String reason, {
    String? actor,
  }) {
    if (report.status != 'Submitted for verification') return false;
    report.rejectionReason = reason;
    final ok = updateStatus(
      report,
      'In progress',
      actor: actor,
      details: 'Admin rejected completion: $reason',
    );
    return ok;
  }

  /// Admin verifies a citizen report → 'Verified' (eligible for assignment).
  bool verifyReport(LocalIssueReport report, {String? actor}) {
    if (report.status != 'Reported') return false;
    return updateStatus(
      report,
      'Verified',
      actor: actor,
      details: 'Admin verified the incident',
    );
  }

  /// Admin rejects a citizen report → 'Rejected'.
  bool rejectReport(LocalIssueReport report, String reason, {String? actor}) {
    if (report.status != 'Reported' && report.status != 'Verified') {
      return false;
    }
    report.rejectionReason = reason;
    return updateStatus(
      report,
      'Rejected',
      actor: actor,
      details: 'Admin rejected report: $reason',
    );
  }

  // -----------------------------------------------------------------------
  // Worker management (existing workers)
  // -----------------------------------------------------------------------

  void addWorker(Worker worker) {
    workers.add(worker);
    _persist();
    notifyListeners();
  }

  void updateWorker(Worker worker) {
    final idx = workers.indexWhere((w) => w.id == worker.id);
    if (idx != -1) {
      workers[idx] = worker;
      _persist();
      notifyListeners();
    }
  }

  void removeWorker(String id) {
    workers.removeWhere((w) => w.id == id);
    _persist();
    notifyListeners();
  }

  Worker? getWorkerById(String id) {
    for (final w in workers) {
      if (w.id == id) return w;
    }
    return null;
  }

  Worker? getWorkerByEmail(String email) {
    for (final w in workers) {
      if (w.email == email) return w;
    }
    return null;
  }

  /// Workers eligible for assignment: approved and optionally matching [department].
  List<Worker> eligibleWorkers({String? department}) {
    return workers.where((w) {
      if (!w.isApproved) return false;
      if (department != null && w.department != department) return false;
      return true;
    }).toList();
  }

  /// Approve or reject a worker registration (existing worker).
  bool setWorkerApproval(String workerId, bool approved) {
    final worker = getWorkerById(workerId);
    if (worker == null) return false;
    worker.status = approved ? 'approved' : 'rejected';
    _persist();
    notifyListeners();
    return true;
  }

  /// Activate or deactivate a worker account.
  bool setWorkerActive(String workerId, bool active) {
    final worker = getWorkerById(workerId);
    if (worker == null) return false;
    worker.status = active ? 'active' : 'inactive';
    _persist();
    notifyListeners();
    return true;
  }

  // -----------------------------------------------------------------------
  // Pending worker registration management
  // -----------------------------------------------------------------------

  /// Add a new pending worker registration.
  void addPendingWorker(Worker worker) {
    pendingWorkers.add(worker);
    _persist();
    notifyListeners();
  }

  /// Approve a pending worker: move from pending to approved workers list.
  bool approvePendingWorker(String workerId) {
    final idx = pendingWorkers.indexWhere((w) => w.id == workerId);
    if (idx == -1) return false;
    final worker = pendingWorkers.removeAt(idx);
    worker.status = 'approved';
    workers.add(worker);
    _persist();
    notifyListeners();
    return true;
  }

  /// Reject a pending worker: remove from pending list and mark as rejected.
  bool rejectPendingWorker(String workerId, {String? reason}) {
    final idx = pendingWorkers.indexWhere((w) => w.id == workerId);
    if (idx == -1) return false;
    final worker = pendingWorkers.removeAt(idx);
    worker.status = 'rejected';
    // Keep rejected workers out of the approved list but we don't add them
    // to workers since they're rejected. We just remove from pending.
    _persist();
    notifyListeners();
    return true;
  }

  // -----------------------------------------------------------------------
  // Category / department management
  // -----------------------------------------------------------------------

  bool addCategory(String category) {
    if (_categories.contains(category)) return false;
    _categories.add(category);
    _persist();
    notifyListeners();
    return true;
  }

  bool removeCategory(String category) {
    if (!defaultCategories.contains(category)) {
      _categories.remove(category);
      _persist();
      notifyListeners();
      return true;
    }
    return false; // built-in categories cannot be removed
  }

  bool renameCategory(String oldName, String newName) {
    if (!_categories.contains(oldName) || _categories.contains(newName)) {
      return false;
    }
    final idx = _categories.indexOf(oldName);
    _categories[idx] = newName;
    // Existing reports keep their original category name to preserve audit history.
    _persist();
    notifyListeners();
    return true;
  }

  // -----------------------------------------------------------------------
  // Duplicate review helpers
  // -----------------------------------------------------------------------

  /// Finds pairs of reports that share category and address (exact match).
  /// No automatic merging is performed.
  List<(LocalIssueReport, LocalIssueReport)> findPotentialDuplicates() {
    final pairs = <(LocalIssueReport, LocalIssueReport)>[];
    for (var i = 0; i < reports.length; i++) {
      for (var j = i + 1; j < reports.length; j++) {
        if (reports[i].category == reports[j].category &&
            reports[i].address.toLowerCase() ==
                reports[j].address.toLowerCase()) {
          pairs.add((reports[i], reports[j]));
        }
      }
    }
    return pairs;
  }

  // -----------------------------------------------------------------------
  // Aggregation / linking reports
  // -----------------------------------------------------------------------

  /// Marks [primary] as the lead report and records [secondary] as related.
  void aggregateReports(
    LocalIssueReport primary,
    LocalIssueReport secondary, {
    String? actor,
  }) {
    primary.addHistoryEntry(
      ReportHistoryEntry(
        action: 'Reports aggregated',
        timestamp: DateTime.now(),
        actor: actor,
        details:
            'Related report ${secondary.id} linked to primary ${primary.id}',
        reportId: primary.id,
      ),
    );
    secondary.addHistoryEntry(
      ReportHistoryEntry(
        action: 'Report aggregated',
        timestamp: DateTime.now(),
        actor: actor,
        details:
            'Merged into primary report ${primary.id} (kept separate record)',
        reportId: secondary.id,
      ),
    );
    _persist();
    notifyListeners();
  }

  // -----------------------------------------------------------------------
  // Queries for dashboards
  // -----------------------------------------------------------------------

  int get totalReports => reports.length;

  int get pendingReports => reports
      .where((r) => r.status == 'Reported' || r.status == 'Verified')
      .length;

  int get verifiedReports =>
      reports.where((r) => r.status == 'Verified').length;

  int get assignedReports =>
      reports.where((r) => r.status == 'Assigned').length;

  int get inProgressReports =>
      reports.where((r) => r.status == 'In progress').length;

  int get submittedForVerificationReports =>
      reports.where((r) => r.status == 'Submitted for verification').length;

  int get resolvedReports =>
      reports.where((r) => r.status == 'Resolved').length;

  int get rejectedReports =>
      reports.where((r) => r.status == 'Rejected').length;

  /// Reports assigned to a specific worker (by name).
  List<LocalIssueReport> tasksForWorker(String workerName) => reports
      .where(
        (r) =>
            (r.assignedTo == workerName ||
                r.assignedWorkerName == workerName) &&
            r.status != 'Resolved',
      )
      .toList();

  /// Reports for a worker's department, excluding resolved.
  List<LocalIssueReport> tasksForDepartment(String department) => reports
      .where((r) => r.department == department && r.status != 'Resolved')
      .toList();

  int workerCompletedCount(String workerName) => workers
      .firstWhere(
        (w) => w.name == workerName,
        orElse: () => Worker(
          id: 'unknown',
          name: workerName,
          email: '',
          department: '',
          status: 'inactive',
        ),
      )
      .completedTaskCount;

  Map<String, int> workloadByDepartment() {
    final map = <String, int>{};
    for (final w in workers) {
      if (w.isApproved) {
        map[w.department] = (map[w.department] ?? 0) + w.assignedTaskCount;
      }
    }
    return map;
  }
}
