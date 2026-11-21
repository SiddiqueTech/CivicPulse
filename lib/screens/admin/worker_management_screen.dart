import 'package:flutter/material.dart';

import '../../models/worker.dart';
import '../../services/demo_accounts.dart';
import '../../services/demo_civic_store.dart';
import '../../services/user_profile_store.dart';
import '../../theme/app_palette.dart';
import '../../widgets/theme_toggle_button.dart';

/// Admin manages registered worker accounts.
///
/// Shows worker name, email, department, approval status, and task counts.
/// Actions: approve/reject registration, activate/deactivate account.
/// No private credentials are exposed.
class WorkerManagementScreen extends StatefulWidget {
  const WorkerManagementScreen({super.key});

  @override
  State<WorkerManagementScreen> createState() => _WorkerManagementScreenState();
}

class _WorkerManagementScreenState extends State<WorkerManagementScreen> {
  String selectedDept = 'All';

  static const departments = [
    'All',
    'Water',
    'Electricity',
    'Sanitation',
    'Roads & Infrastructure',
    'Gas',
    'Public Safety',
  ];

  @override
  Widget build(BuildContext context) {
    final canPop = ModalRoute.of(context)?.canPop ?? false;
    final store = DemoCivicStore.instance;

    return Scaffold(
      appBar: canPop
          ? AppBar(
              title: const Text('Worker Management'),
            )
          : null,
      body: AnimatedBuilder(
        animation: DemoCivicStore.instance,
        builder: (context, _) {
          final workers = store.workers.where((w) {
            if (selectedDept == 'All') return true;
            return w.department.toLowerCase() == selectedDept.toLowerCase();
          }).toList();

          final pending = store.pendingWorkers.where((w) {
            if (selectedDept == 'All') return true;
            return w.department.toLowerCase() == selectedDept.toLowerCase();
          }).toList();

          return Column(
            children: [
              SizedBox(
                height: 48,
                child: ListView(
                  scrollDirection: Axis.horizontal,
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                  children: departments.map((dept) {
                    final selected = selectedDept == dept;
                    return Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 4),
                      child: ChoiceChip(
                        label: Text(dept),
                        selected: selected,
                        onSelected: (_) => setState(() => selectedDept = dept),
                      ),
                    );
                  }).toList(),
                ),
              ),
              // Pending Workers Section
              if (pending.isNotEmpty) ...[
                Padding(
                  padding: const EdgeInsets.fromLTRB(14, 8, 14, 4),
                  child: Row(
                    children: [
                      Expanded(
                        child: Text(
                          'Pending Worker Approvals',
                          style: Theme.of(context).textTheme.titleMedium?.copyWith(
                                fontWeight: FontWeight.w800,
                                color: context.palette.warning,
                              ),
                        ),
                      ),
                    ],
                  ),
                ),
                ListView.separated(
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  padding: const EdgeInsets.symmetric(horizontal: 14),
                  itemCount: pending.length,
                  separatorBuilder: (_, __) => const SizedBox(height: 8),
                  itemBuilder: (context, index) =>
                      _PendingWorkerTile(worker: pending[index]),
                ),
                const SizedBox(height: 16),
              ],
              // Approved Workers Section
              Expanded(
                child: workers.isEmpty
                    ? const _EmptyState()
                    : ListView.separated(
                        padding: const EdgeInsets.all(14),
                        itemCount: workers.length,
                        separatorBuilder: (_, __) => const SizedBox(height: 8),
                        itemBuilder: (context, index) =>
                            _WorkerTile(worker: workers[index]),
                      ),
              ),
            ],
          );
        },
      ),
    );
  }
}

class _PendingWorkerTile extends StatefulWidget {
  final Worker worker;

  const _PendingWorkerTile({required this.worker});

  @override
  State<_PendingWorkerTile> createState() => _PendingWorkerTileState();
}

