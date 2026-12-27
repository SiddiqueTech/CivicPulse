import 'dart:async';

import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';

import '../../models/city_stats.dart';
import '../../models/department.dart';
import '../../models/local_issue_report.dart';
import '../../models/report_history_entry.dart';
import '../../models/worker.dart';
import '../../services/user_profile_store.dart';
import '../../services/firestore_service.dart';
import '../../services/auth_service.dart';
import '../../theme/app_palette.dart';
import '../../widgets/stat_card.dart';
import '../../widgets/app_drawer.dart';
import '../../widgets/profile_avatar.dart';
import '../../services/push_notification_service.dart';
import '../../widgets/theme_toggle_button.dart';
import '../auth/login_screen.dart';
import '../shared/app_screens.dart';
import '../shared/dashboard_return.dart';
import '../settings/settings_screen.dart';
import '../../models/critical_alert.dart';
import 'all_reported_incidents_screen.dart';
import 'critical_alerts_screen.dart';
import 'admin_profile_screen.dart';
import 'analytics_screen.dart';
import 'department_management_screen.dart';
import 'duplicate_review_screen.dart';
import 'incident_details_screen.dart';
import 'worker_management_screen.dart';
import 'work_progress_screen.dart';

/// Safely converts Firestore values into DateTime.
DateTime _safeDate(dynamic value) {
  if (value is Timestamp) return value.toDate();
  if (value is DateTime) return value;

  if (value is String) {
    return DateTime.tryParse(value) ?? DateTime.now();
  }

  return DateTime.now();
}

/// Safely converts a value into a nullable String.
String? _safeString(dynamic value) {
  if (value == null) return null;
  return value.toString();
}

/// Safely converts a Firestore map.
Map<String, dynamic> _safeMap(dynamic value) {
  if (value is Map<String, dynamic>) return value;

  if (value is Map) {
    return Map<String, dynamic>.from(value);
  }

  return <String, dynamic>{};
}

/// Converts a Firestore report document into LocalIssueReport.
LocalIssueReport _reportFromDocument(QueryDocumentSnapshot document) {
  final data = _safeMap(document.data());

  final location = _safeMap(data['location']);

  final rawHistory = data['history'];
  final history = <ReportHistoryEntry>[];

  if (rawHistory is List) {
    for (final item in rawHistory) {
      if (item is! Map) continue;

      final historyData = _safeMap(item);

      history.add(
        ReportHistoryEntry(
          action: _safeString(historyData['action']) ?? '',
          timestamp: _safeDate(historyData['createdAt']),
          actor: _safeString(historyData['actor']) ?? '',
          details: _safeString(historyData['details']) ?? '',
          reportId: _safeString(historyData['reportId']) ?? '',
        ),
      );
    }
  }

  final assignedWorkerId = _safeString(data['assignedWorkerId']);

  return LocalIssueReport(
    id: _safeString(data['reportId']) ?? document.id,
    category: _safeString(data['category']) ?? '',
    description: _safeString(data['description']) ?? '',
    address: _safeString(location['address'] ?? data['address']) ?? '',
    createdAt: _safeDate(data['createdAt']),
    status: _safeString(data['status']) ?? 'Reported',
    assignedTo: assignedWorkerId,
    assignedWorkerName:
        _safeString(data['assignedWorkerName']) ??
        (assignedWorkerId != null ? 'Worker' : null),
    department: _safeString(data['departmentId'] ?? data['department']),

    // Priority is optional because older reports may not contain it.
    priority: _safeString(data['priority']),

    completionNote: data['completedAt'] != null
        ? 'Completed'
        : _safeString(data['completionNote']),
    beforePhotoBytes: null,
    afterPhotoBytes: null,
    photoBytes: null,
    completedAt: data['completedAt'] != null
        ? _safeDate(data['completedAt'])
        : null,
    verifiedBy: _safeString(data['verifiedBy']),
    verifiedAt: data['verifiedAt'] != null
        ? _safeDate(data['verifiedAt'])
        : null,
    rejectionReason: _safeString(data['rejectionReason']),
    citizenName: _safeString(data['citizenName']),
    citizenEmail: _safeString(data['citizenEmail']),
    citizenId: _safeString(data['citizenId']),
    history: history,
  );
}

