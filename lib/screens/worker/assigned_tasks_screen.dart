import 'package:flutter/material.dart';

import '../../models/local_issue_report.dart';
import '../../services/demo_civic_store.dart';
import '../../services/user_profile_store.dart';
import '../../theme/app_palette.dart';
import '../../widgets/theme_toggle_button.dart';
import 'worker_task_details_screen.dart';

/// Lists tasks assigned to the logged-in worker, filtered by their
/// authorized department. Includes empty, loading and error states.
class AssignedTasksScreen extends StatefulWidget {
  const AssignedTasksScreen({super.key});

  @override
  State<AssignedTasksScreen> createState() => _AssignedTasksScreenState();
}

class _AssignedTasksScreenState extends State<AssignedTasksScreen> {
  String? _statusFilter;

  @override
  Widget build(BuildContext context) {
    final profile = UserProfileStore.instance.profile;
    final isAuthorized = profile.canAccessWorkerScreens;

    if (!isAuthorized) {
      return _UnauthorizedScreen(
        role: 'Worker',
        message:
            'Your worker account is awaiting admin approval before you can '
            'view assigned tasks.',
        onBack: () => Navigator.pop(context),
      );
    }

    final canPop = ModalRoute.of(context)?.canPop ?? false;

    final Widget bodyContent = AnimatedBuilder(
      animation: DemoCivicStore.instance,
      builder: (context, _) {
        final store = DemoCivicStore.instance;
        final dept = profile.department;
        final all = dept == null || dept.isEmpty
            ? store.reports
            : store.tasksForDepartment(dept);

        final filtered = _statusFilter == null || _statusFilter == 'All'
            ? all
            : all.where((r) => r.status == _statusFilter).toList();

        // Sort: most recent first
        filtered.sort((a, b) => b.createdAt.compareTo(a.createdAt));

        if (filtered.isEmpty) {
          return _EmptyState(
            filter: _statusFilter,
            dept: dept,
            onReset: () => setState(() => _statusFilter = null),
          );
        }

        return Column(
          children: [
            _FilterBar(
              current: _statusFilter ?? 'All',
              onChanged: (v) => setState(() => _statusFilter = v ?? 'All'),
              dept: dept,
              total: all.length,
              assigned: all.where((r) => r.status == 'Assigned').length,
              inProgress: all.where((r) => r.status == 'In progress').length,
              submitted: all.where(
                (r) => r.status == 'Submitted for verification',
              ).length,
            ),
            Expanded(
              child: ListView.separated(
                padding: const EdgeInsets.all(14),
                itemCount: filtered.length,
                separatorBuilder: (_, __) => const SizedBox(height: 8),
                itemBuilder: (context, index) =>
                    _TaskTile(report: filtered[index]),
              ),
            ),
          ],
        );
      },
    );

    if (canPop) {
      return Scaffold(
        appBar: AppBar(
          title: const Text('Assigned Tasks'),
          actions: const [ThemeToggleButton()],
        ),
        body: bodyContent,
      );
    }

    return bodyContent;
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
                child: ElevatedButton(onPressed: onBack, child: const Text('Back')),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _FilterBar extends StatelessWidget {
  final String current;
  final ValueChanged<String?> onChanged;
  final String? dept;
  final int total;
  final int assigned;
  final int inProgress;
  final int submitted;

  const _FilterBar({
    required this.current,
    required this.onChanged,
    required this.dept,
    required this.total,
    required this.assigned,
    required this.inProgress,
    required this.submitted,
  });

  @override
  Widget build(BuildContext context) {
    final colors = context.palette;
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: DropdownButtonFormField<String>(
                    value: current,
                    isExpanded: true,
                    decoration: InputDecoration(
                      labelText: 'Filter by status',
                      prefixIcon: const Icon(Icons.filter_list_outlined),
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(12),
                        borderSide: BorderSide(color: colors.borderStrong),
                      ),
                    ),
                    items: <DropdownMenuItem<String>>[
                          const DropdownMenuItem<String>(value: 'All', child: Text('All')),
                          const DropdownMenuItem<String>(value: 'Assigned', child: Text('Assigned')),
                          const DropdownMenuItem<String>(value: 'Accepted', child: Text('Accepted')),
                          const DropdownMenuItem<String>(value: 'In progress', child: Text('In progress')),
                          const DropdownMenuItem<String>(value: 'Submitted for verification', child: Text('Submitted for verification')),
                        ],
                    onChanged: onChanged,
                  ),
                ),
                if (dept != null && dept!.isNotEmpty) ...[
                  const SizedBox(width: 10),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                    decoration: BoxDecoration(
                      color: colors.primaryContainer.withValues(alpha: 0.5),
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(color: colors.primary.withValues(alpha: 0.5)),
                    ),
                    child: Text(
                      'Dept: $dept',
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                        color: colors.primary,
                      ),
                    ),
                  ),
                ],
              ],
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                _MiniStat('Total', total.toString(), colors.primary),
                const SizedBox(width: 12),
                _MiniStat('Assigned', assigned.toString(), Colors.amber),
                const SizedBox(width: 12),
                _MiniStat('In Progress', inProgress.toString(), Colors.blue),
                const SizedBox(width: 12),
                _MiniStat('Awaiting Verify', submitted.toString(), Colors.orange),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _MiniStat extends StatelessWidget {
  final String label;
  final String value;
  final Color color;

  const _MiniStat(this.label, this.value, this.color);

  @override
  Widget build(BuildContext context) => Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            label,
            style: TextStyle(
              fontSize: 11,
              color: context.palette.textMuted,
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            value,
            style: TextStyle(
              fontSize: 15,
              fontWeight: FontWeight.w800,
              color: color,
            ),
          ),
        ],
      );
}

