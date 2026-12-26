/// Worker admin-approval state, resolved from the Firestore user document.
///
/// A Worker may only enter the worker dashboard after an Admin approves
/// them. Signup (email/password and social) writes
/// `workerApproved: false, status: 'Pending'`; Admin approval writes
/// `workerApproved: true, status: 'Active'` and Admin rejection writes
/// `workerApproved: false, status: 'Rejected'`
/// (see WorkerManagementScreen).
enum WorkerApprovalState {
  /// Not a Worker account — the approval gate does not apply.
  notWorker,

  /// Approved by an Admin (or a legacy worker, see below) — may enter.
  approved,

  /// Registered but still awaiting Admin approval — held on the
  /// "Approval Pending" screen.
  pending,

  /// Rejected by an Admin — held, with a rejected message.
  rejected,
}

/// Resolves the approval state from raw profile fields.
///
/// [workerApproved] and [status] are nullable so missing Firestore fields
/// stay distinguishable from explicit values:
///
/// * `status` Rejected (any case) always wins -> [WorkerApprovalState.rejected]
/// * `workerApproved == true`, or status Approved/Active -> approved
/// * `workerApproved == false`, or status Pending -> pending
/// * BOTH fields missing -> approved. Legacy worker documents created
///   before the approval fields existed must not suddenly be trapped;
///   every current signup flow writes both fields explicitly, so a
///   genuinely new worker is always held.
WorkerApprovalState resolveWorkerApproval({
  required String? role,
  required bool? workerApproved,
  required String? status,
}) {
  if (role?.trim() != 'Worker') return WorkerApprovalState.notWorker;

  final normalizedStatus = status?.trim().toLowerCase();
  final hasStatus = normalizedStatus != null && normalizedStatus.isNotEmpty;

  if (normalizedStatus == 'rejected') {
    return WorkerApprovalState.rejected;
  }
  if (workerApproved == true ||
      normalizedStatus == 'approved' ||
      normalizedStatus == 'active') {
    return WorkerApprovalState.approved;
  }
  if (workerApproved == false || normalizedStatus == 'pending') {
    return WorkerApprovalState.pending;
  }
  if (workerApproved == null && !hasStatus) {
    // Legacy worker document without approval fields.
    return WorkerApprovalState.approved;
  }
  // Unknown status with no explicit flag: hold safely for Admin review.
  return WorkerApprovalState.pending;
}

/// Convenience for a raw Firestore user-document map.
WorkerApprovalState workerApprovalFromProfile(Map<String, dynamic> profile) {
  final approved = profile['workerApproved'];
  final status = profile['status'];
  return resolveWorkerApproval(
    role: profile['role']?.toString(),
    workerApproved: approved is bool ? approved : null,
    status: status?.toString(),
  );
}
