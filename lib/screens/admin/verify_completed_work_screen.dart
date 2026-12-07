import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

import '../../models/local_issue_report.dart';
import '../../models/report_history_entry.dart';
import '../../services/firestore_service.dart';
import '../../theme/app_palette.dart';
import '../../widgets/theme_toggle_button.dart';

/// Admin reviews worker-submitted completion evidence and approves or rejects it.
/// Approval moves the incident to 'Resolved'. Rejection returns it to
/// 'In progress' with a reason for correction. Work is never resolved without
/// admin verification.
class VerifyCompletedWorkScreen extends StatefulWidget {
  const VerifyCompletedWorkScreen({super.key, required this.report});

  final LocalIssueReport report;

  @override
  State<VerifyCompletedWorkScreen> createState() =>
      _VerifyCompletedWorkScreenState();
}

class _VerifyCompletedWorkScreenState extends State<VerifyCompletedWorkScreen> {
  final _reasonController = TextEditingController();
  bool _processing = false;
  late String _reportId;

  @override
  void initState() {
    super.initState();
    _reportId = widget.report.id;
  }

  @override
  void dispose() {
    _reasonController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Verify Completed Work'),
        actions: const [ThemeToggleButton()],
      ),
      body: StreamBuilder<QuerySnapshot>(
        stream: FirestoreService.instance.getHistoryByReport(_reportId),
        builder: (context, historySnapshot) {
          // Find the report with matching ID from recent reports stream
          // or use the provided report directly
          final report = widget.report;

          if (report.status != 'Submitted for verification') {
            return _WrongStateScreen(
              currentStatus: report.status,
              onBack: () => Navigator.pop(context),
            );
          }

          // Get reports stream for this specific report
          return StreamBuilder<QuerySnapshot>(
            stream: FirestoreService.instance.getAllReports(),
            builder: (context, reportSnapshot) {
              if (reportSnapshot.connectionState == ConnectionState.waiting) {
                return const Center(child: CircularProgressIndicator());
              }
              if (!reportSnapshot.hasData ||
                  reportSnapshot.data!.docs.isEmpty) {
                return const Center(child: CircularProgressIndicator());
              }

              final reports = reportSnapshot.data!.docs
                  .map(
                    (doc) => LocalIssueReport(
                      id: doc['reportId'] ?? doc.id,
                      category: doc['category'] ?? '',
                      description: doc['description'] ?? '',
                      address:
                          doc['location']?['address'] ?? doc['address'] ?? '',
                      createdAt: (doc['createdAt'] as dynamic).toDate(),
                      status: doc['status'] ?? 'Reported',
                      assignedTo: doc['assignedWorkerId'],
                      assignedWorkerName: doc['assignedWorkerId'] != null
                          ? 'Worker'
                          : null,
                      department: doc['departmentId'] ?? doc['department'],
                      priority: doc['priority'],
                      completionNote: doc['completedAt'] != null
                          ? 'Completed'
                          : null,
                      beforePhotoBytes: null,
                      afterPhotoBytes: null,
                      photoBytes: null,
                      completedAt: doc['completedAt'] != null
                          ? (doc['completedAt'] as dynamic).toDate()
                          : null,
                      verifiedBy: doc['verifiedBy'],
                      verifiedAt: doc['verifiedAt'] != null
                          ? (doc['verifiedAt'] as dynamic).toDate()
                          : null,
                      rejectionReason: doc['rejectionReason'],
                      citizenName: doc['citizenName'],
                      citizenEmail: doc['citizenEmail'],
                      citizenId: doc['citizenId'],
                      history:
                          (doc['history'] as List<dynamic>?)
                              ?.map(
                                (h) => ReportHistoryEntry(
                                  action: h['action'] ?? '',
                                  timestamp:
                                      (h['createdAt'] as dynamic?)?.toDate() ??
                                      DateTime.now(),
                                  actor: h['actor'] ?? '',
                                  details: h['details'] ?? '',
                                  reportId: h['reportId'] ?? '',
                                ),
                              )
                              .toList() ??
                          const [],
                    ),
                  )
                  .where((r) => r.id == _reportId)
                  .toList();

              if (reports.isEmpty) {
                return const Center(child: CircularProgressIndicator());
              }

              final current = reports.first;

              return ListView(
                padding: const EdgeInsets.all(20),
                children: [
                  Card(
                    child: Padding(
                      padding: const EdgeInsets.all(18),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Submitted Work Review',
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
                            style: Theme.of(context).textTheme.titleLarge
                                ?.copyWith(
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
                            icon: Icons.person_outline,
                            label: 'Worker',
                            value:
                                current.assignedWorkerName ??
                                current.assignedTo ??
                                'Unassigned',
                          ),
                          _DetailRow(
                            icon: Icons.work_outline,
                            label: 'Department',
                            value: current.department ?? 'Not assigned',
                          ),
                          _DetailRow(
                            icon: Icons.event_outlined,
                            label: 'Submitted At',
                            value: current.completedAt != null
                                ? _formatDate(current.completedAt!)
                                : 'Not set',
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
                  if (current.beforePhotoBytes != null) ...[
                    _EvidenceCard(
                      label: 'Before Work Photo',
                      imageBytes: current.beforePhotoBytes!,
                    ),
                    const SizedBox(height: 12),
                  ],
                  if (current.afterPhotoBytes != null) ...[
                    _EvidenceCard(
                      label: 'After Work Photo',
                      imageBytes: current.afterPhotoBytes!,
                    ),
                    const SizedBox(height: 12),
                  ],
                  const _StepLabel('Admin Decision'),
                  const SizedBox(height: 12),
                  SizedBox(
                    width: double.infinity,
                    height: 52,
                    child: FilledButton.icon(
                      onPressed: _processing ? null : () => _approve(current),
                      icon: const Icon(Icons.check_circle_outline),
                      label: const Text('Approve Completed Work'),
                    ),
                  ),
                  const SizedBox(height: 12),
                  SizedBox(
                    width: double.infinity,
                    height: 52,
                    child: OutlinedButton.icon(
                      onPressed: _processing
                          ? null
                          : () => _showRejectDialog(current),
                      icon: const Icon(Icons.cancel_outlined),
                      label: const Text('Reject & Request Correction'),
                    ),
                  ),
                  if (current.rejectionReason != null) ...[
                    const SizedBox(height: 16),
                    Card(
                      color: context.palette.errorContainer.withValues(
                        alpha: 0.4,
                      ),
                      child: Padding(
                        padding: const EdgeInsets.all(14),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Previous Rejection Reason',
                              style: TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w800,
                                letterSpacing: 1,
                                color: context.palette.error,
                              ),
                            ),
                            const SizedBox(height: 6),
                            Text(
                              current.rejectionReason!,
                              style: TextStyle(
                                color: context.palette.textSecondary,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                  const SizedBox(height: 22),
                  _InfoBox(
                    title: 'Verification rules',
                    icon: Icons.info_outline,
                    color: context.palette.info,
                    children: const [
                      'Approving marks the incident as "Resolved".',
                      'Rejecting returns the task to "In progress" for the worker to correct.',
                      'Work cannot be resolved without Admin verification.',
                      'All decisions are recorded in the incident history.',
                    ],
                  ),
                ],
              );
            },
          );
        },
      ),
    );
  }

  void _showRejectDialog(LocalIssueReport current) {
    showDialog(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Reject Completed Work'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Text('Please provide a reason why the work is insufficient.'),
            const SizedBox(height: 12),
            TextField(
              controller: _reasonController,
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
            onPressed: _reasonController.text.trim().isEmpty
                ? null
                : () {
                    Navigator.pop(dialogContext);
                    _reject(current);
                  },
            child: const Text('Reject'),
          ),
        ],
      ),
    );
  }

  Future<void> _approve(LocalIssueReport report) async {
    setState(() => _processing = true);
    // Use Firestore transaction to update report status and add history
    await FirestoreService.instance.updateReportStatus(
      reportId: report.id,
      newStatus: 'Resolved',
      changedByUid: FirebaseAuth.instance.currentUser!.uid,
      changedByName: FirebaseAuth.instance.currentUser!.displayName ?? 'Admin',
    );
    if (!mounted) return;
    setState(() => _processing = false);
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('Work approved — incident marked as Resolved.'),
      ),
    );
    Navigator.pop(context);
  }

