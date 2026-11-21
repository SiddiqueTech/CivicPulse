import 'local_storage_service.dart';

/// A single local demo account used for demonstration purposes only.
///
/// This is not production authentication — it is a hardcoded local list of
/// demo credentials so all three roles can be tested without a backend.
class DemoAccount {
  const DemoAccount({
    required this.name,
    required this.email,
    required this.password,
    required this.role,
    this.department,
    this.approved = true,
    this.citizenId,
  });

  final String name;
  final String email;
  final String password;
  final String role; // 'Admin', 'Worker', or 'Citizen'
  final String? department;

  /// Whether this worker account has been approved by an admin.
  /// Only meaningful for Worker role; defaults to true for seeded demo accounts.
  final bool approved;

  /// Unique citizen ID for ownership tracking of reports.
  /// Stable identifier linked to the authenticated account.
  final String? citizenId;

  /// Convert to a JSON-compatible map for persistence.
  Map<String, dynamic> toJson() => <String, dynamic>{
        'name': name,
        'email': email,
        'password': password,
        'role': role,
        'department': department,
        'approved': approved,
        'citizenId': citizenId,
      };

  /// Create a [DemoAccount] from a JSON-compatible map.
  factory DemoAccount.fromJson(Map<String, dynamic> json) => DemoAccount(
        name: json['name'] as String,
        email: json['email'] as String,
        password: json['password'] as String,
        role: json['role'] as String,
        department: json['department'] as String?,
        approved: json['approved'] as bool? ?? true,
        citizenId: json['citizenId'] as String?,
      );
}

/// Central local demo account service.
///
/// Stores all demo account credentials in one place, validates login attempts,
/// and tracks the currently logged-in user. Demo accounts are preserved across
/// logouts — only the session is cleared. Newly registered accounts are
/// persisted to SharedPreferences via [LocalStorageService].
class DemoAccountService {
  DemoAccountService._();
  static final DemoAccountService instance = DemoAccountService._();

  /// Hardcoded demo accounts (always available, never modified).
  static const List<DemoAccount> _demoAccounts = <DemoAccount>[
    // Admins
    DemoAccount(
      name: 'Siddique',
      email: 'siddique.admin@civicpulse.demo',
      password: 'Admin@123',
      role: 'Admin',
    ),
    DemoAccount(
      name: 'Rehmeen',
      email: 'rehmeen.admin@civicpulse.demo',
      password: 'Admin@123',
      role: 'Admin',
    ),
    // Workers
    DemoAccount(
      name: 'Saifullah',
      email: 'saifullah.worker@civicpulse.demo',
      password: 'Worker@123',
      role: 'Worker',
      department: 'Water Supply',
      approved: true,
    ),
    DemoAccount(
      name: 'Junaid',
      email: 'junaid.worker@civicpulse.demo',
      password: 'Worker@123',
      role: 'Worker',
      department: 'Electricity',
      approved: true,
    ),
    DemoAccount(
      name: 'Saeed',
      email: 'saeed.worker@civicpulse.demo',
      password: 'Worker@123',
      role: 'Worker',
      department: 'Sanitation',
      approved: true,
    ),
    DemoAccount(
      name: 'Hasnain Shafique',
      email: 'hasnain.worker@civicpulse.demo',
      password: 'Worker@123',
      role: 'Worker',
      department: 'Road Maintenance',
      approved: true,
    ),
    // Citizens
    DemoAccount(
      name: 'Ali Raza',
      email: 'ali.citizen@civicpulse.demo',
      password: 'Citizen@123',
      role: 'Citizen',
    ),
    DemoAccount(
      name: 'Ahmed Khan',
      email: 'ahmed.citizen@civicpulse.demo',
      password: 'Citizen@123',
      role: 'Citizen',
    ),
    DemoAccount(
      name: 'Hamza Malik',
      email: 'hamza.citizen@civicpulse.demo',
      password: 'Citizen@123',
      role: 'Citizen',
    ),
    DemoAccount(
      name: 'Usman Tariq',
      email: 'usman.citizen@civicpulse.demo',
      password: 'Citizen@123',
      role: 'Citizen',
    ),
    DemoAccount(
      name: 'Ayesha Noor',
      email: 'ayesha.citizen@civicpulse.demo',
      password: 'Citizen@123',
      role: 'Citizen',
    ),
    DemoAccount(
      name: 'Fatima Zahra',
      email: 'fatima.citizen@civicpulse.demo',
      password: 'Citizen@123',
      role: 'Citizen',
    ),
  ];