/// Safely converts a Firestore worker document into Worker.
Worker _workerFromDocument(QueryDocumentSnapshot document) {
  final data = _safeMap(document.data());

  final assignedCount = data['assignedTaskCount'];
  final completedCount = data['completedTaskCount'];

  return Worker(
    id: _safeString(data['uid']) ?? document.id,
    name: _safeString(data['name']) ?? 'Unknown',
    email: _safeString(data['email']) ?? '',
    department: departmentNameFor(workerDepartmentId(data)).isEmpty
        ? 'Unknown'
        : departmentNameFor(workerDepartmentId(data)),
    status: data['workerApproved'] == true ? 'approved' : 'pending',
    phone: _safeString(data['phone']),
    assignedTaskCount: assignedCount is num ? assignedCount.toInt() : 0,
    completedTaskCount: completedCount is num ? completedCount.toInt() : 0,
  );
}

/// Professional Admin Dashboard.
class AdminDashboardScreen extends StatefulWidget {
  const AdminDashboardScreen({super.key});

  @override
  State<AdminDashboardScreen> createState() => _AdminDashboardScreenState();
}

class _AdminDashboardScreenState extends State<AdminDashboardScreen> {
  int _selectedIndex = 0;

  StreamSubscription<QuerySnapshot>? _reportsSubscription;
  StreamSubscription<DocumentSnapshot>? _cityStatsSubscription;
  int _rejectedDeletedCount = 0;
  late Stream<QuerySnapshot> _pendingWorkersStream;

  List<LocalIssueReport> _reports = [];
  bool _isLoadingReports = true;
  String? _reportsError;
  String? _lastSyncedStatsSignature;

  @override
  void initState() {
    super.initState();

    dashboardHomeSignal.addListener(_goHomeTab);
    // Admin dashboard opened: repair a missing/stale push token now
    // (e.g. cleared by the worker after a reinstall) instead of
    // discovering it when a citizen's report produces no push.
    unawaited(PushNotificationService.instance.ensureTokenUpToDate());
    _pendingWorkersStream = FirestoreService.instance.getWorkersStream();
    _cityStatsSubscription = FirestoreService.instance
        .getCityStatsStream()
        .listen((doc) {
          final count = CityStats.fromFirestore(doc).rejectedDeletedCount;
          if (mounted && count != _rejectedDeletedCount) {
            setState(() => _rejectedDeletedCount = count);
          }
        }, onError: (_) {});
    _startReportsListener();
  }

  void _startReportsListener() {
    _reportsSubscription?.cancel();
    setState(() {
      _isLoadingReports = true;
      _reportsError = null;
    });

    _reportsSubscription = FirestoreService.instance.getAllReports().listen(
      (snapshot) {
        final reports = _deduplicateReports(
          snapshot.docs.map(_reportFromDocument),
        );
        final rawMaps = <Map<String, dynamic>>[];
        final seenIds = <String>{};
        for (final doc in snapshot.docs) {
          final data = doc.data();
          final map = data is Map<String, dynamic>
              ? data
              : data is Map
              ? Map<String, dynamic>.from(data)
              : <String, dynamic>{};
          final reportId =
              (map['reportId']?.toString().trim().isNotEmpty == true
              ? map['reportId'].toString().trim()
              : doc.id);
          if (!seenIds.add(reportId)) continue;
          rawMaps.add(map);
        }

        // Rejected reports are deleted from the database; only their
        // count is kept. Clean up any that still exist.
        if (rawMaps.any(
          (m) =>
              CityStats.normalizeStatus(m['status']?.toString()) == 'Rejected',
        )) {
          FirestoreService.instance.migrateRejectedReportsToCounter();
        }

        // Sync aggregate-only city_stats/overview outside build().
        _syncCityStatsIfChanged(rawMaps);

        if (!mounted) return;
        setState(() {
          _reports = reports;
          _isLoadingReports = false;
          _reportsError = null;
        });
      },
      onError: (Object error) {
        if (!mounted) return;
        setState(() {
          _isLoadingReports = false;
          _reportsError = error.toString();
        });
      },
    );
  }

  List<LocalIssueReport> _deduplicateReports(
    Iterable<LocalIssueReport> reports,
  ) {
    final byId = <String, LocalIssueReport>{};
    for (final report in reports) {
      final id = report.id.trim();
      if (id.isEmpty) continue;
      byId[id] = report;
    }
    return byId.values.toList();
  }

