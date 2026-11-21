import 'dart:typed_data';

import 'package:flutter/material.dart';

import '../../models/local_issue_report.dart';
import '../../models/report_history_entry.dart';
import '../../services/demo_civic_store.dart';
import '../../services/user_profile_store.dart';
import '../../theme/app_palette.dart';
import '../../widgets/theme_toggle_button.dart';
import 'accept_reject_task_screen.dart';
import 'submit_work_verification_screen.dart';
import 'update_task_status_screen.dart';
import 'work_evidence_screen.dart';
import 'worker_profile_screen.dart';

/// Complete task information for a worker, with status-appropriate actions.
class WorkerTaskDetailsScreen extends StatelessWidget {
  const WorkerTaskDetailsScreen({super.key, required this.report});

  final LocalIssueReport report;

  @override
  Widget build(BuildContext context) {
    final profile = UserProfileStore.instance.profile;
    final isAuthorized = profile.canAccessWorkerScreens;

    if (!isAuthorized) {
      return _UnauthorizedScreen(
        role: 'Worker',
        message:
            'Your worker account is awaiting admin approval before viewing '
            'task details.',
        onBack: () => Navigator.pop(context),
      );
    }

    // Workers can only see tasks assigned to them.
    final isAssigned = report.assignedTo == profile.name ||
        report.assignedWorkerName == profile.name;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Task Details'),
        actions: const [ThemeToggleButton()],
      ),
      body: AnimatedBuilder(
        animation: DemoCivicStore.instance,
        builder: (context, _) {
          final store = DemoCivicStore.instance;
          final current = store.reports.firstWhere(
            (r) => r.id == report.id,
            orElse: () => report,
          );

          if (!isAssigned) {
            return _NotAssignedScreen(
              report: current,
              onBack: () => Navigator.pop(context),
            );
          }

          return ListView(
            padding: const EdgeInsets.all(18),
            children: [
              _StatusBadge(status: current.status),
              const SizedBox(height: 16),
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Incident',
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
                        icon: Icons.assignment_outlined,
                        label: 'Department',
                        value: current.department ?? 'Not assigned',
                      ),
                      _DetailRow(
                        icon: Icons.flag_outlined,
                        label: 'Priority',
                        value: current.priority ?? 'Not set',
                      ),
                      _DetailRow(
                        icon: Icons.event_outlined,
                        label: 'Submitted',
                        value: _formatDate(current.createdAt),
                      ),
                      _DetailRow(
                        icon: Icons.person_outline,
                        label: 'Assigned To',
                        value: current.assignedWorkerName ??
                            current.assignedTo ??
                            'Unassigned',
                      ),
                      _DetailRow(
                        icon: Icons.schedule_outlined,
                        label: 'Current Status',
                        value: current.status,
                      ),
                      if (current.completionNote != null) ...[
                        const SizedBox(height: 12),
                        const Divider(height: 1),
                        const SizedBox(height: 12),
                        Text(
                          'Worker Completion Note',
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w800,
                            letterSpacing: 1,
                            color: context.palette.primary,
                          ),
                        ),
                        const SizedBox(height: 8),
                        Text(
                          current.completionNote!,
                          style: TextStyle(
                            color: context.palette.textSecondary,
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 16),
              if (current.photoBytes != null) ...[
                Card(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Padding(
                        padding: const EdgeInsets.all(16),
                        child: Text(
                          'Citizen-submitted Photo',
                          style: Theme.of(context).textTheme.titleMedium?.copyWith(
                                fontWeight: FontWeight.w800,
                                color: context.palette.textPrimary,
                              ),
                        ),
                      ),
                      const SizedBox(height: 10),
                      ClipRRect(
                        borderRadius: BorderRadius.circular(12),
                        child: Image.memory(
                          current.photoBytes!,
                          height: 200,
                          width: double.infinity,
                          fit: BoxFit.cover,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 16),
              ],
              if (current.beforePhotoBytes != null ||
                  current.afterPhotoBytes != null) ...[
                _EvidenceRow(
                  label: 'Before Work',
                  imageBytes: current.beforePhotoBytes,
                ),
                const SizedBox(height: 10),
                _EvidenceRow(
                  label: 'After Work',
                  imageBytes: current.afterPhotoBytes,
                ),
                const SizedBox(height: 16),
              ],
              Text(
                'Status History',
                style: Theme.of(context).textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.w800,
                      color: context.palette.textPrimary,
                    ),
              ),
              const SizedBox(height: 10),
              if (current.history.isEmpty)
                Text(
                  'No history yet.',
                  style: TextStyle(color: context.palette.textMuted),
                )
              else
                ...current.history.reversed.map(
                    (entry) => _HistoryEntry(entry: entry)),
              const SizedBox(height: 22),
              _ActionButtons(report: current),
            ],
          );
        },
      ),
    );
  }

  String _formatDate(DateTime dt) =>
      '${dt.day}/${dt.month}/${dt.year} ${dt.hour.toString().padLeft(2, '0')}:${dt.minute.toString().padLeft(2, '0')}';
}