  /// Newly registered accounts (loaded from persistence).
  final List<DemoAccount> _registeredAccounts = <DemoAccount>[];

  /// Worker approval overrides for demo accounts (key: lowercase email).
  /// Since _demoAccounts is const, we track changes here.
  final Map<String, bool> _workerApprovalOverrides = <String, bool>{};

  /// The currently logged-in account, or null if no one is logged in.
  DemoAccount? _currentAccount;

  /// Whether a user is currently logged in.
  bool get isLoggedIn => _currentAccount != null;

  /// The currently logged-in account.
  DemoAccount? get currentAccount => _currentAccount;

  /// All accounts: demo + registered.
  List<DemoAccount> get allAccounts => <DemoAccount>[
        ..._demoAccounts.map((a) {
          final override = _workerApprovalOverrides[a.email.toLowerCase()];
          if (override != null && a.role == 'Worker') {
            return DemoAccount(
              name: a.name,
              email: a.email,
              password: a.password,
              role: a.role,
              department: a.department,
              approved: override,
              citizenId: a.citizenId,
            );
          }
          return a;
        }),
        ..._registeredAccounts,
      ];

  /// Initialize the service: load registered accounts from persistence.
  Future<void> init() async {
    final raw = await _loadRegisteredAccounts();
    _registeredAccounts
      ..clear
      ..addAll(raw);
  }

  Future<List<DemoAccount>> _loadRegisteredAccounts() async {
    final prefsAccounts = LocalStorageService.instance.loadAccounts();
    return prefsAccounts
        .map((json) => DemoAccount.fromJson(json))
        .toList();
  }

  /// Persist registered accounts to SharedPreferences.
  Future<void> _persistRegisteredAccounts() async {
    final jsonList = _registeredAccounts.map((a) => a.toJson()).toList();
    await LocalStorageService.instance.saveAccounts(jsonList);
  }

  /// Validate email/password against all accounts (demo + registered).
  ///
  /// Returns the matching [DemoAccount] if credentials are correct, otherwise null.
  DemoAccount? authenticate(String email, String password) {
    try {
      return allAccounts.firstWhere(
        (a) => a.email.toLowerCase() == email.toLowerCase() && a.password == password,
      );
    } catch (_) {
      return null;
    }
  }

  /// Register a new account. Returns null if email already exists.
  DemoAccount? register({
    required String name,
    required String email,
    required String password,
    required String role,
    String? department,
  }) {
    // Prevent duplicate email
    if (allAccounts.any((a) => a.email.toLowerCase() == email.toLowerCase())) {
      return null;
    }

    final account = DemoAccount(
      name: name.trim(),
      email: email.trim(),
      password: password,
      role: role,
      department: department,
    );

    _registeredAccounts.add(account);
    _persistRegisteredAccounts();
    return account;
  }

  /// Log in with the given [account].
  void login(DemoAccount account) {
    _currentAccount = account;
  }

  /// Log out the current user without touching the demo account list or any
  /// stored reports/evidence — only the session is cleared.
  void logout() {
    _currentAccount = null;
  }

  /// Update a worker's approval status persistently.
  /// Only meaningful for Worker role accounts.
  void updateWorkerApproval(String email, bool approved) {
    try {
      final idx = allAccounts.indexWhere(
        (a) => a.email.toLowerCase() == email.toLowerCase(),
      );
      if (idx == -1) return;

      // Create updated account copy
      final old = allAccounts[idx];
      final updated = DemoAccount(
        name: old.name,
        email: old.email,
        password: old.password,
        role: old.role,
        department: old.department,
        approved: approved,
        citizenId: old.citizenId,
      );

      // Replace in the appropriate list
      if (old.role == 'Worker' && old.approved == approved) return;

      // Check if it's a demo account
      final demoIdx = _demoAccounts.indexWhere(
        (a) => a.email.toLowerCase() == email.toLowerCase(),
      );
      if (demoIdx != -1) {
        // Can't modify const list, but we track overrides in _workerApprovalOverrides
        _workerApprovalOverrides[email.toLowerCase()] = approved;
      } else {
        // Registered account - replace in list
        _registeredAccounts[idx - _demoAccounts.length] = updated;
        _persistRegisteredAccounts();
      }
    } catch (_) {
      // Silently fail
    }
  }

  /// Look up an account by email.
  DemoAccount? findByEmail(String email) {
    try {
      return allAccounts.firstWhere(
        (a) => a.email.toLowerCase() == email.toLowerCase(),
      );
    } catch (_) {
      return null;
    }
  }
}
