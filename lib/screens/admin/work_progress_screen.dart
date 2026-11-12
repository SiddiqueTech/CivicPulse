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
            onStatusChanged: (v) => setState(() => _statusFilter = v ?? 'All'),
            onWorkerChanged: (v) => setState(() => _workerFilter = v ?? 'All'),
            onDepartmentChanged: (v) => setState(() => _departmentFilter = v ?? 'All'),
            onCategoryChanged: (v) => setState(() => _categoryFilter = v ?? 'All'),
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
                  reports = reports.where((r) => r.status == _statusFilter).toList();
                }
                if (_workerFilter != 'All') {
                  reports = reports.where(
                    (r) => r.assignedTo == _workerFilter ||
                        r.assignedWorkerName == _workerFilter,
                  ).toList();
                }
                if (_departmentFilter != 'All') {
                  reports = reports.where(
                    (r) => r.department == _departmentFilter,
                  ).toList();
                }
                if (_categoryFilter != 'All') {
                  reports = reports.where(
                    (r) => r.category == _categoryFilter,
                  ).toList();
                }

                reports.sort((a, b) => b.createdAt.compareTo(a.createdAt));

                if (reports.isEmpty) {
                  return const _EmptyState();
                }

                return ListView.separated(
                  padding: const EdgeInsets.all(14),
                  itemCount: reports.length,
                  separatorBuilder: (_, __) => const SizedBox(height: 8),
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
      margin: const EdgeInsets.all(0),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: DropdownButtonFormField<String>(
                    value: status,
                    isExpanded: true,
                    decoration: InputDecoration(
                      labelText: 'Task status',
                      prefixIcon: const Icon(Icons.departure_board_outlined, size: 18),
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(10),
                        borderSide: BorderSide(color: colors.borderStrong),
                      ),
                    ),
                    items: const [
                      'All',
                      'Assigned',
                      'Accepted',
                      'In progress',
                      'Submitted for verification',
                    ].map((s) => DropdownMenuItem(value: s, child: Text(s))).toList(),
                    onChanged: onStatusChanged,
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: DropdownButtonFormField<String>(
                    value: worker,
                    isExpanded: true,
                    decoration: InputDecoration(
                      labelText: 'Worker',
                      prefixIcon: const Icon(Icons.person_outlined, size: 18),
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(10),
                        borderSide: BorderSide(color: colors.borderStrong),
                      ),
                    ),
                    items: <DropdownMenuItem<String>>[
                          const DropdownMenuItem<String>(value: 'All', child: Text('All')),
                          ...workers.map((w) => DropdownMenuItem<String>(
                            value: w.name,
                            child: Text(w.name),
                          )),
                        ],
                    onChanged: onWorkerChanged,
                  ),
                ),
            ],
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: DropdownButtonFormField<String>(
                    value: department,
                    isExpanded: true,
                    decoration: InputDecoration(
                      labelText: 'Department',
                      prefixIcon: const Icon(Icons.work_outlined, size: 18),
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(10),
                        borderSide: BorderSide(color: colors.borderStrong),
                      ),
                    ),
                    items: <DropdownMenuItem<String>>[
                          const DropdownMenuItem<String>(value: 'All', child: Text('All')),
                          ...DemoCivicStore.defaultCategories.map(
                            (d) => DropdownMenuItem<String>(
                              value: d,
                              child: Text(d),
                            ),
                          ),
                        ],
                    onChanged: onDepartmentChanged,
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: DropdownButtonFormField<String>(
                    value: category,
                    isExpanded: true,
                    decoration: InputDecoration(
                      labelText: 'Category',
                      prefixIcon: const Icon(Icons.category_outlined, size: 18),
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(10),
                        borderSide: BorderSide(color: colors.borderStrong),
                      ),
                    ),
                    items: <DropdownMenuItem<String>>[
                          const DropdownMenuItem<String>(value: 'All', child: Text('All')),
                          ...categories.map(
                            (c) => DropdownMenuItem<String>(
                              value: c,
                              child: Text(c),
                            ),
                          ),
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
}

class _ProgressTile extends StatelessWidget {
  final LocalIssueReport report;

  const _ProgressTile({required this.report});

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
              'Worker: ${report.assignedWorkerName ?? report.assignedTo ?? 'Unassigned'}',
              style: TextStyle(color: colors.textMuted, fontSize: 12),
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
            builder: (_) => AdminIncidentDetailsScreen(report: report),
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
              Icon(Icons.timeline_outlined, size: 56, color: context.palette.primary),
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
                style: TextStyle(color: context.palette.textSecondary),
              ),
            ],
          ),
        ),
      );
}
