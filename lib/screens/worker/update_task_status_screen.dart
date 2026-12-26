import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';

import '../../models/local_issue_report.dart';
import '../../services/firestore_service.dart';
import '../../services/user_profile_store.dart';
import '../../theme/app_palette.dart';
import '../../widgets/theme_toggle_button.dart';
import 'work_evidence_screen.dart';

/// Lets a worker update the status of an assigned task in Cloud Firestore
/// following the valid lifecycle: Assigned → Accepted → In progress → Submitted for verification.
///
/// Workers cannot mark a task as Resolved — that requires Admin verification.
class UpdateTaskStatusScreen extends StatefulWidget {
  const UpdateTaskStatusScreen({super.key, required this.report});

  final LocalIssueReport report;

  @override
  State<UpdateTaskStatusScreen> createState() => _UpdateTaskStatusScreenState();
}

class _UpdateTaskStatusScreenState extends State<UpdateTaskStatusScreen> {
  bool _updating = false;

  @override
  Widget build(BuildContext context) {
    final profile = UserProfileStore.instance.profile;
    final currentUid = FirebaseAuth.instance.currentUser?.uid;

    final isAssigned =
        widget.report.assignedTo == currentUid ||
        widget.report.assignedTo == profile.name ||
        widget.report.assignedWorkerName == profile.name;

    final current = widget.report;

    if (!isAssigned) {
      return Scaffold(
        appBar: AppBar(
          title: const Text('Update Task Status'),
          actions: const [ThemeToggleButton()],
        ),
        body: _NotAssignedScreen(report: current),
      );
    }

    final nextStatuses = _nextStatusesFor(current.status);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Update Task Status'),
        actions: const [ThemeToggleButton()],
      ),
      body: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          Card(
            child: Padding(
              padding: const EdgeInsets.all(18),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Task',
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w800,
                      letterSpacing: 1,
                      color: context.palette.primary,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    current.description,
                    style: Theme.of(context).textTheme.titleLarge?.copyWith(
                      fontWeight: FontWeight.w800,
                      color: context.palette.textPrimary,
                    ),
                  ),
                  const SizedBox(height: 12),
                  _DetailRow(
                    icon: Icons.departure_board_outlined,
                    label: 'Current Status',
                    value: current.status,
                  ),
                  _DetailRow(
                    icon: Icons.assignment_outlined,
                    label: 'Assigned To',
                    value:
                        current.assignedWorkerName ??
                        current.assignedTo ??
                        'Unassigned',
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 20),
          const _StepLabel('Update status to'),
          const SizedBox(height: 12),
          if (_updating)
            const Center(
              child: Padding(
                padding: EdgeInsets.all(16),
                child: CircularProgressIndicator(),
              ),
            )
          else if (nextStatuses.isEmpty)
            _InfoBox(
              title: 'No further updates available',
              icon: Icons.info_outline,
              color: context.palette.textMuted,
              children: [
                'This task is already in its final state (${current.status}).',
                'Admin verification is required to mark work as Resolved.',
              ],
            )
          else
            ...nextStatuses.map(
              (s) => Card(
                margin: const EdgeInsets.only(bottom: 8),
                child: ListTile(
                  leading: CircleAvatar(
                    backgroundColor: _statusColor(s).withValues(alpha: 0.15),
                    child: Icon(_statusIcon(s), color: _statusColor(s)),
                  ),
                  title: Text(
                    s,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontWeight: FontWeight.w700),
                  ),
                  subtitle: Text(
                    _statusDescription(s),
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                  ),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: _updating ? null : () => _updateTo(current, s),
                ),
              ),
            ),
          if (current.status == 'In progress') ...[
            const SizedBox(height: 18),
            const _StepLabel('Submit completion evidence'),
            const SizedBox(height: 12),
            SizedBox(
              width: double.infinity,
              height: 52,
              child: OutlinedButton.icon(
                onPressed: () => Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (_) => WorkEvidenceScreen(report: current),
                  ),
                ),
                icon: const Icon(Icons.camera_alt_outlined),
                label: const FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text('Add Before / After Photos'),
                ),
              ),
            ),
          ],
          const SizedBox(height: 20),
          _WorkflowBox(current.status),
        ],
      ),
    );
  }

  /// Valid next statuses for a worker (never 'Resolved' — that's admin-only).
  List<String> _nextStatusesFor(String current) {
    switch (current) {
      case 'Assigned':
        return ['Accepted'];
      case 'Accepted':
        // Worker may start work, or submit directly if work is already done.
        return ['In progress', 'Submitted for verification'];
      case 'In progress':
        return ['Submitted for verification'];
      case 'Submitted for verification':
        return const []; // admin verifies to Resolved
      default:
        return const [];
    }
  }

  IconData _statusIcon(String status) {
    switch (status) {
      case 'Accepted':
        return Icons.check_circle_outline;
      case 'In progress':
        return Icons.play_circle_outline;
      case 'Submitted for verification':
        return Icons.hourglass_bottom_outlined;
      default:
        return Icons.arrow_forward;
    }
  }

  Color _statusColor(String status) => AppPalette.light.statusColor(status);

  String _statusDescription(String status) {
    switch (status) {
      case 'Accepted':
        return 'Start working on this task';
      case 'In progress':
        return 'Work is underway';
      case 'Submitted for verification':
        return 'Submit completed work for admin review';
      default:
        return '';
    }
  }

  Future<void> _updateTo(LocalIssueReport report, String status) async {
    if (_updating) return;
    setState(() => _updating = true);
    final profile = UserProfileStore.instance.profile;
    final currentUid = FirebaseAuth.instance.currentUser?.uid ?? '';
    try {
      await FirestoreService.instance.updateReportStatus(
        reportId: report.id,
        newStatus: status,
        changedByUid: currentUid,
        changedByName: profile.name,
        note: 'Worker updated status to $status',
      );
      if (!mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text('Status updated to $status')));
      Navigator.pop(context);
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(FirestoreService.friendlyError(error))),
      );
    } finally {
      if (mounted) setState(() => _updating = false);
    }
  }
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

