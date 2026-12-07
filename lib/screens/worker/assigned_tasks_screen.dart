import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';

import '../../models/local_issue_report.dart';
import '../../services/firestore_service.dart';
import '../../services/user_profile_store.dart';
import '../../theme/app_palette.dart';
import '../../widgets/theme_toggle_button.dart';
import '../shared/app_screens.dart';
import 'worker_task_details_screen.dart';

/// Screen showing assigned tasks for a worker from Cloud Firestore.
class AssignedTasksScreen extends StatefulWidget {
  const AssignedTasksScreen({super.key});

  @override
  State<AssignedTasksScreen> createState() => _AssignedTasksScreenState();
}

class _AssignedTasksScreenState extends State<AssignedTasksScreen> {
  final String? userId = FirebaseAuth.instance.currentUser?.uid;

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

  LocalIssueReport _reportFromDoc(DocumentSnapshot doc) {
    final data = _safeMap(doc.data());
    final location = _safeMap(data['location']);
    final assignedWorkerId =
        _safeString(data['assignedWorkerId']) ?? _safeString(data['assignedTo']);

    return LocalIssueReport(
      id: _safeString(data['reportId']) ?? doc.id,
      category: _safeString(data['category']) ?? 'Uncategorized',
      description: _safeString(data['description']) ?? '',
      address: _safeString(location['address'] ?? data['address']) ??
          'Address not available',
      createdAt: _safeDate(data['createdAt']),
      status: _safeString(data['status']) ?? 'Reported',
      assignedTo: assignedWorkerId,
      assignedWorkerName: _safeString(data['assignedWorkerName']) ??
          (assignedWorkerId != null ? 'Worker' : null),
      department: _safeString(data['departmentId'] ?? data['department']),
      priority: _safeString(data['priority']),
      completionNote: _safeString(data['completionNote']),
      completedAt:
          data['completedAt'] != null ? _safeDate(data['completedAt']) : null,
      verifiedBy: _safeString(data['verifiedBy']),
      verifiedAt:
          data['verifiedAt'] != null ? _safeDate(data['verifiedAt']) : null,
      rejectionReason: _safeString(data['rejectionReason']),
      citizenName: _safeString(data['citizenName']),
      citizenEmail: _safeString(data['citizenEmail']),
      citizenId: _safeString(data['citizenId']),
    );
  }