class _StatusBadge extends StatelessWidget {
  final String status;

  const _StatusBadge({required this.status});

  @override
  Widget build(BuildContext context) {
    final color = _statusColor(status);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: color.withValues(alpha: 0.5), width: 1),
      ),
      child: Text(
        status,
        style: TextStyle(
          fontSize: 12,
          fontWeight: FontWeight.w800,
          color: color,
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
      case 'Rejected':
        return Colors.red;
      default:
        return Colors.grey;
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

class _EvidenceRow extends StatelessWidget {
  final String label;
  final Uint8List? imageBytes;

  const _EvidenceRow({required this.label, this.imageBytes});

  @override
  Widget build(BuildContext context) {
    final colors = context.palette;
    return Card(
      child: ListTile(
        leading: Icon(Icons.photo_camera_outlined, color: colors.primary),
        title: Text(label),
        subtitle: Text(imageBytes != null ? 'Photo available' : 'No photo'),
        trailing: imageBytes != null
            ? const Icon(Icons.check_circle, color: Colors.green)
            : const Icon(Icons.cancel_outlined, color: Colors.grey),
      ),
    );
  }
}

class _HistoryEntry extends StatelessWidget {
  final ReportHistoryEntry entry;

  const _HistoryEntry({required this.entry});

  @override
  Widget build(BuildContext context) {
    final colors = context.palette;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        children: [
          Container(
            width: 28,
            height: 28,
            decoration: BoxDecoration(
              color: colors.primaryContainer,
              shape: BoxShape.circle,
            ),
            child: Center(
              child: Icon(Icons.circle, size: 10, color: colors.primary),
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  entry.action,
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                    color: colors.textPrimary,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  '${entry.dateOnly} ${entry.shortTimestamp}${entry.actor != null ? " · ${entry.actor}" : ""}${entry.details != null ? " · ${entry.details}" : ""}',
                  style: TextStyle(
                    fontSize: 11.5,
                    color: colors.textMuted,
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

class _ActionButtons extends StatelessWidget {
  final LocalIssueReport report;

  const _ActionButtons({required this.report});

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (report.status == 'Assigned' || report.status == 'Accepted' || report.status == 'In progress' || report.status == 'Rejected') ...[
          SizedBox(
            width: double.infinity,
            height: 50,
            child: ElevatedButton.icon(
              onPressed: () => Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (_) => WorkEvidenceScreen(report: report),
                ),
              ),
              icon: const Icon(Icons.assignment_turned_in),
              label: const Text('Complete Task & Submit Evidence'),
              style: ElevatedButton.styleFrom(
                backgroundColor: context.palette.primary,
                foregroundColor: context.palette.onPrimary,
              ),
            ),
          ),
          const SizedBox(height: 10),
        ],
        if (report.status == 'Assigned') ...[
          SizedBox(
            width: double.infinity,
            height: 50,
            child: OutlinedButton.icon(
              onPressed: () => Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (_) => AcceptRejectTaskScreen(report: report),
                ),
              ),
              icon: const Icon(Icons.check),
              label: const Text('Accept / Reject Task'),
            ),
          ),
          const SizedBox(height: 10),
        ],
        if (report.status == 'Accepted' || report.status == 'In progress') ...[
          SizedBox(
            width: double.infinity,
            height: 50,
            child: OutlinedButton.icon(
              onPressed: () => Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (_) => UpdateTaskStatusScreen(report: report),
                ),
              ),
              icon: const Icon(Icons.update),
              label: const Text('Update Task Status'),
            ),
          ),
          const SizedBox(height: 10),
        ],
        if (report.status == 'Submitted for verification') ...[
          SizedBox(
            width: double.infinity,
            height: 50,
            child: OutlinedButton.icon(
              onPressed: () => Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (_) => SubmitWorkVerificationScreen(report: report),
                ),
              ),
              icon: const Icon(Icons.fact_check_outlined),
              label: const Text('Review Submitted Verification Evidence'),
            ),
          ),
        ],
      ],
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
    return SingleChildScrollView(
      child: Padding(
        padding: const EdgeInsets.all(28),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.end,
              children: [
                const ThemeToggleButton(),
              ],
            ),
            const SizedBox(height: 16),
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
    );
  }
}

class _NotAssignedScreen extends StatelessWidget {
  final LocalIssueReport report;
  final VoidCallback onBack;

  const _NotAssignedScreen({required this.report, required this.onBack});

  @override
  Widget build(BuildContext context) {
    final colors = context.palette;
    return SingleChildScrollView(
      child: Padding(
        padding: const EdgeInsets.all(28),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.end,
              children: [
                const ThemeToggleButton(),
              ],
            ),
            const SizedBox(height: 16),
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
              'This task (${report.id}) is assigned to someone else or not yet assigned.',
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
    );
  }
}
