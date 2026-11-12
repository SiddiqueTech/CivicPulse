/// A registered worker in the CivicPulse demo.
///
/// Worker accounts are created through the Citizen signup flow (role = Worker)
/// and must be approved by an Admin before they can receive assigned tasks.
class Worker {
  Worker({
    required this.id,
    required this.name,
    required this.email,
    required this.department,
    this.status = 'pending',
    this.assignedTaskCount = 0,
    this.completedTaskCount = 0,
    this.phone,
  });

  final String id;
  final String name;
  final String email;
  final String? phone;
  final String department;

  /// pending | approved | active | inactive | rejected
  String status;

  int assignedTaskCount;
  int completedTaskCount;

  bool get isApproved => status == 'approved' || status == 'active';
  bool get isActive => status == 'active';

  Worker copyWith({
    String? name,
    String? email,
    String? phone,
    String? department,
    String? status,
    int? assignedTaskCount,
    int? completedTaskCount,
  }) {
    return Worker(
      id: id,
      name: name ?? this.name,
      email: email ?? this.email,
      phone: phone ?? this.phone,
      department: department ?? this.department,
      status: status ?? this.status,
      assignedTaskCount: assignedTaskCount ?? this.assignedTaskCount,
      completedTaskCount: completedTaskCount ?? this.completedTaskCount,
    );
  }

  @override
  String toString() => 'Worker($name, $department, $status)';
}