  Future<void> _syncCityStatsIfChanged(
    List<Map<String, dynamic>> rawMaps,
  ) async {
    final profile = UserProfileStore.instance.profile;
    if (!profile.canAccessAdminScreens) return;

    final stats = CityStats.fromReportMaps(
      rawMaps,
      rejectedDeletedCount: _rejectedDeletedCount,
    );
    final signature = stats.signature;
    if (signature == _lastSyncedStatsSignature) return;

    _lastSyncedStatsSignature = signature;
    try {
      await FirestoreService.instance.updateCityStats(stats.toMap());
    } catch (error) {
      // Reset signature so the next snapshot can retry.
      _lastSyncedStatsSignature = null;
      debugPrint('Failed to sync city_stats/overview: $error');
    }
  }

  void _goHomeTab() {
    if (mounted && _selectedIndex != 0) {
      setState(() => _selectedIndex = 0);
    }
  }

  @override
  void dispose() {
    dashboardHomeSignal.removeListener(_goHomeTab);
    _reportsSubscription?.cancel();
    _cityStatsSubscription?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final profile = UserProfileStore.instance.profile;

    if (!profile.canAccessAdminScreens) {
      return _UnauthorizedScreen(
        role: 'Admin',
        message:
            'Admin access requires authorization from a trusted identity '
            'service. Signup alone does not grant Admin privileges.',
        onBack: () => Navigator.pushAndRemoveUntil(
          context,
          MaterialPageRoute(builder: (_) => const LoginScreen()),
          (route) => false,
        ),
      );
    }

    return Scaffold(
      appBar: AppBar(
        title: const Text('Admin Dashboard'),
        actions: [
          IconButton(
            tooltip: 'Notifications',
            onPressed: () => Navigator.push(
              context,
              MaterialPageRoute(builder: (_) => const NotificationsScreen()),
            ),
            icon: const Icon(Icons.notifications_none),
          ),
          const ThemeToggleButton(),
        ],
      ),
      drawer: _buildDrawer(profile),
      body: Builder(
        builder: (context) {
          if (_isLoadingReports && _reports.isEmpty) {
            return const Center(child: CircularProgressIndicator());
          }

          if (_reportsError != null) {
            return _DashboardError(
              message: _reportsError!,
              onRetry: _startReportsListener,
            );
          }

          final reports = _reports;

          // Include both newly submitted ('Reported') and worker-submitted
          // ('Submitted for verification') reports using normalized status
          // matching so no report awaiting admin action is ever excluded.
          final pendingApprovals = reports
              .where((r) => CityStats.isPendingAdminReview(r.status))
              .toList();

          final resolvedReports = reports
              .where((r) => CityStats.normalizeStatus(r.status) == 'Resolved')
              .toList();

          final rejectedReports = reports
              .where((r) => CityStats.normalizeStatus(r.status) == 'Rejected')
              .toList();

          final verifiedReports = reports
              .where((r) => CityStats.normalizeStatus(r.status) == 'Verified')
              .toList();

          final assignedReports = reports.where((r) {
            final s = CityStats.normalizeStatus(r.status);
            return s == 'Assigned' || s == 'Accepted';
          }).toList();

          final inProgressReports = reports
              .where(
                (r) => CityStats.normalizeStatus(r.status) == 'In progress',
              )
              .toList();

          return ListView(
            padding: const EdgeInsets.all(16),
            children: [
              _WelcomeCard(profile: profile),
              const SizedBox(height: 18),

              // Smart Critical Detection: only shown when a critical
              // zone is active, so the dashboard stays clean otherwise.
              StreamBuilder<QuerySnapshot>(
                stream: FirestoreService.instance.getCriticalAlertsStream(),
                builder: (context, snapshot) {
                  if (!snapshot.hasData || snapshot.data!.docs.isEmpty) {
                    return const SizedBox.shrink();
                  }
                  final alerts =
                      snapshot.data!.docs
                          .map(CriticalAlert.fromFirestore)
                          .where((a) => a.isActive)
                          .toList()
                        ..sort((a, b) => b.riskScore.compareTo(a.riskScore));
                  if (alerts.isEmpty) return const SizedBox.shrink();
                  final top = alerts.first;
                  final colors = context.palette;
                  return Padding(
                    padding: const EdgeInsets.only(bottom: 18),
                    child: Material(
                      color: colors.errorContainer,
                      borderRadius: BorderRadius.circular(18),
                      child: InkWell(
                        borderRadius: BorderRadius.circular(18),
                        onTap: () => Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (_) => const CriticalAlertsScreen(),
                          ),
                        ),
                        child: Padding(
                          padding: const EdgeInsets.all(16),
                          child: Row(
                            children: [
                              Icon(
                                Icons.warning_amber_rounded,
                                color: colors.error,
                                size: 30,
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      alerts.length == 1
                                          ? 'Critical Zone detected'
                                          : '${alerts.length} Critical Zones detected',
                                      style: TextStyle(
                                        fontWeight: FontWeight.w800,
                                        fontSize: 16,
                                        color: colors.onErrorContainer,
                                      ),
                                    ),
                                    const SizedBox(height: 4),
                                    Text(
                                      top.explanation,
                                      style: TextStyle(
                                        color: colors.onErrorContainer,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              Icon(
                                Icons.chevron_right,
                                color: colors.onErrorContainer,
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  );
                },
              ),

              Text(
                'Incident Overview',
                style: Theme.of(context).textTheme.titleLarge?.copyWith(
                  fontWeight: FontWeight.w800,
                  color: context.palette.textPrimary,
                ),
              ),
              const SizedBox(height: 12),

              GridView.count(
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                crossAxisCount: 2,
                crossAxisSpacing: 10,
                mainAxisSpacing: 10,
                mainAxisExtent: 136,
                children: [
                  CivicStatCard(
                    value: '${reports.length + _rejectedDeletedCount}',
                    label: 'Total Reports',
                    icon: Icons.receipt_long_outlined,
                  ),
                  CivicStatCard(
                    value: '${pendingApprovals.length}',
                    label: 'Pending Verification',
                    icon: Icons.pending_outlined,
                  ),
                  CivicStatCard(
                    value: '${verifiedReports.length}',
                    label: 'Verified Incidents',
                    icon: Icons.verified_outlined,
                  ),
                  CivicStatCard(
                    value: '${assignedReports.length}',
                    label: 'Assigned Tasks',
                    icon: Icons.assignment_outlined,
                  ),
                  CivicStatCard(
                    value: '${inProgressReports.length}',
                    label: 'In Progress',
                    icon: Icons.timelapse_outlined,
                  ),
                  CivicStatCard(
                    value: '${resolvedReports.length}',
                    label: 'Resolved',
                    icon: Icons.check_circle_outline,
                  ),
                  CivicStatCard(
                    value: '${rejectedReports.length + _rejectedDeletedCount}',
                    label: 'Rejected',
                    icon: Icons.cancel_outlined,
                  ),
                ],
              ),

              const SizedBox(height: 22),

              Row(
                children: [
                  Expanded(
                    child: Text(
                      'Recent Reports',
                      style: Theme.of(context).textTheme.titleLarge?.copyWith(
                        fontWeight: FontWeight.w800,
                        color: context.palette.textPrimary,
                      ),
                    ),
                  ),
                  TextButton(
                    onPressed: () => Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (_) => const AllReportedIncidentsScreen(),
                      ),
                    ),
                    child: const Text('View all'),
                  ),
                ],
              ),
              const SizedBox(height: 10),

              if (reports.isEmpty)
                _EmptyStateCard(
                  icon: Icons.assignment_outlined,
                  title: 'No reports yet',
                  detail:
                      'Submit a report from the citizen flow to see it here.',
                  color: context.palette.primary,
                )
              else
                ...reports.take(5).map((r) => _RecentReportTile(report: r)),

              const SizedBox(height: 22),

              Row(
                children: [
                  Expanded(
                    child: Text(
                      'Pending Work Approvals',
                      style: Theme.of(context).textTheme.titleLarge?.copyWith(
                        fontWeight: FontWeight.w800,
                        color: context.palette.textPrimary,
                      ),
                    ),
                  ),
                  TextButton(
                    onPressed: () => Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (_) => const WorkProgressScreen(),
                      ),
                    ),
                    child: const Text('View all'),
                  ),
                ],
              ),
              const SizedBox(height: 10),

              if (pendingApprovals.isEmpty)
                _EmptyStateCard(
                  icon: Icons.hourglass_bottom_outlined,
                  title: 'No pending approvals',
                  detail:
                      'Tasks submitted by workers for verification will appear here.',
                  color: context.palette.primary,
                )
              else
                ...pendingApprovals
                    .take(5)
                    .map((r) => _PendingApprovalTile(report: r)),

              const SizedBox(height: 22),

              Row(
                children: [
                  Expanded(
                    child: Text(
                      'Pending Worker Approvals',
                      style: Theme.of(context).textTheme.titleLarge?.copyWith(
                        fontWeight: FontWeight.w800,
                        color: context.palette.textPrimary,
                      ),
                    ),
                  ),
                  TextButton(
                    onPressed: () => Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (_) => const WorkerManagementScreen(),
                      ),
                    ),
                    child: const Text('View all'),
                  ),
                ],
              ),
              const SizedBox(height: 10),

              StreamBuilder<QuerySnapshot>(
                stream: _pendingWorkersStream,
                builder: (context, snapshot) {
                  if (snapshot.hasError) {
                    return _EmptyStateCard(
                      icon: Icons.error_outline,
                      title: 'Unable to load workers',
                      detail: snapshot.error.toString(),
                      color: context.palette.error,
                    );
                  }

                  if (snapshot.connectionState == ConnectionState.waiting &&
                      !snapshot.hasData) {
                    return const Center(child: CircularProgressIndicator());
                  }

                  if (!snapshot.hasData || snapshot.data!.docs.isEmpty) {
                    return _EmptyStateCard(
                      icon: Icons.person_add_outlined,
                      title: 'No pending worker registrations',
                      detail:
                          'New worker sign-ups will appear here for admin approval.',
                      color: context.palette.primary,
                    );
                  }

                  // Only show workers who are not yet approved.
                  final pendingWorkers = snapshot.data!.docs.where((doc) {
                    final data = _safeMap(doc.data());
                    return data['workerApproved'] != true &&
                        (data['status']?.toString().toLowerCase() !=
                            'approved') &&
                        (data['status']?.toString().toLowerCase() !=
                            'active') &&
                        (data['status']?.toString().toLowerCase() !=
                            'rejected');
                  }).toList();

                  if (pendingWorkers.isEmpty) {
                    return _EmptyStateCard(
                      icon: Icons.check_circle_outline,
                      title: 'No pending worker registrations',
                      detail: 'All registered workers have been reviewed.',
                      color: context.palette.primary,
                    );
                  }

                  return Column(
                    children: pendingWorkers.take(5).map((doc) {
                      final worker = _workerFromDocument(doc);
                      return _PendingWorkerApprovalTile(worker: worker);
                    }).toList(),
                  );
                },
              ),

              const SizedBox(height: 22),

              Text(
                'Quick Actions',
                style: Theme.of(context).textTheme.titleLarge?.copyWith(
                  fontWeight: FontWeight.w800,
                  color: context.palette.textPrimary,
                ),
              ),
              const SizedBox(height: 12),

              GridView.count(
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                crossAxisCount: 2,
                crossAxisSpacing: 10,
                mainAxisSpacing: 10,
                mainAxisExtent: 136,
                children: [
                  _ActionTile(
                    icon: Icons.assignment_outlined,
                    label: 'All Incidents',
                    color: context.palette.primary,
                    onTap: () => Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (_) => const AllReportedIncidentsScreen(),
                      ),
                    ),
                  ),
                  _ActionTile(
                    icon: Icons.content_copy_outlined,
                    label: 'Duplicate Review',
                    color: context.palette.primary,
                    onTap: () => Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (_) => const DuplicateReviewScreen(),
                      ),
                    ),
                  ),
                  _ActionTile(
                    icon: Icons.category_outlined,
                    label: 'Departments',
                    color: context.palette.primary,
                    onTap: () => Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (_) => const DepartmentManagementScreen(),
                      ),
                    ),
                  ),
                  _ActionTile(
                    icon: Icons.groups_outlined,
                    label: 'Workers',
                    color: context.palette.primary,
                    onTap: () => Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (_) => const WorkerManagementScreen(),
                      ),
                    ),
                  ),
                  _ActionTile(
                    icon: Icons.timeline_outlined,
                    label: 'Monitor Progress',
                    color: context.palette.primary,
                    onTap: () => Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (_) => const WorkProgressScreen(),
                      ),
                    ),
                  ),
                  _ActionTile(
                    icon: Icons.bar_chart_outlined,
                    label: 'Statistics',
                    color: context.palette.primary,
                    onTap: () => Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (_) => const AnalyticsScreen(),
                      ),
                    ),
                  ),
                ],
              ),
            ],
          );
        },
      ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _selectedIndex,
        onDestinationSelected: (i) {
          setState(() => _selectedIndex = i);

          if (i == 1) {
            Navigator.push(
              context,
              MaterialPageRoute(
                builder: (_) => const AllReportedIncidentsScreen(),
              ),
            );
          } else if (i == 2) {
            Navigator.push(
              context,
              MaterialPageRoute(builder: (_) => const AdminProfileScreen()),
            );
          }
        },
        destinations: const [
          NavigationDestination(
            icon: Icon(Icons.home_outlined),
            selectedIcon: Icon(Icons.home),
            label: 'Dashboard',
          ),
          NavigationDestination(
            icon: Icon(Icons.assignment_outlined),
            selectedIcon: Icon(Icons.assignment),
            label: 'Incidents',
          ),
          NavigationDestination(
            icon: Icon(Icons.person_outline),
            selectedIcon: Icon(Icons.person),
            label: 'Profile',
          ),
        ],
      ),
    );
  }

  Widget _buildDrawer(UserProfile profile) {
    return Drawer(
      child: SafeArea(
        child: Column(
          children: [
            CivicDrawerHeader(
              name: profile.name,
              email: profile.email.isEmpty
                  ? 'Administrator · CivicPulse'
                  : profile.email,
              role: 'Administrator · CivicPulse',
              imageBytes: profile.imageBytes,
              imageUrl: profile.profileImageUrl,
              avatarRole: profile.role,
            ),
            Expanded(
              child: ListView(
                padding: EdgeInsets.zero,
                children: [
                  const CivicDrawerSectionLabel('Menu'),
                  CivicDrawerTile(
                    icon: Icons.dashboard_outlined,
                    label: 'Dashboard',
                    selected: _selectedIndex == 0,
                    onTap: () {
                      Navigator.pop(context);
                      setState(() => _selectedIndex = 0);
                    },
                  ),
                  CivicDrawerTile(
                    icon: Icons.assignment_outlined,
                    label: 'All Incidents',
                    onTap: () {
                      Navigator.pop(context);
                      Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (_) => const AllReportedIncidentsScreen(),
                        ),
                      );
                    },
                  ),
                  CivicDrawerTile(
                    icon: Icons.groups_outlined,
                    label: 'Worker Management',
                    onTap: () {
                      Navigator.pop(context);
                      Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (_) => const WorkerManagementScreen(),
                        ),
                      );
                    },
                  ),
                  CivicDrawerTile(
                    icon: Icons.category_outlined,
                    label: 'Department Management',
                    onTap: () {
                      Navigator.pop(context);
                      Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (_) => const DepartmentManagementScreen(),
                        ),
                      );
                    },
                  ),
                  CivicDrawerTile(
                    icon: Icons.bar_chart_outlined,
                    label: 'Statistics',
                    onTap: () {
                      Navigator.pop(context);
                      Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (_) => const AnalyticsScreen(),
                        ),
                      );
                    },
                  ),
                  CivicDrawerTile(
                    icon: Icons.person_outline,
                    label: 'Admin Profile',
                    onTap: () {
                      Navigator.pop(context);
                      Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (_) => const AdminProfileScreen(),
                        ),
                      );
                    },
                  ),
                  const CivicDrawerSectionLabel('General'),
                  CivicDrawerTile(
                    icon: Icons.settings_outlined,
                    label: 'Settings',
                    color: Theme.of(context).colorScheme.onSurfaceVariant,
                    onTap: () {
                      Navigator.pop(context);
                      Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (_) => const SettingsScreen(),
                        ),
                      );
                    },
                  ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: CivicDrawerTile(
                icon: Icons.logout,
                label: 'Logout',
                color: Colors.red,
                onTap: () {
                  Navigator.pop(context);
                  _confirmLogout();
                },
              ),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _confirmLogout() async {
    final shouldLogout = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Confirm Logout'),
        content: const Text('Are you sure you want to logout?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Logout'),
          ),
        ],
      ),
    );

    if (shouldLogout == true && mounted) {
      await AuthService.instance.logout();

      if (!mounted) return;

      Navigator.pushAndRemoveUntil(
        context,
        MaterialPageRoute(builder: (_) => const LoginScreen()),
        (route) => false,
      );
    }
  }
}