  Future<void> _reject(LocalIssueReport report) async {
    final reason = _reasonController.text.trim();
    if (reason.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please provide a reason for rejection.')),
      );
      return;
    }
    setState(() => _processing = true);
    // Use Firestore transaction to update report status and add history
    await FirestoreService.instance.updateReportStatus(
      reportId: report.id,
      newStatus: 'In progress',
      changedByUid: FirebaseAuth.instance.currentUser!.uid,
      changedByName: FirebaseAuth.instance.currentUser!.displayName ?? 'Admin',
    );
    if (!mounted) return;
    setState(() => _processing = false);
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text('Work rejected: $reason. Returned to worker.')),
    );
    Navigator.pop(context);
  }

  String _formatDate(DateTime dt) =>
      '${dt.day}/${dt.month}/${dt.year} ${dt.hour.toString().padLeft(2, '0')}:${dt.minute.toString().padLeft(2, '0')}';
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

class _EvidenceCard extends StatelessWidget {
  final String label;
  final Uint8List imageBytes;

  const _EvidenceCard({required this.label, required this.imageBytes});

  @override
  Widget build(BuildContext context) {
    final colors = context.palette;
    return Card(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.all(12),
            child: Row(
              children: [
                Icon(Icons.photo_camera_outlined, color: colors.primary),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    label,
                    style: TextStyle(
                      fontWeight: FontWeight.w700,
                      color: colors.textPrimary,
                    ),
                  ),
                ),
                const Icon(Icons.check_circle, color: Colors.green),
              ],
            ),
          ),
          ClipRRect(
            borderRadius: const BorderRadius.only(
              bottomLeft: Radius.circular(12),
              bottomRight: Radius.circular(12),
            ),
            child: Image.memory(
              imageBytes,
              height: 180,
              width: double.infinity,
              fit: BoxFit.cover,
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

class _WrongStateScreen extends StatelessWidget {
  final String currentStatus;
  final VoidCallback onBack;

  const _WrongStateScreen({required this.currentStatus, required this.onBack});

  @override
  Widget build(BuildContext context) {
    final colors = context.palette;
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(28),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.error_outline, size: 56, color: colors.error),
            const SizedBox(height: 16),
            Text(
              'Cannot verify completed work',
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.titleLarge?.copyWith(
                fontWeight: FontWeight.w800,
                color: colors.textPrimary,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              'This task is currently "$currentStatus". Only tasks submitted for verification can be reviewed.',
              textAlign: TextAlign.center,
              style: TextStyle(color: colors.textSecondary),
            ),
            const SizedBox(height: 24),
            SizedBox(
              width: double.infinity,
              height: 50,
              child: ElevatedButton(
                onPressed: onBack,
                child: const Text('Back'),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
