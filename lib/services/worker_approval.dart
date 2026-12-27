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

/// Builds the exact profile update for a rejected Worker applying
/// again, or throws [ArgumentError] with a user-facing reason.
///
/// Only a currently-Rejected Worker may re-apply, and the update can
/// only touch name/phone/department plus the approval fields moving
/// Rejected -> Pending. Role and email are never included, and
/// `workerApproved` is forced false, so self-approval is impossible
/// even before Firestore rules check the same transition.
/// `registrationAdminNotified` is reset so Admins get a fresh
/// new-registration push for the new application.
Map<String, dynamic> buildWorkerReapplyUpdate({
  required Map<String, dynamic> profile,
  required String name,
  required String phone,
  required String departmentId,
  required String departmentName,
}) {
  if (workerApprovalFromProfile(profile) != WorkerApprovalState.rejected) {
    throw ArgumentError(
      'Only a worker whose registration was not approved can apply again.',
    );
  }
  final trimmedName = name.trim();
  final trimmedPhone = phone.trim();
  if (trimmedName.isEmpty) {
    throw ArgumentError('Please enter your full name.');
  }
  if (trimmedPhone.length < 10) {
    throw ArgumentError('Please enter a valid phone number.');
  }
  if (departmentId.trim().isEmpty || departmentName.trim().isEmpty) {
    throw ArgumentError('Please select your department.');
  }
  return <String, dynamic>{
    'name': trimmedName,
    'phone': trimmedPhone,
    // Legacy display field kept in sync with the canonical id/name.
    'department': departmentName.trim(),
    'departmentId': departmentId.trim(),
    'departmentName': departmentName.trim(),
    'status': 'Pending',
    'workerApproved': false,
    'isActive': false,
    'registrationAdminNotified': false,
  };
}
