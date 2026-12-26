import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';

import '../../models/local_issue_report.dart';
import '../../services/firestore_service.dart';
import '../../services/user_profile_store.dart';
import '../../theme/app_palette.dart';
import '../../widgets/theme_toggle_button.dart';

/// Allows the assigned worker to accept or decline a task.
/// Declining returns the report to the admin queue for reassignment;
/// it does not reject the citizen's report.
class AcceptRejectTaskScreen extends StatefulWidget {
  const AcceptRejectTaskScreen({super.key, required this.report});

  final LocalIssueReport report;

  @override
  State<AcceptRejectTaskScreen> createState() => _AcceptRejectTaskScreenState();
}

class _AcceptRejectTaskScreenState extends State<AcceptRejectTaskScreen> {
  final _reasonController = TextEditingController();
  bool _rejecting = false;
  bool _submitting = false;

  @override
  void dispose() {
    _reasonController.dispose();
    super.dispose();
  }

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
          title: const Text('Accept or Decline Task'),
          actions: const [ThemeToggleButton()],
        ),
        body: _NotAssignedScreen(report: current),
      );
    }

    return Scaffold(
      appBar: AppBar(
        title: const Text('Accept or Decline Task'),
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
                    'Assignment',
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
                    icon: Icons.assignment_outlined,
                    label: 'Task ID',
                    value: current.id,
                  ),
                  _DetailRow(
                    icon: Icons.category_outlined,
                    label: 'Category',
                    value: current.category,
                  ),
                  _DetailRow(
                    icon: Icons.location_on_outlined,
                    label: 'Location',
                    value: current.address,
                  ),
                  _DetailRow(
                    icon: Icons.departure_board_outlined,
                    label: 'Status',
                    value: current.status,
                  ),
                  _DetailRow(
                    icon: Icons.person_outline,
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
          const _StepLabel('Choose an action'),
          const SizedBox(height: 12),
          SizedBox(
            width: double.infinity,
            height: 52,
            child: FilledButton.icon(
              onPressed: (_submitting || current.status != 'Assigned')
                  ? null
                  : () => _acceptTask(current),
              icon: _submitting
                  ? const SizedBox(
                      width: 20,
                      height: 20,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: Colors.white,
                      ),
                    )
                  : const Icon(Icons.check_circle_outline),
              label: Text(_submitting ? 'Updating...' : 'Accept Task'),
            ),
          ),
          const SizedBox(height: 12),
          SizedBox(
            width: double.infinity,
            height: 52,
            child: OutlinedButton.icon(
              onPressed: (_submitting || current.status != 'Assigned')
                  ? null
                  : () => setState(() => _rejecting = true),
              icon: const Icon(Icons.cancel_outlined),
              label: const Text('Decline Task'),
            ),
          ),
          if (_rejecting) ...[
            const SizedBox(height: 16),
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Decline Reason',
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w800,
                        letterSpacing: 1,
                        color: context.palette.error,
                      ),
                    ),
                    const SizedBox(height: 8),
                    TextField(
                      controller: _reasonController,
                      onChanged: (_) => setState(() {}),
                      minLines: 3,
                      maxLines: 4,
                      decoration: const InputDecoration(
                        labelText: 'Reason for declining',
                        hintText: 'Explain why you cannot complete this task',
                      ),
                    ),
                    const SizedBox(height: 16),
                    Row(
                      children: [
                        Expanded(
                          child: OutlinedButton(
                            onPressed: _submitting
                                ? null
                                : () => setState(() => _rejecting = false),
                            child: const Text('Cancel'),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: FilledButton(
                            onPressed:
                                (_submitting ||
                                    _reasonController.text.trim().isEmpty)
                                ? null
                                : () => _rejectTask(current),
                            style: FilledButton.styleFrom(
                              backgroundColor: context.palette.error,
                            ),
                            child: _submitting
                                ? const SizedBox(
                                    width: 20,
                                    height: 20,
                                    child: CircularProgressIndicator(
                                      strokeWidth: 2,
                                      color: Colors.white,
                                    ),
                                  )
                                : const Text('Confirm Reject'),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ],
          const SizedBox(height: 20),
          _InfoBox(
            title: 'What happens next?',
            icon: Icons.info_outline,
            color: context.palette.info,
            children: const [
              'Accepting assigns the task to you and lets you start work.',
              'Declining returns the task to the admin queue for reassignment. The citizen report is not rejected.',
              'You cannot accept or decline a task assigned to another worker.',
            ],
          ),
        ],
      ),
    );
  }

  Future<void> _acceptTask(LocalIssueReport report) async {
    if (_submitting) return;
    setState(() => _submitting = true);
    final profile = UserProfileStore.instance.profile;
    final currentUid = FirebaseAuth.instance.currentUser?.uid ?? '';
    try {
      await FirestoreService.instance.updateReportStatus(
        reportId: report.id,
        newStatus: 'Accepted',
        changedByUid: currentUid,
        changedByName: profile.name,
        note: 'Task accepted by ${profile.name}',
      );
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Task accepted. You can now start work.')),
      );
      Navigator.pop(context);
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(FirestoreService.friendlyError(error))),
      );
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  Future<void> _rejectTask(LocalIssueReport report) async {
    final reason = _reasonController.text.trim();
    if (reason.isEmpty || _submitting) return;
    setState(() => _submitting = true);
    final profile = UserProfileStore.instance.profile;
    final currentUid = FirebaseAuth.instance.currentUser?.uid ?? '';
    try {
      await FirestoreService.instance.declineAssignedTask(
        reportId: report.id,
        workerUid: currentUid,
        workerName: profile.name,
        reason: reason,
      );
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Task declined and returned to admin for reassignment.',
          ),
        ),
      );
      Navigator.pop(context);
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(FirestoreService.friendlyError(error))),
      );
    } finally {
      if (mounted) setState(() => _submitting = false);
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
              'Not authorized',
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.titleLarge?.copyWith(
                fontWeight: FontWeight.w800,
                color: colors.textPrimary,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              'This task is not assigned to you. You cannot accept or decline it.',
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
