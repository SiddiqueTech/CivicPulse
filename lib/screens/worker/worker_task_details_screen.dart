import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';

import '../../models/local_issue_report.dart';
import '../../models/report_history_entry.dart';
import '../../services/firestore_service.dart';
import '../../services/user_profile_store.dart';
import '../../theme/app_palette.dart';
import '../../widgets/theme_toggle_button.dart';
import 'accept_reject_task_screen.dart';
import 'submit_work_verification_screen.dart';
import 'update_task_status_screen.dart';
import 'work_evidence_screen.dart';

/// Complete task information for a worker, connected to Cloud Firestore.
class WorkerTaskDetailsScreen extends StatelessWidget {
  const WorkerTaskDetailsScreen({super.key, required this.report});

  final LocalIssueReport report;

  DateTime _safeDate(dynamic value) {
    if (value is Timestamp) return value.toDate();
    if (value is DateTime) return value;
    if (value is String) return DateTime.tryParse(value) ?? DateTime.now();
    return DateTime.now();
  }

  String? _safeString(dynamic value) {
    if (value == null) return null;
    final s = value.toString().trim();
    return s.isEmpty ? null : s;
  }

  Map<String, dynamic> _safeMap(dynamic value) {
    if (value is Map<String, dynamic>) return value;
    if (value is Map) return Map<String, dynamic>.from(value);
    return <String, dynamic>{};
  }

  ReportHistoryEntry _historyFromDoc(DocumentSnapshot doc) {
    final data = _safeMap(doc.data());
    final oldStatus = _safeString(data['oldStatus']);
    final newStatus = _safeString(data['newStatus']);
    final note = _safeString(data['note']);

    String action;
    if (oldStatus != null && newStatus != null) {
      action = '$oldStatus → $newStatus';
    } else {
      action = newStatus ?? 'Report updated';
    }

    return ReportHistoryEntry(
      action: action,
      timestamp: _safeDate(data['createdAt']),
      actor: _safeString(data['changedByUid']),
      details: note,
      reportId: _safeString(data['reportId']) ?? report.id,
    );
  }

  @override
  Widget build(BuildContext context) {
    final profile = UserProfileStore.instance.profile;
    final isAuthorized = profile.canAccessWorkerScreens;
    final currentUid = FirebaseAuth.instance.currentUser?.uid;

    if (!isAuthorized) {
      return _UnauthorizedScreen(
        role: 'Worker',
        message:
            'Your worker account is awaiting admin approval before viewing '
            'task details.',
        onBack: () => Navigator.pop(context),
      );
    }

    // Workers can see tasks assigned to them by UID or worker name.
    final isAssigned = report.assignedTo == currentUid ||
        report.assignedTo == profile.name ||
        report.assignedWorkerName == profile.name;

    if (!isAssigned) {
      return _NotAssignedScreen(
        report: report,
        onBack: () => Navigator.pop(context),
      );
    }

    return Scaffold(
      appBar: AppBar(
        title: const Text('Task Details'),
        actions: const [ThemeToggleButton()],
      ),
      body: ListView(
        padding: const EdgeInsets.all(18),
        children: [
          _StatusBadge(status: report.status),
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
                    report.description,
                    style: Theme.of(context).textTheme.titleLarge?.copyWith(
                          fontWeight: FontWeight.w800,
                          color: context.palette.textPrimary,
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
                    icon: Icons.assignment_outlined,
                    label: 'Department',
                    value: report.department ?? 'Not assigned',
                  ),
                  _DetailRow(
                    icon: Icons.flag_outlined,
                    label: 'Priority',
                    value: report.priority ?? 'Not set',
                  ),
                  _DetailRow(
                    icon: Icons.event_outlined,
                    label: 'Submitted',
                    value: _formatDate(report.createdAt),
                  ),
                  _DetailRow(
                    icon: Icons.person_outline,
                    label: 'Assigned To',
                    value: report.assignedWorkerName ??
                        report.assignedTo ??
                        'Unassigned',
                  ),
                  _DetailRow(
                    icon: Icons.schedule_outlined,
                    label: 'Current Status',
                    value: report.status,
                  ),
                  if (report.completionNote != null) ...[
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
                      report.completionNote!,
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
          if (report.photoBytes != null) ...[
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
                      report.photoBytes!,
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
          if (report.beforePhotoBytes != null ||
              report.afterPhotoBytes != null) ...[
            _EvidenceRow(
              label: 'Before Work',
              imageBytes: report.beforePhotoBytes,
            ),
            const SizedBox(height: 10),
            _EvidenceRow(
              label: 'After Work',
              imageBytes: report.afterPhotoBytes,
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
          StreamBuilder<QuerySnapshot>(
            stream: FirestoreService.instance.getHistoryByReport(report.id),
            builder: (context, snapshot) {
              if (snapshot.connectionState == ConnectionState.waiting) {
                return const Center(
                  child: Padding(
                    padding: EdgeInsets.all(16),
                    child: CircularProgressIndicator(),
                  ),
                );
              }

              final docs = snapshot.data?.docs ?? [];
              final entries = docs.map(_historyFromDoc).toList();

              // Sort in memory by timestamp
              entries.sort((a, b) => b.timestamp.compareTo(a.timestamp));

              if (entries.isEmpty) {
                return Text(
                  'No history recorded yet.',
                  style: TextStyle(color: context.palette.textMuted),
                );
              }

              return Column(
                children: entries
                    .map((entry) => _HistoryEntry(entry: entry))
                    .toList(),
              );
            },
          ),
          const SizedBox(height: 22),
          _ActionButtons(report: report),
        ],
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
        if (report.status == 'Assigned' ||
            report.status == 'Accepted' ||
            report.status == 'In progress' ||
            report.status == 'Rejected') ...[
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
              child:
                  ElevatedButton(onPressed: onBack, child: const Text('Back')),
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
              child:
                  ElevatedButton(onPressed: onBack, child: const Text('Back')),
            ),
          ],
        ),
      ),
    );
  }
}
