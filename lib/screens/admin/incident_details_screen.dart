
import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';

import '../../models/local_issue_report.dart';
import '../../models/report_history_entry.dart';
import '../../services/firestore_service.dart';
import '../../theme/app_palette.dart';
import '../../widgets/theme_toggle_button.dart';
import 'assign_incident_screen.dart';
import 'verify_completed_work_screen.dart';
import 'verify_reject_report_screen.dart';

/// Complete incident information for an Admin with status-appropriate actions.
class AdminIncidentDetailsScreen extends StatefulWidget {
  const AdminIncidentDetailsScreen({super.key, required this.report});

  final LocalIssueReport report;

  @override
  State<AdminIncidentDetailsScreen> createState() =>
      _AdminIncidentDetailsScreenState();
}

class _AdminIncidentDetailsScreenState
    extends State<AdminIncidentDetailsScreen> {
  late final String _reportId;

  @override
  void initState() {
    super.initState();
    _reportId = widget.report.id;
  }

  DateTime _readDate(dynamic value) {
    if (value is Timestamp) return value.toDate();
    if (value is DateTime) return value;
    return DateTime.now();
  }

  String? _readString(dynamic value) {
    if (value == null) return null;
    final result = value.toString().trim();
    return result.isEmpty ? null : result;
  }

  LocalIssueReport _convertReport(
      QueryDocumentSnapshot document,
      ) {
    final rawData = document.data();
    final data = rawData is Map<String, dynamic>
        ? rawData
        : <String, dynamic>{};

    final rawLocation = data['location'];
    final location = rawLocation is Map
        ? Map<String, dynamic>.from(rawLocation)
        : <String, dynamic>{};

    final completedAtValue = data['completedAt'];
    final verifiedAtValue = data['verifiedAt'];

    final assignedWorkerId = _readString(data['assignedWorkerId']);

    final completionNote = _readString(data['completionNote']);

    return LocalIssueReport(
      id: _readString(data['reportId']) ?? document.id,
      category: _readString(data['category']) ?? '',
      description: _readString(data['description']) ?? '',
      address: _readString(
        location['address'] ?? data['address'],
      ) ??
          '',
      createdAt: _readDate(data['createdAt']),
      status: _readString(data['status']) ?? 'Reported',
      assignedTo: assignedWorkerId,
      assignedWorkerName:
      _readString(data['assignedWorkerName']) ??
          (assignedWorkerId == null ? null : 'Worker'),
      department: _readString(
        data['departmentId'] ?? data['department'],
      ),

      // Priority is optional and is safely read from the document data map.
      priority: _readString(data['priority']),

      completionNote: completionNote ??
          (completedAtValue == null ? null : 'Completed'),

      // Photos are stored locally on the Worker phone, not in Firestore.
      beforePhotoBytes: null,
      afterPhotoBytes: null,
      photoBytes: null,

      completedAt: completedAtValue == null
          ? null
          : _readDate(completedAtValue),
      verifiedBy: _readString(data['verifiedBy']),
      verifiedAt: verifiedAtValue == null
          ? null
          : _readDate(verifiedAtValue),
      rejectionReason: _readString(data['rejectionReason']),
      citizenName: _readString(data['citizenName']),
      citizenEmail: _readString(data['citizenEmail']),
      citizenId: _readString(data['citizenId']),

      // Audit history is loaded separately from report_history.
      history: const [],
    );
  }

  Stream<QuerySnapshot> _historyStream() {
    return FirebaseFirestore.instance
        .collection('report_history')
        .where('reportId', isEqualTo: _reportId)
        .orderBy('createdAt')
        .snapshots();
  }

  List<ReportHistoryEntry> _convertHistory(QuerySnapshot snapshot) {
    final entries = <ReportHistoryEntry>[];

    for (final document in snapshot.docs) {
      final rawData = document.data();
      if (rawData is! Map<String, dynamic>) continue;

      final oldStatus = _readString(rawData['oldStatus']);
      final newStatus = _readString(rawData['newStatus']);
      final note = _readString(rawData['note']);

      String action;
      if (oldStatus != null && newStatus != null) {
        action = '$oldStatus → $newStatus';
      } else {
        action = newStatus ?? 'Report updated';
      }

      entries.add(
        ReportHistoryEntry(
          action: action,
          timestamp: _readDate(rawData['createdAt']),
          actor: _readString(rawData['changedByUid']),
          details: note,
          reportId: _readString(rawData['reportId']) ?? _reportId,
        ),
      );
    }

    return entries;
  }

  String _formatDate(DateTime dt) {
    return '${dt.day}/${dt.month}/${dt.year} '
        '${dt.hour.toString().padLeft(2, '0')}:'
        '${dt.minute.toString().padLeft(2, '0')}';
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Incident Details'),
        actions: const [ThemeToggleButton()],
      ),
      body: StreamBuilder<QuerySnapshot>(
        stream: FirestoreService.instance.getAllReports(),
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          }

          if (snapshot.hasError) {
            return _ErrorState(
              message: 'Unable to load incident: ${snapshot.error}',
            );
          }

          if (!snapshot.hasData || snapshot.data!.docs.isEmpty) {
            return const Center(child: Text('No reports found'));
          }

          LocalIssueReport? current;

          for (final document in snapshot.data!.docs) {
            try {
              final report = _convertReport(document);
              if (report.id == _reportId) {
                current = report;
                break;
              }
            } catch (error) {
              debugPrint(
                'Unable to read report ${document.id}: $error',
              );
            }
          }

          if (current == null) {
            return const Center(child: Text('Report not found'));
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
                        label: 'Citizen',
                        value: current.citizenName ?? 'Citizen',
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
                      if (current.rejectionReason != null)
                        _DetailRow(
                          icon: Icons.info_outline,
                          label: 'Rejection Reason',
                          value: current.rejectionReason!,
                        ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 16),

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

              StreamBuilder<QuerySnapshot>(
                stream: _historyStream(),
                builder: (context, historySnapshot) {
                  if (historySnapshot.connectionState ==
                      ConnectionState.waiting) {
                    return const Padding(
                      padding: EdgeInsets.all(16),
                      child: Center(child: CircularProgressIndicator()),
                    );
                  }

                  if (historySnapshot.hasError) {
                    return Text(
                      'Unable to load history: ${historySnapshot.error}',
                      style: const TextStyle(color: Colors.red),
                    );
                  }

                  if (!historySnapshot.hasData ||
                      historySnapshot.data!.docs.isEmpty) {
                    return Text(
                      'No history yet.',
                      style: TextStyle(
                        color: context.palette.textMuted,
                      ),
                    );
                  }

                  final entries = _convertHistory(historySnapshot.data!);

                  if (entries.isEmpty) {
                    return Text(
                      'No history yet.',
                      style: TextStyle(
                        color: context.palette.textMuted,
                      ),
                    );
                  }

                  return Column(
                    children: entries.reversed
                        .map((entry) => _HistoryEntry(entry: entry))
                        .toList(),
                  );
                },
              ),

              const SizedBox(height: 22),
              _ActionButtons(report: current),
            ],
          );
        },
      ),
    );
  }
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
        border: Border.all(
          color: color.withValues(alpha: 0.5),
          width: 1,
        ),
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
              child: Icon(
                Icons.circle,
                size: 10,
                color: colors.primary,
              ),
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
                      '${entry.actor != null ? " · ${entry.actor}" : ""}'
                      '${entry.details != null ? " · ${entry.details}" : ""}',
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

        // Assignment is allowed only after the report is verified.
        if (report.status == 'Verified') ...[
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

        if (report.status == 'Resolved')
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
    );
  }
}

class _ErrorState extends StatelessWidget {
  final String message;

  const _ErrorState({required this.message});

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Text(
          message,
          textAlign: TextAlign.center,
          style: const TextStyle(color: Colors.red),
        ),
      ),
    );
  }
}
