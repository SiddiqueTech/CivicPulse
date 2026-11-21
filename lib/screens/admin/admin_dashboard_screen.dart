
import 'package:flutter/material.dart';

import '../../models/local_issue_report.dart';
import '../../models/worker.dart';
import '../../services/demo_accounts.dart';
import '../../services/demo_civic_store.dart';
import '../../services/user_profile_store.dart';
import '../../theme/app_palette.dart';
import '../../widgets/theme_toggle_button.dart';
import '../auth/login_screen.dart';
import '../shared/app_screens.dart';
import '../settings/settings_screen.dart';
import 'all_reported_incidents_screen.dart';
import 'admin_profile_screen.dart';
import 'analytics_screen.dart';
import 'department_management_screen.dart';
import 'duplicate_review_screen.dart';
import 'incident_details_screen.dart';
import 'worker_management_screen.dart';
import 'work_progress_screen.dart';

/// Professional Admin Dashboard.
///
/// Shows live statistics computed from [DemoCivicStore].
class AdminDashboardScreen extends StatefulWidget {
  const AdminDashboardScreen({super.key});

  @override
  State<AdminDashboardScreen> createState() =>
      _AdminDashboardScreenState();
}

class _AdminDashboardScreenState extends State<AdminDashboardScreen> {
  int _selectedIndex = 0;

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
              MaterialPageRoute(
                builder: (_) => const NotificationsScreen(),
              ),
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
                accountEmail: const Text('Administrator · CivicPulse'),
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
                title: const Text('All Incidents'),
                onTap: () {
                  Navigator.pop(context);
                  setState(() => _selectedIndex = 1);
                },
              ),
              ListTile(
                leading: const Icon(Icons.groups_outlined),
                title: const Text('Worker Management'),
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
              ListTile(
                leading: const Icon(Icons.category_outlined),
                title: const Text('Department Management'),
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
              ListTile(
                leading: const Icon(Icons.bar_chart_outlined),
                title: const Text('Analytics'),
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
              ListTile(
                leading: const Icon(Icons.person_outline),
                title: const Text('Admin Profile'),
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
      body: AnimatedBuilder(
        animation: DemoCivicStore.instance,
        builder: (context, _) {
          if (_selectedIndex == 1) {
            return const AllReportedIncidentsScreen();
          }

          if (_selectedIndex == 2) {
            return const AdminProfileScreen();
          }

          final store = DemoCivicStore.instance;
          final pendingApprovals = store.reports.where(
                (r) => r.status == 'Submitted for verification',
          ).toList();

          return ListView(
            padding: const EdgeInsets.all(16),
            children: [
              _WelcomeCard(profile: profile),
              const SizedBox(height: 18),
              Text(
                'Incident Overview',
                style: Theme.of(context).textTheme.titleLarge?.copyWith(
                  fontWeight: FontWeight.w800,
                  color: context.palette.textPrimary,
                ),
              ),
              const SizedBox(height: 12),

              // Responsive stat cards with increased height.
              GridView.count(
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                crossAxisCount: 2,
                crossAxisSpacing: 10,
                mainAxisSpacing: 10,
                childAspectRatio: 1.35,
                children: [
                  _StatCard(
                    value: '${store.totalReports}',
                    label: 'Total Reports',
                    icon: Icons.receipt_long_outlined,
                    color: context.palette.primary,
                  ),
                  _StatCard(
                    value: '${store.pendingReports}',
                    label: 'Pending Verification',
                    icon: Icons.pending_outlined,
                    color: Colors.amber,
                  ),
                  _StatCard(
                    value: '${store.verifiedReports}',
                    label: 'Verified Incidents',
                    icon: Icons.verified_outlined,
                    color: Colors.blue,
                  ),
                  _StatCard(
                    value: '${store.assignedReports}',
                    label: 'Assigned Tasks',
                    icon: Icons.assignment_outlined,
                    color: context.palette.info,
                  ),
                  _StatCard(
                    value: '${store.inProgressReports}',
                    label: 'In Progress',
                    icon: Icons.timelapse_outlined,
                    color: context.palette.warning,
                  ),
                  _StatCard(
                    value: '${store.submittedForVerificationReports}',
                    label: 'Awaiting Verification',
                    icon: Icons.hourglass_bottom_outlined,
                    color: context.palette.error,
                  ),
                  _StatCard(
                    value: '${store.resolvedReports}',
                    label: 'Resolved',
                    icon: Icons.check_circle_outline,
                    color: context.palette.success,
                  ),
                  _StatCard(
                    value: '${store.rejectedReports}',
                    label: 'Rejected',
                    icon: Icons.cancel_outlined,
                    color: context.palette.error,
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
                        builder: (_) =>
                        const AllReportedIncidentsScreen(),
                      ),
                    ),
                    child: const Text('View all'),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              if (store.reports.isEmpty)
                _EmptyStateCard(
                  icon: Icons.assignment_outlined,
                  title: 'No reports yet',
                  detail:
                  'Submit a report from the citizen flow to see it here.',
                  color: context.palette.primary,
                )
              else
                ...store.reports.take(5).map(
                      (r) => _RecentReportTile(report: r),
                ),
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
                  color: context.palette.warning,
                )
              else
                ...pendingApprovals.take(5).map(
                      (r) => _PendingApprovalTile(report: r),
                ),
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
              if (store.pendingWorkers.isEmpty)
                _EmptyStateCard(
                  icon: Icons.person_add_outlined,
                  title: 'No pending worker registrations',
                  detail:
                  'New worker sign-ups will appear here for admin approval.',
                  color: context.palette.warning,
                )
              else
                ...store.pendingWorkers.take(5).map(
                      (w) => _PendingWorkerApprovalTile(worker: w),
                ),
              const SizedBox(height: 22),
              Row(
                children: [
                  Expanded(
                    child: Text(
                      'Quick Actions',
                      style: Theme.of(context).textTheme.titleLarge?.copyWith(
                        fontWeight: FontWeight.w800,
                        color: context.palette.textPrimary,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),

              // Increased card height for small mobile screens.
              GridView.count(
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                crossAxisCount: 2,
                crossAxisSpacing: 10,
                mainAxisSpacing: 10,
                childAspectRatio: 1.35,
                children: [
                  _ActionTile(
                    icon: Icons.assignment_outlined,
                    label: 'All Incidents',
                    color: context.palette.primary,
                    onTap: () => Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (_) =>
                        const AllReportedIncidentsScreen(),
                      ),
                    ),
                  ),
                  _ActionTile(
                    icon: Icons.content_copy_outlined,
                    label: 'Duplicate Review',
                    color: context.palette.info,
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
                    color: context.palette.warning,
                    onTap: () => Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (_) =>
                        const DepartmentManagementScreen(),
                      ),
                    ),
                  ),
                  _ActionTile(
                    icon: Icons.groups_outlined,
                    label: 'Workers',
                    color: context.palette.success,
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
                    label: 'Analytics',
                    color: context.palette.info,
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
        onDestinationSelected: (i) =>
            setState(() => _selectedIndex = i),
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
      DemoAccountService.instance.logout();
      UserProfileStore.instance.updateProfile(
        name: 'CivicPulse Citizen',
        email: 'citizen@civicpulse.app',
        phone: '+91 XXXXX XXXXX',
        role: 'Citizen',
        workerApproved: false,
        adminAuthorized: false,
        department: null,
        clearImage: true,
      );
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

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(18),
        child: Row(
          children: [
            CircleAvatar(
              radius: 34,
              backgroundColor: colors.primaryContainer,
              backgroundImage: profile.imageBytes != null
                  ? MemoryImage(profile.imageBytes!)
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
                    'Administrator · CivicPulse',
                    style: TextStyle(
                      color: colors.textSecondary,
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    'Review, verify, assign, and resolve community reports.',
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
  Widget build(BuildContext context) {
    return Card(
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
            Flexible(
              child: Text(
                label,
                style: TextStyle(
                  fontSize: 10,
                  color: context.palette.textSecondary,
                  fontWeight: FontWeight.w600,
                ),
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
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
        trailing: SizedBox(
          width: 92,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 6,
                  vertical: 4,
                ),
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
            builder: (_) =>
                AdminIncidentDetailsScreen(report: report),
          ),
        ),
      ),
    );
  }

  Color _statusColor(BuildContext context, String status) {
    switch (status) {
      case 'Reported':
        return Colors.amber;
      case 'Verified':
        return Colors.blue;
      case 'Assigned':
      case 'Accepted':
      case 'In progress':
        return context.palette.info;
      case 'Submitted for verification':
        return Colors.orange;
      case 'Resolved':
        return context.palette.success;
      case 'Rejected':
        return Colors.red;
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
  Widget build(BuildContext context) {
    return Card(
      child: InkWell(
        borderRadius: BorderRadius.circular(14),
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
              style: TextStyle(
                color: context.palette.textSecondary,
              ),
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
        subtitle: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              '${report.id} · ${report.category}',
              style: TextStyle(
                color: colors.textSecondary,
                fontSize: 12,
              ),
            ),
            Text(
              'Worker: ${report.assignedWorkerName ?? report.assignedTo ?? 'Unassigned'}',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                color: colors.textMuted,
                fontSize: 11,
              ),
            ),
            Text(
              'Dept: ${report.department ?? 'Not assigned'}',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                color: colors.textMuted,
                fontSize: 11,
              ),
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
                padding: const EdgeInsets.symmetric(
                  horizontal: 6,
                  vertical: 4,
                ),
                decoration: BoxDecoration(
                  color: Colors.orange.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(6),
                  border: Border.all(
                    color: Colors.orange.withValues(alpha: 0.4),
                    width: 1,
                  ),
                ),
                child: Text(
                  report.status,
                  maxLines: 2,
                  textAlign: TextAlign.center,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 9,
                    fontWeight: FontWeight.w700,
                    color: Colors.orange,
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
            builder: (_) =>
                AdminIncidentDetailsScreen(report: report),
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
              style: TextStyle(
                color: colors.textSecondary,
                fontSize: 12,
              ),
            ),
            Text(
              'Dept: ${worker.department}',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                color: colors.textMuted,
                fontSize: 11,
              ),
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
                padding: const EdgeInsets.symmetric(
                  horizontal: 6,
                  vertical: 4,
                ),
                decoration: BoxDecoration(
                  color: Colors.amber.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(6),
                  border: Border.all(
                    color: Colors.amber.withValues(alpha: 0.4),
                    width: 1,
                  ),
                ),
                child: const Text(
                  'Pending',
                  style: TextStyle(
                    fontSize: 9,
                    fontWeight: FontWeight.w700,
                    color: Colors.amber,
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
            builder: (_) => const WorkerManagementScreen(),
          ),
        ),
      ),
    );
  }
}
