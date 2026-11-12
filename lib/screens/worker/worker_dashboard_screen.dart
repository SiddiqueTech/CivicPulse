import 'dart:typed_data';

import 'package:flutter/material.dart';

import '../../models/local_issue_report.dart';
import '../../services/demo_civic_store.dart';
import '../../services/user_profile_store.dart';
import '../../theme/app_palette.dart';
import '../../widgets/theme_toggle_button.dart';
import '../auth/login_screen.dart';
import '../settings/settings_screen.dart';
import '../shared/app_screens.dart';
import 'assigned_tasks_screen.dart';
import 'worker_profile_screen.dart';
import 'worker_task_details_screen.dart';

/// Professional Worker Dashboard.
///
/// Shows the logged-in worker's name, profile picture, department, task
/// statistics, recent assigned tasks, and quick actions. Statistics are
/// computed from the live [DemoCivicStore] data — no hard-coded numbers.
class WorkerDashboardScreen extends StatefulWidget {
  const WorkerDashboardScreen({super.key});

  @override
  State<WorkerDashboardScreen> createState() => _WorkerDashboardScreenState();
}

class _WorkerDashboardScreenState extends State<WorkerDashboardScreen> {
  int _selectedIndex = 0;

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
              AnimatedBuilder(
                animation: UserProfileStore.instance,
                builder: (context, _) {
                  final p = UserProfileStore.instance.profile;
                  return UserAccountsDrawerHeader(
                    accountName: Text(p.name, style: const TextStyle(fontWeight: FontWeight.bold)),
                    accountEmail: Text('${p.email}\nDept: ${p.department ?? 'Unassigned'}'),
                    currentAccountPicture: CircleAvatar(
                      backgroundColor: Theme.of(context).colorScheme.primaryContainer,
                      backgroundImage: p.imageBytes != null
                          ? MemoryImage(p.imageBytes!)
                          : null,
                      child: p.imageBytes == null
                          ? Icon(Icons.person, size: 36, color: Theme.of(context).colorScheme.primary)
                          : null,
                    ),
                    decoration: BoxDecoration(color: Theme.of(context).colorScheme.primary),
                  );
                },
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
                  Navigator.push(context, MaterialPageRoute(builder: (_) => const SettingsScreen()));
                },
              ),
              ListTile(
                leading: const Icon(Icons.logout, color: Colors.red),
                title: const Text('Logout', style: TextStyle(color: Colors.red)),
                onTap: () {
                  Navigator.pop(context);
                  UserProfileStore.instance.updateProfile(
                    name: 'CivicPulse Citizen',
                    email: 'citizen@civicpulse.app',
                    role: 'Citizen',
                    workerApproved: false,
                    adminAuthorized: false,
                    clearImage: true,
                  );
                  Navigator.pushAndRemoveUntil(
                    context,
                    MaterialPageRoute(builder: (_) => const LoginScreen()),
                    (route) => false,
                  );
                },
              ),
            ],
          ),
        ),
      ),
      body: AnimatedBuilder(
        animation: DemoCivicStore.instance,
        builder: (context, _) {
          if (_selectedIndex == 1) return const AssignedTasksScreen();
          if (_selectedIndex == 2) return const WorkerProfileScreen();

          final store = DemoCivicStore.instance;
          final dept = profile.department;
          final allTasks = dept == null || dept.isEmpty
              ? store.reports
              : store.tasksForDepartment(dept);

          final assigned = allTasks.where((r) => r.status == 'Assigned').length;
          final inProgress =
              allTasks.where((r) => r.status == 'In progress').length;
          final completed =
              allTasks.where((r) => r.status == 'Submitted for verification').length;
          final resolved = allTasks.where((r) => r.status == 'Resolved').length;

          final recentTasks = allTasks
              .where((r) =>
                  r.status != 'Resolved' && r.status != 'Rejected')
              .take(4)
              .toList();

          return ListView(
            padding: const EdgeInsets.all(16),
            children: [
              _WelcomeCard(
                name: profile.name,
                department: dept ?? 'Not assigned',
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
                childAspectRatio: 1.75,
                children: [
                  _StatCard(
                    value: '${store.totalReports}',
                    label: 'Total Reports',
                    icon: Icons.receipt_long_outlined,
                    color: context.palette.primary,
                  ),
                  _StatCard(
                    value: '$assigned',
                    label: 'Assigned',
                    icon: Icons.assignment_outlined,
                    color: Colors.amber,
                  ),
                  _StatCard(
                    value: '$inProgress',
                    label: 'In Progress',
                    icon: Icons.timelapse_outlined,
                    color: context.palette.info,
                  ),
                  _StatCard(
                    value: '$completed',
                    label: 'Awaiting Verification',
                    icon: Icons.hourglass_bottom_outlined,
                    color: context.palette.warning,
                  ),
                  _StatCard(
                    value: '$resolved',
                    label: 'Resolved',
                    icon: Icons.check_circle_outline,
                    color: context.palette.success,
                  ),
                ],
              ),
              const SizedBox(height: 22),
              Row(
                children: [
                  Expanded(
                    child: Text(
                      'Recent Assigned Tasks',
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
                        builder: (_) => const AssignedTasksScreen(),
                      ),
                    ),
                    child: const Text('View all'),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              if (recentTasks.isEmpty)
                _EmptyStateCard(
                  icon: Icons.task_alt,
                  title: 'No assigned tasks',
                  detail:
                      'Verified reports assigned to your department will appear here.',
                  color: context.palette.primary,
                )
              else
                Column(
                  children: recentTasks.map((r) => _RecentTaskCard(report: r)).toList(),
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
                  : null,
              child: imageBytes == null
                  ? Icon(Icons.person, size: 34, color: colors.primary)
                  : null,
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
          padding: const EdgeInsets.all(14),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(icon, color: color, size: 20),
              const SizedBox(height: 6),
              Text(
                value,
                style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                      fontWeight: FontWeight.w800,
                      color: color,
                    ),
              ),
              const SizedBox(height: 2),
              Text(
                label,
                style: TextStyle(
                  fontSize: 11,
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
        trailing: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
              decoration: BoxDecoration(
                color: _statusColor(context, report.status)
                    .withValues(alpha: 0.12),
                borderRadius: BorderRadius.circular(6),
                border: Border.all(
                  color: _statusColor(context, report.status).withValues(alpha: 0.4),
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