  @override
  Widget build(BuildContext context) {
    final profile = UserProfileStore.instance.profile;

    Stream<QuerySnapshot> assignedReportsStream;
    if (userId != null && profile.isWorker) {
      assignedReportsStream =
          FirestoreService.instance.getReportsByWorker(userId!);
    } else {
      assignedReportsStream = const Stream.empty();
    }

    return Scaffold(
      appBar: AppBar(
        title: const Text('Assigned Tasks'),
        actions: const [ThemeToggleButton()],
      ),
      body: StreamBuilder<QuerySnapshot>(
        stream: assignedReportsStream,
        builder: (context, snapshot) {
          if (snapshot.hasError) {
            return _buildErrorState(
              'Error loading tasks',
              'Could not load assigned tasks. Please try again.',
            );
          }

          if (snapshot.connectionState == ConnectionState.waiting) {
            return _buildLoadingState(
              'Loading tasks...',
              'Fetching your assigned tasks.',
            );
          }

          final docs = snapshot.data?.docs ?? [];
          final tasks = docs.map(_reportFromDoc).toList();

          // Sort in memory by createdAt descending
          tasks.sort((a, b) => b.createdAt.compareTo(a.createdAt));

          return ListView(
            padding: const EdgeInsets.all(16),
            children: [
              Text(
                'Your Assigned Tasks (${tasks.length})',
                style: Theme.of(context).textTheme.titleLarge?.copyWith(
                      fontWeight: FontWeight.w800,
                      color: context.palette.textPrimary,
                    ),
              ),
              const SizedBox(height: 16),
              if (tasks.isEmpty)
                _buildEmptyState()
              else
                ...tasks.map((report) => _TaskTile(report: report)),
              const SizedBox(height: 20),
              ElevatedButton.icon(
                onPressed: () => Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (_) => const NotificationsScreen(),
                  ),
                ),
                icon: const Icon(Icons.notifications),
                label: const Text('View Notifications'),
              ),
            ],
          );
        },
      ),
    );
  }

  Widget _buildErrorState(String title, String detail) => Center(
        child: Padding(
          padding: const EdgeInsets.all(28),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(Icons.error_outlined,
                  size: 56, color: context.palette.error),
              const SizedBox(height: 16),
              Text(
                title,
                style: Theme.of(context).textTheme.titleLarge?.copyWith(
                      fontWeight: FontWeight.w800,
                      color: context.palette.textPrimary,
                    ),
              ),
              const SizedBox(height: 8),
              Text(
                detail,
                textAlign: TextAlign.center,
                style: TextStyle(color: context.palette.textSecondary),
              ),
            ],
          ),
        ),
      );

  Widget _buildLoadingState(String title, String detail) => Center(
        child: Padding(
          padding: const EdgeInsets.all(28),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(Icons.autorenew, size: 48, color: context.palette.primary),
              const SizedBox(height: 12),
              Text(
                title,
                style: Theme.of(context).textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.w800,
                      color: context.palette.textPrimary,
                    ),
              ),
              const SizedBox(height: 6),
              Text(
                detail,
                textAlign: TextAlign.center,
                style: TextStyle(color: context.palette.textSecondary),
              ),
            ],
          ),
        ),
      );

  Widget _buildEmptyState() => Center(
        child: Padding(
          padding: const EdgeInsets.all(28),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(Icons.task_alt, size: 48, color: context.palette.primary),
              const SizedBox(height: 12),
              Text(
                'No assigned tasks',
                style: Theme.of(context).textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.w800,
                      color: context.palette.textPrimary,
                    ),
              ),
              const SizedBox(height: 6),
              Text(
                'Verified reports assigned to you will appear here.',
                textAlign: TextAlign.center,
                style: TextStyle(color: context.palette.textSecondary),
              ),
            ],
          ),
        ),
      );
}

class _TaskTile extends StatelessWidget {
  final LocalIssueReport report;

  const _TaskTile({required this.report});

  @override
  Widget build(BuildContext context) {
    final colors = context.palette;
    final statusColor = _statusColor(context, report.status);

    return Card(
      margin: const EdgeInsets.only(bottom: 8),
      child: ListTile(
        leading: CircleAvatar(
          backgroundColor: colors.primaryContainer,
          child: Icon(Icons.report_outlined, color: colors.primary, size: 20),
        ),
        title: Text(
          report.description,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(
            color: colors.onSurface,
            fontWeight: FontWeight.w600,
          ),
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
              'Status: ${report.status}',
              style: TextStyle(color: colors.textMuted, fontSize: 11),
            ),
            if (report.assignedTo != null)
              Text(
                'Assigned to: ${report.assignedWorkerName ?? report.assignedTo}',
                style: TextStyle(color: colors.textMuted, fontSize: 11),
              ),
          ],
        ),
        trailing: Container(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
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
            style: TextStyle(
              fontSize: 9,
              fontWeight: FontWeight.w700,
              color: statusColor,
            ),
          ),
        ),
        onTap: () {
          Navigator.push(
            context,
            MaterialPageRoute(
              builder: (_) => WorkerTaskDetailsScreen(report: report),
            ),
          );
        },
      ),
    );
  }

  Color _statusColor(BuildContext context, String status) {
    switch (status) {
      case 'Assigned':
        return Colors.amber;
      case 'Accepted':
      case 'In progress':
        return context.palette.info;
      case 'Submitted for verification':
        return context.palette.warning;
      case 'Resolved':
        return context.palette.success;
      default:
        return context.palette.textMuted;
    }
  }
}
