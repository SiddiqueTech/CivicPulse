import 'package:flutter/foundation.dart';

class UserProfile {
  String name;
  String email;
  String phone;
  Uint8List? imageBytes;

  /// Role of the current user: Citizen, Worker, or Admin.
  String role;

  /// Whether this worker account has been approved by an admin.
  bool workerApproved;

  /// Whether this user is authorized as an administrator.
  bool adminAuthorized;

  /// Department selected by the worker at signup (Water, Electricity, etc.).
  String? department;

  UserProfile({
    this.name = 'CivicPulse Citizen',
    this.email = 'citizen@civicpulse.app',
    this.phone = '+91 XXXXX XXXXX',
    this.imageBytes,
    this.role = 'Citizen',
    this.workerApproved = false,
    this.adminAuthorized = false,
    this.department,
  });

  bool get isCitizen => role == 'Citizen';
  bool get isWorker => role == 'Worker';
  bool get isAdmin => role == 'Admin' && adminAuthorized;
  bool get canAccessWorkerScreens => isWorker && workerApproved;
  bool get canAccessAdminScreens => isAdmin;
}

class UserProfileStore extends ChangeNotifier {
  UserProfileStore._();
  static final UserProfileStore instance = UserProfileStore._();

  final UserProfile profile = UserProfile();

  /// Emails pre-authorized as administrators for the demo.
  /// In a real app this would come from a backend identity service.
  static const List<String> adminEmails = <String>[
    'admin@civicpulse.app',
    'admin@civicpulse.demo',
  ];

  void updateProfile({
    String? name,
    String? email,
    String? phone,
    Uint8List? imageBytes,
    bool clearImage = false,
    String? role,
    bool? workerApproved,
    bool? adminAuthorized,
    String? department,
  }) {
    if (name != null) profile.name = name;
    if (email != null) profile.email = email;
    if (phone != null) profile.phone = phone;
    if (clearImage) {
      profile.imageBytes = null;
    } else if (imageBytes != null) {
      profile.imageBytes = imageBytes;
    }
    if (role != null) profile.role = role;
    if (workerApproved != null) profile.workerApproved = workerApproved;
    if (adminAuthorized != null) profile.adminAuthorized = adminAuthorized;
    if (department != null) profile.department = department;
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
}
