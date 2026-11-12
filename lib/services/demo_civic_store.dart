import 'package:flutter/foundation.dart';

import '../models/issue_report_draft.dart';
import '../models/local_issue_report.dart';
import '../models/report_history_entry.dart';
import '../models/worker.dart';

/// In-memory project demo data. Replace with an authenticated repository/API
/// before using this app for real civic reports or operational decisions.
///
/// All mutation methods notify listeners so screens using [AnimatedBuilder]
/// rebuild automatically.
class DemoCivicStore extends ChangeNotifier {
  DemoCivicStore._();
  static final DemoCivicStore instance = DemoCivicStore._();

  final List<LocalIssueReport> reports = [];
  final List<Worker> workers = [];
  int _nextId = 1043;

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

  /// Seed one demo worker so the Worker module can be demonstrated without
  /// requiring a backend. In production this would come from registration.
  void _ensureDemoData() {
    if (workers.isEmpty) {
      workers.add(Worker(
        id: 'W-001',
        name: 'Demo Worker',
        email: 'worker@civicpulse.demo',
        department: 'Water',
        status: 'approved',
        assignedTaskCount: 0,
        completedTaskCount: 0,
        phone: '+91 00000 00000',
      ));
      workers.add(Worker(
        id: 'W-002',
        name: 'Roads Team Lead',
        email: 'roads@civicpulse.demo',
        department: 'Roads & Infrastructure',
        status: 'pending',
        assignedTaskCount: 0,
        completedTaskCount: 0,
      ));
      workers.add(Worker(
        id: 'W-003',
        name: 'Electrical Officer',
        email: 'electrical@civicpulse.demo',
        department: 'Electricity',
        status: 'approved',
        assignedTaskCount: 0,
        completedTaskCount: 0,
      ));
    }
  }

  /// Call once at startup to populate demo workers.
  void initializeDemoData() => _ensureDemoData();

  // -----------------------------------------------------------------------
  // Citizen report submission (existing, unchanged behaviour)
  // -----------------------------------------------------------------------

