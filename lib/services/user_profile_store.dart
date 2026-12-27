import 'package:flutter/foundation.dart';

class UserProfile {
  String name;
  String email;
  String phone;
  Uint8List? imageBytes;

  /// Social-provider (Google/Facebook) photo URL, used when the user has
  /// not uploaded their own photo. Uploaded bytes always win.
  String? profileImageUrl;

  /// Role of the current user: Citizen, Worker, or Admin.
  String role;

  /// Whether this worker account has been approved by an admin.
  bool workerApproved;

  /// Whether this user is authorized as an administrator.
  bool adminAuthorized;

  /// Department selected by the worker at signup (Water, Electricity, etc.).
  String? department;

  /// Canonical department id (water, roads, parks_and_gardens, ...).
  /// Statistics/filter matching uses this, never the display name, so
  /// an Admin rename cannot break a worker's department overview.
  String? departmentId;

  /// Firebase Authentication UID of this profile.
  String? uid;

  /// Whether a real Firestore profile document backs this profile.
  ///
  /// `false` means no `users/{uid}` document was found (or nothing has been
  /// loaded yet). Callers must NOT route such users to any dashboard.
  bool hasProfile;

  /// Whether the user's email address has been verified (mirrors Firebase Auth
  /// and the Firestore `emailVerified` field).
  bool emailVerified;

  /// Account status (e.g. Active / Pending / Approved / Rejected / Inactive).
  String status;

  UserProfile({
    this.name = 'CivicPulse Citizen',
    this.email = 'citizen@civicpulse.app',
    this.phone = '+91 XXXXX XXXXX',
    this.imageBytes,
    this.profileImageUrl,
    this.role = 'Citizen',
    this.workerApproved = false,
    this.adminAuthorized = false,
    this.department,
    this.departmentId,
    this.uid,
    this.hasProfile = false,
    this.emailVerified = false,
    this.status = 'Active',
  });

  bool get isCitizen => role == 'Citizen';
  bool get isWorker => role == 'Worker';
  bool get isAdmin => role == 'Admin' && adminAuthorized;
  bool get canAccessWorkerScreens => isWorker && workerApproved;
  bool get canAccessAdminScreens => isAdmin;

  /// Whether this profile carries enough information to route a user.
  bool get hasRole => hasProfile && role.trim().isNotEmpty;
}

class UserProfileStore extends ChangeNotifier {
  UserProfileStore._();
  static final UserProfileStore instance = UserProfileStore._();

  final UserProfile profile = UserProfile();

  // Administrator status is NOT derived from email address. An account is
  // administrative only when its trusted Firestore profile has role == 'Admin'
  // AND adminAuthorized == true, provisioned outside ordinary signup.

  void updateProfile({
    String? name,
    String? email,
    String? phone,
    Uint8List? imageBytes,
    bool clearImage = false,
    String? profileImageUrl,
    bool clearProfileImageUrl = false,
    String? role,
    bool? workerApproved,
    bool? adminAuthorized,
    String? department,
    String? departmentId,
    String? uid,
    bool? hasProfile,
    bool? emailVerified,
    String? status,
  }) {
    if (name != null) profile.name = name;
    if (email != null) profile.email = email;
    if (phone != null) profile.phone = phone;
    if (clearImage) {
      profile.imageBytes = null;
    } else if (imageBytes != null) {
      profile.imageBytes = imageBytes;
    }
    if (clearProfileImageUrl) {
      profile.profileImageUrl = null;
    } else if (profileImageUrl != null) {
      profile.profileImageUrl = profileImageUrl;
    }
    if (role != null) {
      profile.role = role;
      profile.hasProfile = true;
    }
    if (workerApproved != null) profile.workerApproved = workerApproved;
    if (adminAuthorized != null) profile.adminAuthorized = adminAuthorized;
    if (department != null) profile.department = department;
    if (departmentId != null) profile.departmentId = departmentId;
    if (uid != null) profile.uid = uid;
    if (hasProfile != null) profile.hasProfile = hasProfile;
    if (emailVerified != null) profile.emailVerified = emailVerified;
    if (status != null) profile.status = status;
    notifyListeners();
  }

  /// Marks a worker as approved (called by Admin via Worker Management).
  void approveWorker({required bool approved, String? department}) {
    profile.workerApproved = approved;
    if (department != null) profile.department = department;
    notifyListeners();
  }

  /// Authorizes or de-authorizes admin access (called by an existing Admin).
  void authorizeAdmin({required bool authorized}) {
    profile.adminAuthorized = authorized;
    notifyListeners();
  }

  /// Reset the profile back to the default citizen placeholder (sign-out).
  void clearProfile() {
    profile
      ..name = 'CivicPulse Citizen'
      ..email = 'citizen@civicpulse.app'
      ..phone = '+91 XXXXX XXXXX'
      ..imageBytes = null
      ..profileImageUrl = null
      ..role = 'Citizen'
      ..workerApproved = false
      ..adminAuthorized = false
      ..department = null
      ..departmentId = null
      ..uid = null
      ..hasProfile = false
      ..emailVerified = false
      ..status = 'Active';
    notifyListeners();
  }
}