class _TaskTile extends StatelessWidget {
  final LocalIssueReport report;

  const _TaskTile({required this.report});

  @override
  Widget build(BuildContext context) {
    final colors = context.palette;
    return Card(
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
        subtitle: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              '${report.id} · ${report.category}',
              style: TextStyle(color: colors.textSecondary, fontSize: 12.5),
            ),
            Text(
              report.address,
              style: TextStyle(color: colors.textMuted, fontSize: 12),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ],
        ),
        trailing: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
              decoration: BoxDecoration(
                color: _statusColor(report.status).withValues(alpha: 0.12),
                borderRadius: BorderRadius.circular(6),
                border: Border.all(
                  color: _statusColor(report.status).withValues(alpha: 0.4),
                  width: 1,
                ),
              ),
              child: Text(
                report.status,
                style: TextStyle(
                  fontSize: 10,
                  fontWeight: FontWeight.w700,
                  color: _statusColor(report.status),
                ),
              ),
            ),
            const SizedBox(height: 6),
            const Icon(Icons.chevron_right, size: 18),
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

  Color _statusColor(String status) {
    switch (status) {
      case 'Assigned':
        return Colors.amber;
      case 'Accepted':
      case 'In progress':
        return Colors.blue;
      case 'Submitted for verification':
        return Colors.orange;
      case 'Resolved':
        return Colors.green;
      default:
        return Colors.grey;
    }
  }
}

class _EmptyState extends StatelessWidget {
  final String? filter;
  final String? dept;
  final VoidCallback onReset;

  const _EmptyState({
    this.filter,
    this.dept,
    required this.onReset,
  });

  @override
  Widget build(BuildContext context) {
    final colors = context.palette;
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(28),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.task_alt, size: 56, color: colors.primary),
            const SizedBox(height: 16),
            Text(
              filter != null && filter != 'All'
                  ? 'No tasks with status "$filter"'
                  : 'No assigned tasks',
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.titleLarge?.copyWith(
                    fontWeight: FontWeight.w800,
                    color: colors.textPrimary,
                  ),
            ),
            const SizedBox(height: 8),
            Text(
              dept != null && dept!.isNotEmpty
                  ? 'Tasks for the $dept department will appear here.'
                  : 'Verified reports assigned to your department will appear here.',
              textAlign: TextAlign.center,
              style: TextStyle(color: colors.textSecondary),
            ),
            if (filter != null && filter != 'All') ...[
              const SizedBox(height: 16),
              TextButton(onPressed: onReset, child: const Text('Clear filter')),
            ],
          ],
        ),
      ),
    );
  }
}
