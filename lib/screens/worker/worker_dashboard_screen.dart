import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';

import '../../models/city_stats.dart';
import '../../models/local_issue_report.dart';
import '../../services/firestore_service.dart';
import '../../services/user_profile_store.dart';
import '../../services/auth_service.dart';
import '../../theme/app_palette.dart';
import '../../widgets/theme_toggle_button.dart';
import '../auth/login_screen.dart';
import '../shared/app_screens.dart';
import '../settings/settings_screen.dart';
import 'assigned_tasks_screen.dart';
import 'worker_profile_screen.dart';
import 'worker_task_details_screen.dart';

/// Professional Worker Dashboard connected to Cloud Firestore and Firebase Auth.
class WorkerDashboardScreen extends StatefulWidget {
  const WorkerDashboardScreen({super.key});

  @override
  State<WorkerDashboardScreen> createState() => _WorkerDashboardScreenState();
}

class _WorkerDashboardScreenState extends State<WorkerDashboardScreen> {
  int _selectedIndex = 0;

  DateTime _safeDate(dynamic value) {
    if (value is Timestamp) return value.toDate();
    if (value is DateTime) return value;
    if (value is String) return DateTime.tryParse(value) ?? DateTime.now();
    return DateTime.now();
  }

  String? _safeString(dynamic value) {
    if (value == null) return null;
    final s = value.toString().trim();
    return s.isEmpty ? null : s;
  }

  Map<String, dynamic> _safeMap(dynamic value) {
    if (value is Map<String, dynamic>) return value;
    if (value is Map) return Map<String, dynamic>.from(value);
    return <String, dynamic>{};
  }

  LocalIssueReport _reportFromDoc(DocumentSnapshot doc) {
    final data = _safeMap(doc.data());
    final location = _safeMap(data['location']);
    final assignedWorkerId =
        _safeString(data['assignedWorkerId']) ?? _safeString(data['assignedTo']);

    return LocalIssueReport(
      id: _safeString(data['reportId']) ?? doc.id,
      category: _safeString(data['category']) ?? 'Uncategorized',
      description: _safeString(data['description']) ?? '',
      address: _safeString(location['address'] ?? data['address']) ??
          'Address not available',
      createdAt: _safeDate(data['createdAt']),
      status: _safeString(data['status']) ?? 'Reported',
      assignedTo: assignedWorkerId,
      assignedWorkerName: _safeString(data['assignedWorkerName']) ??
          (assignedWorkerId != null ? 'Worker' : null),
      department: _safeString(data['departmentId'] ?? data['department']),
      priority: _safeString(data['priority']),
      completionNote: _safeString(data['completionNote']),
      completedAt:
          data['completedAt'] != null ? _safeDate(data['completedAt']) : null,
      verifiedBy: _safeString(data['verifiedBy']),
      verifiedAt:
          data['verifiedAt'] != null ? _safeDate(data['verifiedAt']) : null,
      rejectionReason: _safeString(data['rejectionReason']),
      citizenName: _safeString(data['citizenName']),
      citizenEmail: _safeString(data['citizenEmail']),
      citizenId: _safeString(data['citizenId']),
    );
  }

