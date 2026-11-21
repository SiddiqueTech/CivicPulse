
import 'package:flutter/material.dart';

import '../../models/local_issue_report.dart';
import '../../models/worker.dart';
import '../../services/demo_civic_store.dart';
import '../../theme/app_palette.dart';
import '../../widgets/theme_toggle_button.dart';
import 'incident_details_screen.dart';

/// Admin monitors all assigned and in-progress tasks.
///
/// Filterable by status, worker, department, and category. Tapping a task
/// opens its details.
class WorkProgressScreen extends StatefulWidget {
  const WorkProgressScreen({super.key});

  @override
  State<WorkProgressScreen> createState() => _WorkProgressScreenState();
}

class _WorkProgressScreenState extends State<WorkProgressScreen> {
  String _statusFilter = 'All';
  String _workerFilter = 'All';
  String _departmentFilter = 'All';
  String _categoryFilter = 'All';

  @override
  Widget build(BuildContext context) {
    final store = DemoCivicStore.instance;
    final workers = store.workers.where((w) => w.isApproved).toList();

    return Scaffold(
      appBar: AppBar(
        title: const Text('Monitor Work Progress'),
        actions: const [ThemeToggleButton()],
      ),
      body: Column(
        children: [
          _FilterBar(
            status: _statusFilter,
            worker: _workerFilter,
            department: _departmentFilter,
            category: _categoryFilter,
            workers: workers,
            categories: store.categories,
            onStatusChanged: (v) =>
                setState(() => _statusFilter = v ?? 'All'),
            onWorkerChanged: (v) =>
                setState(() => _workerFilter = v ?? 'All'),
            onDepartmentChanged: (v) =>
                setState(() => _departmentFilter = v ?? 'All'),
            onCategoryChanged: (v) =>
                setState(() => _categoryFilter = v ?? 'All'),
          ),
          Expanded(
            child: AnimatedBuilder(
              animation: DemoCivicStore.instance,
              builder: (context, _) {
                var reports = store.reports.where((r) =>
                r.status == 'Assigned' ||
                    r.status == 'Accepted' ||
                    r.status == 'In progress' ||
                    r.status == 'Submitted for verification').toList();

                if (_statusFilter != 'All') {
                  reports = reports
                      .where((r) => r.status == _statusFilter)
                      .toList();
                }

                if (_workerFilter != 'All') {
                  reports = reports
                      .where((r) =>
                  r.assignedTo == _workerFilter ||
                      r.assignedWorkerName == _workerFilter)
                      .toList();
                }

                if (_departmentFilter != 'All') {
                  reports = reports
                      .where((r) => r.department == _departmentFilter)
                      .toList();
                }

                if (_categoryFilter != 'All') {
                  reports = reports
                      .where((r) => r.category == _categoryFilter)
                      .toList();
                }

                reports.sort(
                        (a, b) => b.createdAt.compareTo(a.createdAt));

                if (reports.isEmpty) {
                  return const _EmptyState();
                }

                return ListView.separated(
                  padding: const EdgeInsets.all(14),
                  itemCount: reports.length,
                  separatorBuilder: (_, __) =>
                  const SizedBox(height: 8),
                  itemBuilder: (context, index) =>
                      _ProgressTile(report: reports[index]),
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}

class _FilterBar extends StatelessWidget {
  final String status;
  final String worker;
  final String department;
  final String category;
  final List<Worker> workers;
  final List<String> categories;
  final ValueChanged<String?> onStatusChanged;
  final ValueChanged<String?> onWorkerChanged;
  final ValueChanged<String?> onDepartmentChanged;
  final ValueChanged<String?> onCategoryChanged;

  const _FilterBar({
    required this.status,
    required this.worker,
    required this.department,
    required this.category,
    required this.workers,
    required this.categories,
    required this.onStatusChanged,
    required this.onWorkerChanged,
    required this.onDepartmentChanged,
    required this.onCategoryChanged,
  });

  @override
  Widget build(BuildContext context) {
    final colors = context.palette;

    return Card(
      margin: EdgeInsets.zero,
      child: Padding(
        padding: const EdgeInsets.all(10),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Row(
              children: [
                Expanded(
                  child: _buildDropdown(
                    context: context,
                    label: 'Task status',
                    icon: Icons.departure_board_outlined,
                    value: status,
                    items: const [
                      'All',
                      'Assigned',
                      'Accepted',
                      'In progress',
                      'Submitted for verification',
                    ],
                    onChanged: onStatusChanged,
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: _buildDropdown(
                    context: context,
                    label: 'Worker',
                    icon: Icons.person_outlined,
                    value: worker,
                    items: [
                      'All',
                      ...workers.map((w) => w.name),
                    ],
                    onChanged: onWorkerChanged,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Row(
              children: [
                Expanded(
                  child: _buildDropdown(
                    context: context,
                    label: 'Department',
                    icon: Icons.work_outlined,
                    value: department,
                    items: [
                      'All',
                      ...DemoCivicStore.defaultCategories,
                    ],
                    onChanged: onDepartmentChanged,
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: _buildDropdown(
                    context: context,
                    label: 'Category',
                    icon: Icons.category_outlined,
                    value: category,
                    items: [
                      'All',
                      ...categories,
                    ],
                    onChanged: onCategoryChanged,
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildDropdown({
    required BuildContext context,
    required String label,
    required IconData icon,
    required String value,
    required List<String> items,
    required ValueChanged<String?> onChanged,
  }) {
    final colors = context.palette;

    return DropdownButtonFormField<String>(
      value: items.contains(value) ? value : 'All',
      isExpanded: true,
      isDense: true,
      iconSize: 18,
      style: TextStyle(
        fontSize: 12,
        color: colors.textPrimary,
      ),
      decoration: InputDecoration(
        labelText: label,
        labelStyle: const TextStyle(fontSize: 11),
        prefixIcon: Icon(icon, size: 16),
        prefixIconConstraints: const BoxConstraints(
          minWidth: 30,
          minHeight: 36,
        ),
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 6,
          vertical: 10,
        ),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(10),
          borderSide: BorderSide(color: colors.borderStrong),
        ),
      ),
      items: items
          .map(
            (item) => DropdownMenuItem<String>(
          value: item,
          child: Text(
            item,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(fontSize: 11),
          ),
        ),
      )
          .toList(),
      onChanged: onChanged,
    );
  }
}

class _ProgressTile extends StatelessWidget {
  final LocalIssueReport report;

  const _ProgressTile({required this.report});

  @override
  Widget build(BuildContext context) {
    final colors = context.palette;
    final statusColor = _statusColor(report.status);

    return Card(
      child: ListTile(
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 12,
          vertical: 6,
        ),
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
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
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
          ],
        ),
        trailing: SizedBox(
          width: 105,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Container(
                constraints: const BoxConstraints(maxWidth: 105),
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
  const _EmptyState();

  @override
  Widget build(BuildContext context) => Center(
    child: Padding(
      padding: const EdgeInsets.all(28),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            Icons.timeline_outlined,
            size: 56,
            color: context.palette.primary,
          ),
          const SizedBox(height: 16),
          Text(
            'No active tasks',
            textAlign: TextAlign.center,
            style: Theme.of(context).textTheme.titleLarge?.copyWith(
              fontWeight: FontWeight.w800,
              color: context.palette.textPrimary,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            'Assigned, in-progress, and verification-pending tasks will appear here.',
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
