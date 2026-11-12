import 'dart:typed_data';

import 'package:flutter/material.dart';

import '../../models/local_issue_report.dart';
import '../../models/report_history_entry.dart';
import '../../services/demo_civic_store.dart';
import '../../theme/app_palette.dart';
import '../../widgets/theme_toggle_button.dart';
import 'verify_reject_report_screen.dart';
import 'assign_incident_screen.dart';
import 'verify_completed_work_screen.dart';

/// Complete incident information for Admin with state-appropriate actions:
/// verify/reject, assign to worker, or verify completed work.
class AdminIncidentDetailsScreen extends StatefulWidget {
  const AdminIncidentDetailsScreen({super.key, required this.report});

  final LocalIssueReport report;

  @override
  State<AdminIncidentDetailsScreen> createState() =>
      _AdminIncidentDetailsScreenState();
}

class _AdminIncidentDetailsScreenState extends State<AdminIncidentDetailsScreen> {
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Incident Details'),
        actions: const [ThemeToggleButton()],
      ),
      body: AnimatedBuilder(
        animation: DemoCivicStore.instance,
        builder: (context, _) {
          final store = DemoCivicStore.instance;
          final current = store.reports.firstWhere(
            (r) => r.id == widget.report.id,
            orElse: () => widget.report,
          );

          return ListView(
            padding: const EdgeInsets.all(18),
            children: [
              _StatusBadge(status: current.status),
              const SizedBox(height: 16),
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Incident Report',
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
                        icon: Icons.departure_board_outlined,
                        label: 'Status',
                        value: current.status,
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
                        icon: Icons.work_outline,
                        label: 'Department',
                        value: current.department ?? 'Not assigned',
                      ),
                      if (current.rejectionReason != null) ...[
                        const Divider(height: 24),
                        _DetailRow(
                          icon: Icons.error_outline,
                          label: 'Rejection Reason',
                          value: current.rejectionReason!,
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
                  label: 'Worker Before-work Photo',
                  imageBytes: current.beforePhotoBytes,
                ),
                const SizedBox(height: 10),
                _EvidenceRow(
                  label: 'Worker After-work Photo',
                  imageBytes: current.afterPhotoBytes,
                ),
                const SizedBox(height: 16),
              ],
              if (current.completionNote != null) ...[
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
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
                    ),
                  ),
                ),
                const SizedBox(height: 16),
              ],
              Text(
                'Incident History',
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
                ...current.history.reversed.map((entry) => _HistoryEntry(entry: entry)),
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
      case 'Reported':
        return Colors.amber;
      case 'Verified':
        return Colors.blue;
      case 'Assigned':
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
                  '${entry.dateOnly} ${entry.shortTimestamp}'
                  + (entry.actor != null ? ' · ${entry.actor}' : '')
                  + (entry.details != null ? ' · ${entry.details}' : ''),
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
      children: [
        if (report.status == 'Reported') ...[
          SizedBox(
            width: double.infinity,
            height: 50,
            child: FilledButton.icon(
              onPressed: () => Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (_) => VerifyRejectReportScreen(report: report),
                ),
              ),
              icon: const Icon(Icons.verified_outlined),
              label: const Text('Verify / Reject Report'),
            ),
          ),
          const SizedBox(height: 10),
        ],
        if (report.status == 'Verified' || report.status == 'Reported') ...[
          SizedBox(
            width: double.infinity,
            height: 50,
            child: FilledButton.icon(
              onPressed: () => Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (_) => AssignIncidentScreen(report: report),
                ),
              ),
              icon: const Icon(Icons.assignment_ind_outlined),
              label: const Text('Assign to Worker'),
            ),
          ),
          const SizedBox(height: 10),
        ],
        if (report.status == 'Submitted for verification') ...[
          SizedBox(
            width: double.infinity,
            height: 50,
            child: FilledButton.icon(
              onPressed: () => Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (_) => VerifyCompletedWorkScreen(report: report),
                ),
              ),
              icon: const Icon(Icons.task_alt),
              label: const Text('Verify Completed Work'),
            ),
          ),
          const SizedBox(height: 10),
        ],
        if (report.status == 'Resolved') ...[
          SizedBox(
            width: double.infinity,
            height: 50,
            child: OutlinedButton.icon(
              onPressed: () => Navigator.pop(context),
              icon: const Icon(Icons.check_circle),
              label: const Text('Already Resolved'),
            ),
          ),
        ],
      ],
    );
  }
}