class _PendingWorkerTileState extends State<_PendingWorkerTile> {
  @override
  Widget build(BuildContext context) {
    final colors = context.palette;
    final worker = widget.worker;

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                CircleAvatar(
                  backgroundColor: colors.primaryContainer,
                  child: Icon(Icons.engineering_outlined, color: colors.primary, size: 20),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        worker.name,
                        style: const TextStyle(fontWeight: FontWeight.w700),
                      ),
                      Text(
                        worker.email,
                        style: TextStyle(color: colors.textSecondary, fontSize: 12.5),
                      ),
                      Text(
                        worker.department,
                        style: TextStyle(color: colors.textMuted, fontSize: 12),
                      ),
                    ],
                  ),
                ),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                  decoration: BoxDecoration(
                    color: _statusColor(worker.status).withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(6),
                    border: Border.all(
                      color: _statusColor(worker.status).withValues(alpha: 0.4),
                      width: 1,
                    ),
                  ),
                  child: Text(
                    worker.status.toUpperCase(),
                    style: TextStyle(
                      fontSize: 9,
                      fontWeight: FontWeight.w800,
                      color: _statusColor(worker.status),
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 14),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: () => _approveWorker(true),
                    icon: const Icon(Icons.check_circle, color: Colors.green),
                    label: const Text('Approve'),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: Colors.green,
                      side: const BorderSide(color: Colors.green),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: () => _showRejectDialog(),
                    icon: const Icon(Icons.cancel, color: Colors.red),
                    label: const Text('Reject'),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: Colors.red,
                      side: const BorderSide(color: Colors.red),
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _approveWorker(bool approved) async {
    final ok = DemoCivicStore.instance.approvePendingWorker(widget.worker.id);
    // Also update the demo account service approval status
    DemoAccountService.instance.updateWorkerApproval(
      widget.worker.email,
      approved,
    );
    if (!mounted) return;
    if (ok) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'Worker ${approved ? 'approved' : 'rejected'}: ${widget.worker.name}',
          ),
        ),
      );
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Could not update worker approval.')),
      );
    }
  }

  void _showRejectDialog() {
    final reasonController = TextEditingController();
    showDialog(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Reject Worker Registration'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Text(
              'Please provide a reason for rejecting this worker registration.',
            ),
            const SizedBox(height: 12),
            TextField(
              controller: reasonController,
              maxLines: 3,
              decoration: const InputDecoration(
                hintText: 'Reason for rejection',
                border: OutlineInputBorder(),
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: reasonController.text.trim().isEmpty
                ? null
                : () {
                    Navigator.pop(dialogContext);
                    final ok = DemoCivicStore.instance.rejectPendingWorker(
                      widget.worker.id,
                      reason: reasonController.text.trim(),
                    );
                    // Also update the demo account service approval status
                    DemoAccountService.instance.updateWorkerApproval(
                      widget.worker.email,
                      false,
                    );
                    if (!mounted) return;
                    if (ok) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(
                          content: Text(
                            'Worker rejected: ${widget.worker.name}',
                          ),
                        ),
                      );
                    } else {
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(
                          content: Text('Could not reject worker.'),
                        ),
                      );
                    }
                  },
            child: const Text('Reject'),
          ),
        ],
      ),
    );
  }

  Color _statusColor(String status) {
    switch (status) {
      case 'approved':
      case 'active':
        return Colors.green;
      case 'pending':
        return Colors.amber;
      case 'rejected':
        return Colors.red;
      case 'inactive':
        return Colors.grey;
      default:
        return Colors.grey;
    }
  }
}

class _WorkerTile extends StatefulWidget {
  final Worker worker;

  const _WorkerTile({required this.worker});

  @override
  State<_WorkerTile> createState() => _WorkerTileState();
}

