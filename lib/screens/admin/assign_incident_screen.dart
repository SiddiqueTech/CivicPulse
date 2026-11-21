import 'package:flutter/material.dart';

import '../../models/local_issue_report.dart';
import '../../models/worker.dart';
import '../../services/demo_civic_store.dart';
import '../../theme/app_palette.dart';
import '../../widgets/theme_toggle_button.dart';

/// Admin assigns a verified incident to a suitable worker.
///
/// Workers are filtered by department matching the incident's department.
/// Current workload is shown. Only approved workers can be assigned.
class AssignIncidentScreen extends StatefulWidget {
  const AssignIncidentScreen({super.key, required this.report});

  final LocalIssueReport report;

  @override
  State<AssignIncidentScreen> createState() => _AssignIncidentScreenState();
}

class _AssignIncidentScreenState extends State<AssignIncidentScreen> {
  Worker? _selectedWorker;

  @override
  Widget build(BuildContext context) {
    final store = DemoCivicStore.instance;
    final dept = widget.report.department ?? widget.report.category;
    final eligible = store.eligibleWorkers(department: dept);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Assign Incident to Worker'),
        actions: const [ThemeToggleButton()],
      ),
      body: SingleChildScrollView(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _IncidentSummary(report: widget.report, dept: dept),
            const SizedBox(height: 16),
            if (eligible.isEmpty)
              const _NoWorkersScreen()
            else
              SizedBox(
                height: 300,
                child: _WorkerList(
                  workers: eligible,
                  selected: _selectedWorker,
                  onSelect: (w) => setState(() => _selectedWorker = w),
                ),
              ),
            const SizedBox(height: 16),
            _AssignBar(
              selected: _selectedWorker,
              dept: dept,
              onAssign: () => _assign(),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _assign() async {
    if (_selectedWorker == null) return;
    final ok = DemoCivicStore.instance.assign(
      widget.report,
      _selectedWorker!,
      actor: 'Admin',
    );
    if (!mounted) return;
    if (ok) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Assigned to ${_selectedWorker!.name}'),
        ),
      );
      Navigator.popUntil(context, (route) => route.isFirst);
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Assignment failed — worker may not be eligible.'),
        ),
      );
    }
  }
}

class _IncidentSummary extends StatelessWidget {
  final LocalIssueReport report;
  final String dept;

  const _IncidentSummary({required this.report, required this.dept});

  @override
  Widget build(BuildContext context) {
    final colors = context.palette;
    return Card(
      margin: const EdgeInsets.all(0),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Incident',
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w800,
                letterSpacing: 1,
                color: colors.primary,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              report.description,
              style: Theme.of(context).textTheme.titleLarge?.copyWith(
                    fontWeight: FontWeight.w800,
                    color: colors.textPrimary,
                  ),
            ),
            const SizedBox(height: 12),
            _DetailRow(
              icon: Icons.category_outlined,
              label: 'Category',
              value: report.category,
            ),
            _DetailRow(
              icon: Icons.location_on_outlined,
              label: 'Location',
              value: report.address,
            ),
            _DetailRow(
              icon: Icons.work_outline,
              label: 'Department',
              value: dept,
            ),
            _DetailRow(
              icon: Icons.departure_board_outlined,
              label: 'Status',
              value: report.status,
            ),
          ],
        ),
      ),
    );
  }
}

class _WorkerList extends StatelessWidget {
  final List<Worker> workers;
  final Worker? selected;
  final ValueChanged<Worker> onSelect;

  const _WorkerList({
    required this.workers,
    required this.selected,
    required this.onSelect,
  });

  @override
  Widget build(BuildContext context) {
    final colors = context.palette;
    return ListView.separated(
      padding: const EdgeInsets.all(14),
      itemCount: workers.length,
      separatorBuilder: (_, __) => const SizedBox(height: 8),
      itemBuilder: (context, index) {
        final w = workers[index];
        final isSelected = selected?.id == w.id;
        return Card(
          color: isSelected ? colors.primaryContainer.withValues(alpha: 0.3) : null,
          child: InkWell(
            borderRadius: BorderRadius.circular(12),
            onTap: () => onSelect(w),
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Row(
                children: [
                  CircleAvatar(
                    backgroundColor: colors.primaryContainer,
                    child: Icon(
                      Icons.engineering_outlined,
                      color: colors.primary,
                      size: 20,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          w.name,
                          style: const TextStyle(fontWeight: FontWeight.w700),
                        ),
                        Text(
                          w.email,
                          style: TextStyle(color: colors.textSecondary, fontSize: 12.5),
                        ),
                        Text(
                          w.department,
                          style: TextStyle(color: colors.textMuted, fontSize: 12),
                        ),
                      ],
                    ),
                  ),
                  Column(
                    children: [
                      Text(
                        '${w.assignedTaskCount}',
                        style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w800,
                          color: isSelected ? colors.primary : colors.textPrimary,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        'tasks',
                        style: TextStyle(fontSize: 11, color: colors.textMuted),
                      ),
                    ],
                  ),
                  if (isSelected)
                    const Icon(Icons.check_circle, color: Colors.green)
                  else
                    const Icon(Icons.chevron_right, size: 18),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}

class _AssignBar extends StatelessWidget {
  final Worker? selected;
  final String dept;
  final VoidCallback onAssign;

  const _AssignBar({
    required this.selected,
    required this.dept,
    required this.onAssign,
  });

  @override
  Widget build(BuildContext context) {
    final colors = context.palette;
    return Card(
      margin: const EdgeInsets.all(0),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    'Target department: $dept',
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                      color: colors.textPrimary,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    selected == null
                        ? 'Select a worker to assign'
                        : 'Assign to ${selected!.name} (${selected!.department})',
                    style: TextStyle(
                      fontSize: 13.5,
                      color: colors.textSecondary,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 12),
            SizedBox(
              height: 48,
              child: ElevatedButton.icon(
                onPressed: selected == null ? null : onAssign,
                icon: const Icon(Icons.assignment_ind_outlined),
                label: const Text('Confirm Assignment'),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _NoWorkersScreen extends StatelessWidget {
  const _NoWorkersScreen();

  @override
  Widget build(BuildContext context) => Center(
        child: Padding(
          padding: const EdgeInsets.all(28),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(Icons.person_off_outlined, size: 56, color: context.palette.textMuted),
              const SizedBox(height: 16),
              Text(
                'No eligible workers',
                textAlign: TextAlign.center,
                style: Theme.of(context).textTheme.titleLarge?.copyWith(
                      fontWeight: FontWeight.w800,
                      color: context.palette.textPrimary,
                    ),
              ),
              const SizedBox(height: 8),
              Text(
                'No approved workers in this department are available for assignment.',
                textAlign: TextAlign.center,
                style: TextStyle(color: context.palette.textSecondary),
              ),
              const SizedBox(height: 22),
              SizedBox(
                width: double.infinity,
                height: 50,
                child: ElevatedButton(
                  onPressed: () => Navigator.pop(context),
                  child: const Text('Back'),
                ),
              ),
            ],
          ),
        ),
      );
}

class _DetailRow extends StatelessWidget {
  final IconData icon;
  final String label;
  final String value;

  const _DetailRow({
    required this.icon,
    required this.label,
    required this.value,
  });

  @override
  Widget build(BuildContext context) {
    final colors = context.palette;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, color: colors.primary, size: 20),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  label,
                  style: TextStyle(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w700,
                    color: colors.textMuted,
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  value,
                  style: TextStyle(
                    fontSize: 14,
                    color: colors.textPrimary,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