  @override
  Widget build(BuildContext context) {
    final profile = UserProfileStore.instance.profile;
    final isAuthorized = profile.canAccessWorkerScreens;

    if (!isAuthorized) {
      return _UnauthorizedScreen(
        role: 'Worker',
        message:
            'Your worker account is awaiting admin approval. You will be able '
            'to access assigned tasks after approval.',
        onBack: () => Navigator.pushAndRemoveUntil(
          context,
          MaterialPageRoute(builder: (_) => const LoginScreen()),
          (route) => false,
        ),
      );
    }

    final String? userId = FirebaseAuth.instance.currentUser?.uid;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Worker Dashboard'),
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
      drawer: Drawer(
        child: SafeArea(
          child: Column(
            children: [
              UserAccountsDrawerHeader(
                accountName: Text(
                  profile.name,
                  style: const TextStyle(fontWeight: FontWeight.bold),
                ),
                accountEmail: Text(
                  '${profile.email}\nDept: ${profile.department ?? 'Unassigned'}',
                ),
                currentAccountPicture: CircleAvatar(
                  backgroundImage: profile.imageBytes != null
                      ? MemoryImage(profile.imageBytes!)
                      : const AssetImage('assets/profile.jpg'),
                ),
                decoration: BoxDecoration(
                  color: Theme.of(context).colorScheme.primary,
                ),
              ),
              ListTile(
                leading: const Icon(Icons.dashboard_outlined),
                title: const Text('Dashboard'),
                onTap: () {
                  Navigator.pop(context);
                  setState(() => _selectedIndex = 0);
                },
              ),
              ListTile(
                leading: const Icon(Icons.assignment_outlined),
                title: const Text('Assigned Tasks'),
                onTap: () {
                  Navigator.pop(context);
                  setState(() => _selectedIndex = 1);
                },
              ),
              ListTile(
                leading: const Icon(Icons.person_outline),
                title: const Text('Worker Profile'),
                onTap: () {
                  Navigator.pop(context);
                  setState(() => _selectedIndex = 2);
                },
              ),
              const Divider(),
              ListTile(
                leading: const Icon(Icons.settings_outlined),
                title: const Text('Settings'),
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
              ListTile(
                leading: const Icon(Icons.logout, color: Colors.red),
                title: const Text(
                  'Logout',
                  style: TextStyle(color: Colors.red),
                ),
                onTap: () {
                  Navigator.pop(context);
                  _confirmLogout();
                },
              ),
            ],
          ),
        ),
      ),
      body: Builder(
        builder: (context) {
          if (_selectedIndex == 1) {
            return const AssignedTasksScreen();
          }

          if (_selectedIndex == 2) {
            return const WorkerProfileScreen();
          }

          final dept = profile.department ?? 'Unassigned';

          final workerStream = userId != null
              ? FirestoreService.instance.getReportsByWorker(userId)
              : const Stream<QuerySnapshot>.empty();

          return StreamBuilder<QuerySnapshot>(
            stream: workerStream,
            builder: (context, workerSnap) {
              final workerDocs = workerSnap.data?.docs ?? [];
              final workerTasks = workerDocs.map(_reportFromDoc).toList();

              // Sort in memory by createdAt descending
              workerTasks.sort((a, b) => b.createdAt.compareTo(a.createdAt));

              final myTotal = workerTasks.length;
              final myAssigned = workerTasks
                  .where((r) => r.status == 'Assigned' || r.status == 'Accepted')
                  .length;
              final myInProgress = workerTasks
                  .where((r) => r.status == 'In progress')
                  .length;
              final myPendingApproval = workerTasks
                  .where((r) => r.status == 'Submitted for verification')
                  .length;
              final myCompleted = workerTasks
                  .where((r) => r.status == 'Resolved')
                  .length;

              return StreamBuilder<DocumentSnapshot>(
                stream: FirestoreService.instance.getCityStatsStream(),
                builder: (context, statsSnap) {
                  final hasStatsError = statsSnap.hasError;
                  final isStatsLoading =
                      statsSnap.connectionState == ConnectionState.waiting &&
                          !statsSnap.hasData;
                  final cityStats = statsSnap.hasData
                      ? CityStats.fromFirestore(statsSnap.data!)
                      : CityStats.empty();
                  final deptStats = cityStats.statsForDepartment(dept);

                  String fmtDept(int value) {
                    if (isStatsLoading) return '...';
                    if (hasStatsError ||
                        (statsSnap.hasData && !statsSnap.data!.exists)) {
                      return '-';
                    }
                    return '$value';
                  }

                  final deptTotal = fmtDept(deptStats.total);
                  final deptAssigned = fmtDept(deptStats.assigned);
                  final deptInProgress = fmtDept(deptStats.inProgress);
                  final deptPendingApproval =
                      fmtDept(deptStats.submittedForVerification);
                  final deptResolved = fmtDept(deptStats.resolved);

                  return ListView(
                    padding: const EdgeInsets.all(16),
                    children: [
                      _WelcomeCard(
                        name: profile.name,
                        department: dept,
                        imageBytes: profile.imageBytes,
                      ),
                      const SizedBox(height: 18),
                      Text(
                        'Task Overview',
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
                        childAspectRatio: 1.5,
                        children: [
                          _StatCard(
                            value: '$myTotal',
                            label: 'My Assigned Tasks',
                            icon: Icons.assignment_outlined,
                            color: context.palette.primary,
                          ),
                          _StatCard(
                            value: '$myAssigned',
                            label: 'Pending Tasks',
                            icon: Icons.pending_outlined,
                            color: Colors.amber,
                          ),
                          _StatCard(
                            value: '$myInProgress',
                            label: 'In Progress',
                            icon: Icons.timelapse_outlined,
                            color: context.palette.info,
                          ),
                          _StatCard(
                            value: '$myPendingApproval',
                            label: 'Pending Approval',
                            icon: Icons.hourglass_bottom_outlined,
                            color: context.palette.warning,
                          ),
                          _StatCard(
                            value: '$myCompleted',
                            label: 'Completed',
                            icon: Icons.check_circle_outline,
                            color: context.palette.success,
                          ),
                        ],
                      ),
                      const SizedBox(height: 22),

                      // Department Overview Section
                      Text(
                        'Department Overview ($dept)',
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
                        childAspectRatio: 1.6,
                        children: [
                          _StatCard(
                            value: '$deptTotal',
                            label: 'Dept. Total Issues',
                            icon: Icons.assignment_outlined,
                            color: context.palette.primary,
                          ),
                          _StatCard(
                            value: '$deptAssigned',
                            label: 'Dept. Assigned',
                            icon: Icons.pending_outlined,
                            color: Colors.amber,
                          ),
                          _StatCard(
                            value: '$deptInProgress',
                            label: 'Dept. In Progress',
                            icon: Icons.timelapse_outlined,
                            color: context.palette.info,
                          ),
                          _StatCard(
                            value: '$deptPendingApproval',
                            label: 'Dept. Pending Approval',
                            icon: Icons.hourglass_bottom_outlined,
                            color: context.palette.warning,
                          ),
                          _StatCard(
                            value: '$deptResolved',
                            label: 'Dept. Resolved',
                            icon: Icons.check_circle_outline,
                            color: context.palette.success,
                          ),
                        ],
                      ),
                      const SizedBox(height: 24),

                      // My Assigned Tasks Section
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              'My Assigned Tasks',
                              style: Theme.of(context)
                                  .textTheme
                                  .titleMedium
                                  ?.copyWith(
                                    fontWeight: FontWeight.bold,
                                    color: context.palette.textPrimary,
                                  ),
                            ),
                          ),
                          TextButton(
                            onPressed: () => Navigator.push(
                              context,
                              MaterialPageRoute(
                                builder: (_) => const AssignedTasksScreen(),
                              ),
                            ),
                            child: const Text('View all'),
                          ),
                        ],
                      ),
                      const SizedBox(height: 10),
                      if (workerTasks.isEmpty)
                        _EmptyStateCard(
                          icon: Icons.task_alt,
                          title: 'No assigned tasks',
                          detail:
                              'Verified reports assigned to you will appear here.',
                          color: context.palette.primary,
                        )
                      else
                        Column(
                          children: workerTasks
                              .take(4)
                              .map((r) => _RecentTaskCard(report: r))
                              .toList(),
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
                      Row(
                        children: [
                          Expanded(
                            child: _ActionTile(
                              icon: Icons.assignment_outlined,
                              label: 'Assigned Tasks',
                              color: context.palette.primary,
                              onTap: () => Navigator.push(
                                context,
                                MaterialPageRoute(
                                  builder: (_) => const AssignedTasksScreen(),
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: _ActionTile(
                              icon: Icons.notifications_outlined,
                              label: 'Notifications',
                              color: context.palette.info,
                              onTap: () => Navigator.push(
                                context,
                                MaterialPageRoute(
                                  builder: (_) => const NotificationsScreen(),
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ],
                  );
                },
              );
            },
          );
        },
      ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _selectedIndex,
        onDestinationSelected: (i) => setState(() => _selectedIndex = i),
        destinations: const [
          NavigationDestination(
            icon: Icon(Icons.home_outlined),
            selectedIcon: Icon(Icons.home),
            label: 'Dashboard',
          ),
          NavigationDestination(
            icon: Icon(Icons.assignment_outlined),
            selectedIcon: Icon(Icons.assignment),
            label: 'Tasks',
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
                height: 50,
                child: ElevatedButton(
                  onPressed: onBack,
                  child: const Text('Go to Login'),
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
  final String name;
  final String department;
  final Uint8List? imageBytes;

  const _WelcomeCard({
    required this.name,
    required this.department,
    this.imageBytes,
  });

  @override
  Widget build(BuildContext context) {
    final colors = context.palette;
    final firstName = name.split(' ').first;

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(18),
        child: Row(
          children: [
            CircleAvatar(
              radius: 34,
              backgroundColor: colors.primaryContainer,
              backgroundImage: imageBytes != null
                  ? MemoryImage(imageBytes!)
                  : const AssetImage('assets/profile.jpg'),
              child: null,
            ),
            const SizedBox(width: 16),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Good day, $firstName',
                    style: Theme.of(context).textTheme.titleLarge?.copyWith(
                          fontWeight: FontWeight.w800,
                          color: colors.textPrimary,
                        ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'Department: $department',
                    style: TextStyle(
                      color: colors.textSecondary,
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    'Tap a task card to view and update its status.',
                    style: TextStyle(
                      color: colors.textMuted,
                      fontSize: 12,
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

class _StatCard extends StatelessWidget {
  final String value;
  final String label;
  final IconData icon;
  final Color color;

  const _StatCard({
    required this.value,
    required this.label,
    required this.icon,
    required this.color,
  });

  @override
  Widget build(BuildContext context) => Card(
        child: Padding(
          padding: const EdgeInsets.all(10),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(icon, color: color, size: 18),
              const SizedBox(height: 3),
              Text(
                value,
                style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                      fontSize: 22,
                      fontWeight: FontWeight.w800,
                      color: color,
                    ),
              ),
              const SizedBox(height: 2),
              Text(
                label,
                style: TextStyle(
                  fontSize: 10,
                  color: context.palette.textSecondary,
                  fontWeight: FontWeight.w600,
                ),
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
              ),
            ],
          ),
        ),
      );
}

class _RecentTaskCard extends StatelessWidget {
  final LocalIssueReport report;

  const _RecentTaskCard({required this.report});

  @override
  Widget build(BuildContext context) {
    final colors = context.palette;

    return Card(
      margin: const EdgeInsets.only(bottom: 8),
      child: ListTile(
        leading: CircleAvatar(
          backgroundColor: colors.primaryContainer,
          child: Icon(
            Icons.report_outlined,
            color: colors.primary,
            size: 20,
          ),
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
        trailing: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Container(
              padding: const EdgeInsets.symmetric(
                horizontal: 8,
                vertical: 4,
              ),
              decoration: BoxDecoration(
                color: _statusColor(context, report.status)
                    .withValues(alpha: 0.12),
                borderRadius: BorderRadius.circular(6),
                border: Border.all(
                  color: _statusColor(context, report.status)
                      .withValues(alpha: 0.4),
                  width: 1,
                ),
              ),
              child: Text(
                report.status,
                style: TextStyle(
                  fontSize: 10,
                  fontWeight: FontWeight.w700,
                  color: _statusColor(context, report.status),
                ),
              ),
            ),
          ],
        ),
        onTap: () => Navigator.push(
          context,
          MaterialPageRoute(
            builder: (_) => WorkerTaskDetailsScreen(report: report),
          ),
        ),
      ),
    );
  }

  Color _statusColor(BuildContext context, String status) {
    switch (status) {
      case 'Assigned':
        return Colors.amber;
      case 'Accepted':
      case 'In progress':
        return context.palette.info;
      case 'Submitted for verification':
        return context.palette.warning;
      case 'Resolved':
        return context.palette.success;
      default:
        return context.palette.textMuted;
    }
  }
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
  Widget build(BuildContext context) => Card(
        child: InkWell(
          borderRadius: BorderRadius.circular(14),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(icon, color: color, size: 28),
                const SizedBox(height: 10),
                Text(
                  label,
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontWeight: FontWeight.w700,
                    fontSize: 13,
                    color: context.palette.textPrimary,
                  ),
                ),
              ],
            ),
          ),
        ),
      );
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
  Widget build(BuildContext context) => Card(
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