class _StepLabel extends StatelessWidget {
  final String text;
  const _StepLabel(this.text);

  @override
  Widget build(BuildContext context) {
    final colors = context.palette;
    return Text(
      text,
      style: TextStyle(
        fontSize: 12,
        fontWeight: FontWeight.w800,
        letterSpacing: 1,
        color: colors.primary,
      ),
    );
  }
}

class _InfoBox extends StatelessWidget {
  final String title;
  final IconData icon;
  final Color color;
  final List<String> children;

  const _InfoBox({
    required this.title,
    required this.icon,
    required this.color,
    required this.children,
  });

  @override
  Widget build(BuildContext context) {
    final colors = context.palette;
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(icon, color: color),
                const SizedBox(width: 8),
                Text(
                  title,
                  style: TextStyle(
                    fontWeight: FontWeight.w800,
                    color: colors.textPrimary,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            ...children.map(
              (c) => Padding(
                padding: const EdgeInsets.only(bottom: 6),
                child: Text(
                  '• $c',
                  style: TextStyle(
                    fontSize: 13.5,
                    color: colors.textSecondary,
                    height: 1.5,
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _WorkflowBox extends StatelessWidget {
  final String currentStatus;

  const _WorkflowBox(this.currentStatus);

  @override
  Widget build(BuildContext context) {
    final colors = context.palette;
    final steps = const [
      'Assigned',
      'Accepted',
      'In progress',
      'Submitted for verification',
      'Verified / Resolved (Admin)',
    ];
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Task Lifecycle',
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w800,
                letterSpacing: 1,
                color: colors.primary,
              ),
            ),
            const SizedBox(height: 12),
            for (var i = 0; i < steps.length; i++) ...[
              Row(
                children: [
                  Container(
                    width: 24,
                    height: 24,
                    decoration: BoxDecoration(
                      color: _stepActive(steps[i])
                          ? colors.primary
                          : colors.surfaceAlt,
                      shape: BoxShape.circle,
                      border: Border.all(
                        color: _stepActive(steps[i])
                            ? colors.primary
                            : colors.border,
                        width: 2,
                      ),
                    ),
                    child: Center(
                      child: Icon(
                        _stepActive(steps[i]) ? Icons.check : Icons.circle,
                        size: 12,
                        color: _stepActive(steps[i])
                            ? colors.onPrimary
                            : colors.textMuted,
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      steps[i],
                      style: TextStyle(
                        fontSize: 13.5,
                        fontWeight: _stepActive(steps[i])
                            ? FontWeight.w800
                            : FontWeight.w600,
                        color: _stepActive(steps[i])
                            ? colors.primary
                            : colors.textSecondary,
                      ),
                    ),
                  ),
                ],
              ),
              if (i < steps.length - 1)
                Padding(
                  padding: const EdgeInsets.only(left: 12, top: 4, bottom: 4),
                  child: Icon(
                    Icons.chevron_right,
                    size: 16,
                    color: colors.textMuted,
                  ),
                ),
            ],
            const SizedBox(height: 10),
            Text(
              'Resolved can only be set by Admin after verifying completed work.',
              style: TextStyle(
                fontSize: 11.5,
                color: colors.textMuted,
                fontStyle: FontStyle.italic,
              ),
            ),
          ],
        ),
      ),
    );
  }

  bool _stepActive(String step) {
    final order = const {
      'Assigned': 0,
      'Accepted': 1,
      'In progress': 2,
      'Submitted for verification': 3,
      'Verified / Resolved (Admin)': 4,
    };
    final currentIdx = order[currentStatus] ?? -1;
    final stepIdx = order[step] ?? -1;
    return stepIdx <= currentIdx;
  }
}

class _NotAssignedScreen extends StatelessWidget {
  final LocalIssueReport report;

  const _NotAssignedScreen({required this.report});

  @override
  Widget build(BuildContext context) {
    final colors = context.palette;
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(28),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.person_off_outlined, size: 56, color: colors.error),
            const SizedBox(height: 16),
            Text(
              'Not assigned to you',
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.titleLarge?.copyWith(
                fontWeight: FontWeight.w800,
                color: colors.textPrimary,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              'You can only update tasks assigned to your account.',
              textAlign: TextAlign.center,
              style: TextStyle(color: colors.textSecondary),
            ),
            const SizedBox(height: 24),
            SizedBox(
              width: double.infinity,
              height: 54,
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
}