class _WorkerTileState extends State<_WorkerTile> {
  @override
  Widget build(BuildContext context) {
    final colors = context.palette;
    final worker = widget.worker;
    final approved = worker.isApproved;

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                CircleAvatar(
                  backgroundColor: colors.primaryContainer,
                  child: Icon(Icons.engineering_outlined, color: colors.primary, size: 20),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        worker.name,
                        style: const TextStyle(fontWeight: FontWeight.w700),
                      ),
                      Text(
                        worker.email,
                        style: TextStyle(color: colors.textSecondary, fontSize: 12.5),
                      ),
                      Text(
                        worker.department,
                        style: TextStyle(color: colors.textMuted, fontSize: 12),
                      ),
                    ],
                  ),
                ),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                  decoration: BoxDecoration(
                    color: _statusColor(worker.status).withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(6),
                    border: Border.all(
                      color: _statusColor(worker.status).withValues(alpha: 0.4),
                      width: 1,
                    ),
                  ),
                  child: Text(
                    worker.status.toUpperCase(),
                    style: TextStyle(
                      fontSize: 9,
                      fontWeight: FontWeight.w800,
                      color: _statusColor(worker.status),
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: _MiniStat(
                    icon: Icons.assignment_outlined,
                    label: 'Assigned',
                    value: '${worker.assignedTaskCount}',
                    color: Colors.amber,
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: _MiniStat(
                    icon: Icons.check_circle_outline,
                    label: 'Completed',
                    value: '${worker.completedTaskCount}',
                    color: Colors.green,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 14),
            if (!approved) ...[
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: () => _approveWorker(true),
                      icon: const Icon(Icons.check_circle, color: Colors.green),
                      label: const Text('Approve'),
                      style: OutlinedButton.styleFrom(
                        foregroundColor: Colors.green,
                        side: const BorderSide(color: Colors.green),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: () => _showRejectDialog(),
                      icon: const Icon(Icons.cancel, color: Colors.red),
                      label: const Text('Reject'),
                      style: OutlinedButton.styleFrom(
                        foregroundColor: Colors.red,
                        side: const BorderSide(color: Colors.red),
                      ),
                    ),
                  ),
                ],
              ),
            ] else ...[
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: worker.isActive ? () => _setActive(false) : null,
                      icon: const Icon(Icons.block, color: Colors.red),
                      label: const Text('Deactivate'),
                      style: OutlinedButton.styleFrom(
                        foregroundColor: Colors.red,
                        side: const BorderSide(color: Colors.red),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: !worker.isActive ? () => _setActive(true) : null,
                      icon: const Icon(Icons.check, color: Colors.green),
                      label: const Text('Activate'),
                      style: OutlinedButton.styleFrom(
                        foregroundColor: Colors.green,
                        side: const BorderSide(color: Colors.green),
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ],
        ),
      ),
    );
  }

  Future<void> _approveWorker(bool approved) async {
    final ok = DemoCivicStore.instance.setWorkerApproval(
      widget.worker.id,
      approved,
    );
    // Also update the demo account service approval status
    DemoAccountService.instance.updateWorkerApproval(
      widget.worker.email,
      approved,
    );
    if (!mounted) return;
    if (ok) {
      // Also update the session profile if the current user is this worker.
      final profile = UserProfileStore.instance.profile;
      if (profile.email == widget.worker.email) {
        UserProfileStore.instance.approveWorker(
          approved: approved,
          department: widget.worker.department,
        );
      }
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'Worker ${approved ? 'approved' : 'rejected'}: ${widget.worker.name}',
          ),
        ),
      );
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Could not update worker approval.')),
      );
    }
  }

  void _showRejectDialog() {
    final reasonController = TextEditingController();
    showDialog(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Reject Worker'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Text(
              'Please provide a reason for rejecting this worker.',
            ),
            const SizedBox(height: 12),
            TextField(
              controller: reasonController,
              maxLines: 3,
              decoration: const InputDecoration(
                hintText: 'Reason for rejection',
                border: OutlineInputBorder(),
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: reasonController.text.trim().isEmpty
                ? null
                : () {
                    Navigator.pop(dialogContext);
                    final ok = DemoCivicStore.instance.setWorkerApproval(
                      widget.worker.id,
                      false,
                    );
                    // Also update the demo account service approval status
                    DemoAccountService.instance.updateWorkerApproval(
                      widget.worker.email,
                      false,
                    );
                    if (!mounted) return;
                    if (ok) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(
                          content: Text(
                            'Worker rejected: ${widget.worker.name}',
                          ),
                        ),
                      );
                    } else {
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(
                          content: Text('Could not reject worker.'),
                        ),
                      );
                    }
                  },
            child: const Text('Reject'),
          ),
        ],
      ),
    );
  }

  Future<void> _setActive(bool active) async {
    final ok = DemoCivicStore.instance.setWorkerActive(widget.worker.id, active);
    if (!mounted) return;
    if (ok) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'Worker ${active ? 'activated' : 'deactivated'}: ${widget.worker.name}',
          ),
        ),
      );
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Could not update worker status.')),
      );
    }
  }

  Color _statusColor(String status) {
    switch (status) {
      case 'approved':
      case 'active':
        return Colors.green;
      case 'pending':
        return Colors.amber;
      case 'rejected':
        return Colors.red;
      case 'inactive':
        return Colors.grey;
      default:
        return Colors.grey;
    }
  }
}

class _MiniStat extends StatelessWidget {
  final IconData icon;
  final String label;
  final String value;
  final Color color;

  const _MiniStat({
    required this.icon,
    required this.label,
    required this.value,
    required this.color,
  });

  @override
  Widget build(BuildContext context) => Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            children: [
              Icon(icon, size: 16, color: color),
              const SizedBox(width: 6),
              Text(
                label,
                style: TextStyle(
                  fontSize: 11,
                  color: context.palette.textMuted,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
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

class _EmptyState extends StatelessWidget {
  const _EmptyState();

  @override
  Widget build(BuildContext context) => Center(
        child: Padding(
          padding: const EdgeInsets.all(28),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(Icons.groups_outlined, size: 56, color: context.palette.primary),
              const SizedBox(height: 16),
              Text(
                'No workers registered',
                textAlign: TextAlign.center,
                style: Theme.of(context).textTheme.titleLarge?.copyWith(
                      fontWeight: FontWeight.w800,
                      color: context.palette.textPrimary,
                    ),
              ),
              const SizedBox(height: 8),
              Text(
                'Workers who sign up will appear here for admin approval.',
                textAlign: TextAlign.center,
                style: TextStyle(color: context.palette.textSecondary),
              ),
            ],
          ),
        ),
      );
}