class _DashboardError extends StatelessWidget {
  final String message;
  final VoidCallback onRetry;

  const _DashboardError({required this.message, required this.onRetry});

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.error_outline, size: 48, color: context.palette.error),
            const SizedBox(height: 12),
            Text(
              'Unable to load reports',
              style: Theme.of(
                context,
              ).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 8),
            Text(
              message,
              textAlign: TextAlign.center,
              style: TextStyle(color: context.palette.textSecondary),
            ),
            const SizedBox(height: 16),
            FilledButton.icon(
              onPressed: onRetry,
              icon: const Icon(Icons.refresh),
              label: const Text('Try Again'),
            ),
          ],
        ),
      ),
    );
  }
}

class _UnauthorizedScreen extends StatelessWidget {
  final String role;
  final String message;
  final VoidCallback onBack;

  const _UnauthorizedScreen({
    required this.role,
    required this.message,
    required this.onBack,
  });

  @override
  Widget build(BuildContext context) {
    final colors = context.palette;

    return Scaffold(
      appBar: AppBar(
        title: Text('$role Access'),
        actions: const [ThemeToggleButton()],
      ),
      body: Center(
        child: Padding(
          padding: const EdgeInsets.all(28),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(Icons.lock_outline, size: 56, color: colors.error),
              const SizedBox(height: 16),
              Text(
                '$role access not authorized',
                textAlign: TextAlign.center,
                style: Theme.of(context).textTheme.titleLarge?.copyWith(
                  fontWeight: FontWeight.w800,
                  color: colors.textPrimary,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                message,
                textAlign: TextAlign.center,
                style: TextStyle(color: colors.textSecondary),
              ),
              const SizedBox(height: 24),
              SizedBox(
                width: double.infinity,
                height: 54,
                child: ElevatedButton(
                  onPressed: onBack,
                  child: const Text('Back to Login'),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _WelcomeCard extends StatelessWidget {
  final UserProfile profile;

  const _WelcomeCard({required this.profile});

  @override
  Widget build(BuildContext context) {
    final colors = context.palette;
    final firstName = profile.name.split(' ').first;

    return Container(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [colors.primary, colors.accent],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(24),
        boxShadow: [
          BoxShadow(
            color: colors.primary.withValues(alpha: 0.28),
            blurRadius: 16,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: Padding(
        padding: const EdgeInsets.all(18),
        child: Row(
          children: [
            ProfileAvatar.fromProfile(
              profile,
              radius: 34,
              backgroundColor: Colors.white.withValues(alpha: 0.25),
              foregroundColor: Colors.white,
            ),
            const SizedBox(width: 16),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Good day, $firstName',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: Theme.of(context).textTheme.titleLarge?.copyWith(
                      fontWeight: FontWeight.w800,
                      color: Colors.white,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _RecentReportTile extends StatelessWidget {
  final LocalIssueReport report;

  const _RecentReportTile({required this.report});

  @override
  Widget build(BuildContext context) {
    final colors = context.palette;
    final statusColor = _statusColor(context, report.status);

    return Card(
      margin: const EdgeInsets.only(bottom: 8),
      child: ListTile(
        leading: CircleAvatar(
          backgroundColor: colors.primaryContainer,
          child: Icon(Icons.report_outlined, color: colors.primary, size: 20),
        ),
        title: Text(
          report.description,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: const TextStyle(fontWeight: FontWeight.w600),
        ),
        subtitle: Text(
          '${report.id} · ${report.category}\n${report.address}',
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
        ),
        trailing: SizedBox(
          width: 92,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
                decoration: BoxDecoration(
                  color: statusColor.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(6),
                  border: Border.all(
                    color: statusColor.withValues(alpha: 0.4),
                    width: 1,
                  ),
                ),
                child: Text(
                  report.status,
                  maxLines: 2,
                  textAlign: TextAlign.center,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 9,
                    fontWeight: FontWeight.w700,
                    color: statusColor,
                  ),
                ),
              ),
            ],
          ),
        ),
        onTap: () => Navigator.push(
          context,
          MaterialPageRoute(
            builder: (_) => AdminIncidentDetailsScreen(report: report),
          ),
        ),
      ),
    );
  }

  Color _statusColor(BuildContext context, String status) =>
      context.palette.statusColor(status);
}

class _ActionTile extends StatelessWidget {
  final IconData icon;
  final String label;
  final Color color;
  final VoidCallback onTap;

  const _ActionTile({
    required this.icon,
    required this.label,
    required this.color,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Card(
      child: InkWell(
        borderRadius: BorderRadius.circular(18),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(icon, color: color, size: 24),
              const SizedBox(height: 6),
              Text(
                label,
                textAlign: TextAlign.center,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontWeight: FontWeight.w700,
                  fontSize: 12,
                  color: context.palette.textPrimary,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _EmptyStateCard extends StatelessWidget {
  final IconData icon;
  final String title;
  final String detail;
  final Color color;

  const _EmptyStateCard({
    required this.icon,
    required this.title,
    required this.detail,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 44, color: color),
            const SizedBox(height: 12),
            Text(
              title,
              style: Theme.of(context).textTheme.titleMedium?.copyWith(
                fontWeight: FontWeight.w800,
                color: context.palette.textPrimary,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              detail,
              textAlign: TextAlign.center,
              style: TextStyle(color: context.palette.textSecondary),
            ),
          ],
        ),
      ),
    );
  }
}

class _PendingApprovalTile extends StatelessWidget {
  final LocalIssueReport report;

  const _PendingApprovalTile({required this.report});

  @override
  Widget build(BuildContext context) {
    final colors = context.palette;

    return Card(
      margin: const EdgeInsets.only(bottom: 8),
      child: ListTile(
        isThreeLine: true,
        leading: CircleAvatar(
          backgroundColor: colors.primaryContainer,
          child: Icon(Icons.report_outlined, color: colors.primary, size: 20),
        ),
        title: Text(
          report.description,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: const TextStyle(fontWeight: FontWeight.w600),
        ),
        subtitle: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              '${report.id} · ${report.category}',
              style: TextStyle(color: colors.textSecondary, fontSize: 12),
            ),
            Text(
              'Worker: ${report.assignedWorkerName ?? report.assignedTo ?? 'Unassigned'}',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(color: colors.textMuted, fontSize: 11),
            ),
            Text(
              'Dept: ${report.department == null ? 'Not assigned' : departmentNameFor(report.department)}',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(color: colors.textMuted, fontSize: 11),
            ),
          ],
        ),
        trailing: SizedBox(
          width: 92,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
                decoration: BoxDecoration(
                  color: colors.primary.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(6),
                  border: Border.all(
                    color: colors.primary.withValues(alpha: 0.4),
                    width: 1,
                  ),
                ),
                child: Text(
                  report.status,
                  maxLines: 2,
                  textAlign: TextAlign.center,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 9,
                    fontWeight: FontWeight.w700,
                    color: colors.primary,
                  ),
                ),
              ),
              const SizedBox(height: 2),
              const Icon(Icons.chevron_right, size: 18),
            ],
          ),
        ),
        onTap: () => Navigator.push(
          context,
          MaterialPageRoute(
            builder: (_) => AdminIncidentDetailsScreen(report: report),
          ),
        ),
      ),
    );
  }
}

class _PendingWorkerApprovalTile extends StatelessWidget {
  final Worker worker;

  const _PendingWorkerApprovalTile({required this.worker});

  @override
  Widget build(BuildContext context) {
    final colors = context.palette;

    return Card(
      margin: const EdgeInsets.only(bottom: 8),
      child: ListTile(
        leading: CircleAvatar(
          backgroundColor: colors.primaryContainer,
          child: Icon(
            Icons.person_add_outlined,
            color: colors.primary,
            size: 20,
          ),
        ),
        title: Text(
          worker.name,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: const TextStyle(fontWeight: FontWeight.w600),
        ),
        subtitle: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              worker.email,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(color: colors.textSecondary, fontSize: 12),
            ),
            Text(
              'Dept: ${worker.department}',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(color: colors.textMuted, fontSize: 11),
            ),
          ],
        ),
        trailing: SizedBox(
          width: 92,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
                decoration: BoxDecoration(
                  color: colors.primary.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(6),
                  border: Border.all(
                    color: colors.primary.withValues(alpha: 0.4),
                    width: 1,
                  ),
                ),
                child: Text(
                  'Pending',
                  style: TextStyle(
                    fontSize: 9,
                    fontWeight: FontWeight.w700,
                    color: colors.primary,
                  ),
                ),
              ),
              const SizedBox(height: 2),
              const Icon(Icons.chevron_right, size: 18),
            ],
          ),
        ),
        onTap: () => Navigator.push(
          context,
          MaterialPageRoute(builder: (_) => const WorkerManagementScreen()),
        ),
      ),
    );
  }
}