  LocalIssueReport submitReport(IssueReportDraft draft) {
    final report = LocalIssueReport.fromDraft(
      'CP-${DateTime.now().year}-${_nextId++}',
      draft,
    );
    reports.insert(0, report);
    notifyListeners();
    return report;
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
  bool updateStatus(LocalIssueReport report, String status,
      {String? actor, String? details}) {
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
          (w) => w.name == report.assignedTo ||
              w.email == report.assignedTo,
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
    notifyListeners();
    return true;
  }

  /// Worker accepts an assigned task. Only the assigned worker may do this.
  bool acceptTask(LocalIssueReport report, {String? actor}) {
    if (report.status != 'Assigned') return false;
    return updateStatus(report, 'Accepted', actor: actor,
        details: 'Task accepted by worker');
  }

  /// Worker rejects a task with a reason. Returns it to the queue.
  bool rejectTask(LocalIssueReport report, String reason,
      {String? actor}) {
    if (report.status != 'Assigned' && report.status != 'Accepted') {
      return false;
    }
    report.rejectionReason = reason;
    final ok = updateStatus(report, 'Rejected', actor: actor,
        details: 'Task rejected: $reason');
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
  bool assign(LocalIssueReport report, Worker worker,
      {String? actor}) {
    if (!worker.isApproved) return false;
    if (report.department != null &&
        report.department != worker.department) {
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

    report.addHistoryEntry(ReportHistoryEntry(
      action: 'Assigned to worker',
      timestamp: DateTime.now(),
      actor: actor,
      details: 'Assigned to ${worker.name} (${worker.department})',
      reportId: report.id,
    ));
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
        id: 'unknown', name: report.assignedTo ?? '', email: '',
        department: '', status: 'inactive',
      ),
    );
    if (previousWorker.assignedTaskCount > 0) {
      previousWorker.assignedTaskCount--;
    }

    report.assignedTo = null;
    report.assignedWorkerName = null;
    final previous = report.status;
    report.status = 'Verified'; // back to ready-for-assignment
    report.addHistoryEntry(ReportHistoryEntry(
      action: 'Unassigned',
      timestamp: DateTime.now(),
      actor: actor,
      details: '$previous → Verified (returned to queue)',
      reportId: report.id,
    ));
    notifyListeners();
    return true;
  }

  // -----------------------------------------------------------------------
  // Worker completion evidence
  // -----------------------------------------------------------------------

  /// Records before/after photos and completion note for a task the worker
  /// is currently working on.
  void submitCompletionEvidence(LocalIssueReport report, String note,
      {Uint8List? beforePhoto, Uint8List? afterPhoto,
      String? actor}) {
    if (report.status != 'In progress' && report.status != 'Accepted') {
      return;
    }
    report.completionNote = note;
    if (beforePhoto != null) report.beforePhotoBytes = beforePhoto;
    if (afterPhoto != null) report.afterPhotoBytes = afterPhoto;
    report.completedAt = DateTime.now();

    report.addHistoryEntry(ReportHistoryEntry(
      action: 'Completion evidence submitted',
      timestamp: DateTime.now(),
      actor: actor,
      details: 'Before/after photos and completion note recorded',
      reportId: report.id,
    ));
    notifyListeners();
  }

  /// Worker submits completed work for admin verification.
  /// Moves status to 'Submitted for verification'.
  bool submitForVerification(LocalIssueReport report, {String? actor}) {
    if (!canTransition(report.status, 'Submitted for verification')) {
      return false;
    }
    return updateStatus(report, 'Submitted for verification', actor: actor,
        details: 'Worker submitted completed work for admin verification');
  }

  // -----------------------------------------------------------------------
  // Admin verification of completed work
  // -----------------------------------------------------------------------

  /// Admin approves completed work → 'Resolved'.
  bool approveCompletion(LocalIssueReport report, {String? actor}) {
    if (report.status != 'Submitted for verification') return false;
    final ok = updateStatus(report, 'Resolved', actor: actor,
        details: 'Admin approved completed work');
    if (ok) {
      report.verifiedBy = actor;
      report.verifiedAt = DateTime.now();
    }
    return ok;
  }

  /// Admin rejects completed work → back to 'In progress' for correction.
  bool rejectCompletion(LocalIssueReport report, String reason,
      {String? actor}) {
    if (report.status != 'Submitted for verification') return false;
    report.rejectionReason = reason;
    final ok = updateStatus(report, 'In progress', actor: actor,
        details: 'Admin rejected completion: $reason');
    return ok;
  }

  /// Admin verifies a citizen report → 'Verified' (eligible for assignment).
  bool verifyReport(LocalIssueReport report, {String? actor}) {
    if (report.status != 'Reported') return false;
    return updateStatus(report, 'Verified', actor: actor,
        details: 'Admin verified the incident');
  }

  /// Admin rejects a citizen report → 'Rejected'.
  bool rejectReport(LocalIssueReport report, String reason,
      {String? actor}) {
    if (report.status != 'Reported' && report.status != 'Verified') {
      return false;
    }
    report.rejectionReason = reason;
    return updateStatus(report, 'Rejected', actor: actor,
        details: 'Admin rejected report: $reason');
  }

  // -----------------------------------------------------------------------
  // Worker management
  // -----------------------------------------------------------------------

  void addWorker(Worker worker) {
    workers.add(worker);
    notifyListeners();
  }

  void updateWorker(Worker worker) {
    final idx = workers.indexWhere((w) => w.id == worker.id);
    if (idx != -1) {
      workers[idx] = worker;
      notifyListeners();
    }
  }

  void removeWorker(String id) {
    workers.removeWhere((w) => w.id == id);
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

  /// Approve or reject a worker registration.
  bool setWorkerApproval(String workerId, bool approved) {
    final worker = getWorkerById(workerId);
    if (worker == null) return false;
    worker.status = approved ? 'approved' : 'rejected';
    notifyListeners();
    return true;
  }

  /// Activate or deactivate a worker account.
  bool setWorkerActive(String workerId, bool active) {
    final worker = getWorkerById(workerId);
    if (worker == null) return false;
    worker.status = active ? 'active' : 'inactive';
    notifyListeners();
    return true;
  }

  // -----------------------------------------------------------------------
  // Category / department management
  // -----------------------------------------------------------------------

  bool addCategory(String category) {
    if (_categories.contains(category)) return false;
    _categories.add(category);
    notifyListeners();
    return true;
  }

  bool removeCategory(String category) {
    if (!defaultCategories.contains(category)) {
      _categories.remove(category);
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
  void aggregateReports(LocalIssueReport primary, LocalIssueReport secondary,
      {String? actor}) {
    primary.addHistoryEntry(ReportHistoryEntry(
      action: 'Reports aggregated',
      timestamp: DateTime.now(),
      actor: actor,
      details:
          'Related report ${secondary.id} linked to primary ${primary.id}',
      reportId: primary.id,
    ));
    secondary.addHistoryEntry(ReportHistoryEntry(
      action: 'Report aggregated',
      timestamp: DateTime.now(),
      actor: actor,
      details:
          'Merged into primary report ${primary.id} (kept separate record)',
      reportId: secondary.id,
    ));
    notifyListeners();
  }

  // -----------------------------------------------------------------------
  // Queries for dashboards
  // -----------------------------------------------------------------------

  int get totalReports => reports.length;

  int get pendingReports => reports.where(
        (r) => r.status == 'Reported' || r.status == 'Verified',
      ).length;

  int get verifiedReports => reports.where((r) => r.status == 'Verified').length;

  int get assignedReports => reports.where((r) => r.status == 'Assigned').length;

  int get inProgressReports =>
      reports.where((r) => r.status == 'In progress').length;

  int get submittedForVerificationReports => reports.where(
        (r) => r.status == 'Submitted for verification',
      ).length;

  int get resolvedReports => reports.where((r) => r.status == 'Resolved').length;

  int get rejectedReports => reports.where((r) => r.status == 'Rejected').length;

  /// Reports assigned to a specific worker (by name).
  List<LocalIssueReport> tasksForWorker(String workerName) =>
      reports.where((r) =>
          (r.assignedTo == workerName || r.assignedWorkerName == workerName) &&
          r.status != 'Resolved').toList();

  /// Reports for a worker's department, excluding resolved.
  List<LocalIssueReport> tasksForDepartment(String department) =>
      reports.where((r) =>
          r.department == department && r.status != 'Resolved').toList();

  int workerCompletedCount(String workerName) =>
      workers.firstWhere(
            (w) => w.name == workerName,
            orElse: () => Worker(
              id: 'unknown', name: workerName, email: '',
              department: '', status: 'inactive',
            ),
          ).completedTaskCount;

  Map<String, int> reportsByCategory() {
    final map = <String, int>{};
    for (final r in reports) {
      map[r.category] = (map[r.category] ?? 0) + 1;
    }
    return map;
  }

  Map<String, int> reportsByStatus() {
    final map = <String, int>{};
    for (final r in reports) {
      map[r.status] = (map[r.status] ?? 0) + 1;
    }
    return map;
  }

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
