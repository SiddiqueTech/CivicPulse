import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';

import '../../models/local_issue_report.dart';
import '../../services/firestore_service.dart';
import '../../services/user_profile_store.dart';
import '../../theme/app_palette.dart';
import '../../widgets/theme_toggle_button.dart';

/// Admin reviews a citizen report and verifies or rejects it.
class VerifyRejectReportScreen extends StatefulWidget {
  const VerifyRejectReportScreen({super.key, required this.report});

  final LocalIssueReport report;

  @override
  State<VerifyRejectReportScreen> createState() =>
      _VerifyRejectReportScreenState();
}

class _VerifyRejectReportScreenState extends State<VerifyRejectReportScreen> {
  final TextEditingController _reasonController = TextEditingController();

  bool _submitting = false;

  @override
  void dispose() {
    _reasonController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.palette;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Verify or Reject Report'),
        actions: const [ThemeToggleButton()],
      ),
      // Live report document: decision buttons only exist while the
      // report is still 'Reported'. A handled report can never be
      // verified/rejected a second time from a stale screen.
      body: StreamBuilder<DocumentSnapshot>(
        stream: FirestoreService.instance.getReportStream(widget.report.id),
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting &&
              !snapshot.hasData) {
            return const Center(child: CircularProgressIndicator());
          }
          if (snapshot.hasError) {
            return Center(
              child: Text(FirestoreService.friendlyError(snapshot.error!)),
            );
          }
          if (!snapshot.hasData || !snapshot.data!.exists) {
            return const Center(
              child: Text('This report has already been handled.'),
            );
          }
          final raw = snapshot.data!.data();
          final current = LocalIssueReport.fromMap(
            snapshot.data!.id,
            raw is Map<String, dynamic> ? raw : <String, dynamic>{},
          );
          if (current.status != 'Reported') {
            return Center(
              child: Padding(
                padding: const EdgeInsets.all(28),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      Icons.check_circle_outline,
                      size: 56,
                      color: colors.primary,
                    ),
                    const SizedBox(height: 16),
                    Text(
                      'Already handled',
                      style: Theme.of(context).textTheme.titleLarge?.copyWith(
                        fontWeight: FontWeight.w800,
                        color: colors.textPrimary,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      'This report is now "${current.status}", so it cannot '
                      'be verified or rejected again.',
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
                        'Report Under Review',
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w800,
                          letterSpacing: 1,
                          color: colors.primary,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        current.description,
                        style: Theme.of(context).textTheme.titleLarge?.copyWith(
                          fontWeight: FontWeight.w800,
                          color: colors.textPrimary,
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
                        label: 'Current Status',
                        value: current.status,
                      ),
                      _DetailRow(
                        icon: Icons.event_outlined,
                        label: 'Submitted',
                        value: _formatDate(current.createdAt),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 20),
              Text(
                'Decision',
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w800,
                  letterSpacing: 1,
                  color: colors.primary,
                ),
              ),
              const SizedBox(height: 12),
              SizedBox(
                width: double.infinity,
                height: 52,
                child: FilledButton.icon(
                  onPressed: _submitting ? null : () => _verify(current),
                  icon: const Icon(Icons.verified_outlined),
                  label: const Text('Verify Report'),
                ),
              ),
              const SizedBox(height: 12),
              SizedBox(
                width: double.infinity,
                height: 52,
                child: OutlinedButton.icon(
                  onPressed: _submitting
                      ? null
                      : () => _showRejectDialog(current),
                  icon: const Icon(Icons.cancel_outlined),
                  label: const Text('Reject Report'),
                ),
              ),
              if (_submitting) ...[
                const SizedBox(height: 18),
                const Center(child: CircularProgressIndicator()),
                const SizedBox(height: 8),
                const Center(child: Text('Saving decision...')),
              ],
              const SizedBox(height: 18),
              _InfoBox(
                title: 'What verification means',
                icon: Icons.info_outline,
                color: colors.info,
                children: const [
                  'Verifying confirms the report is valid and actionable.',
                  'A verified incident becomes eligible for worker assignment.',
                  'Rejecting removes the report and keeps only the rejected count in Statistics.',
                  'All decisions are recorded in the incident history.',
                ],
              ),
            ],
          );
        },
      ),
    );
  }

  Future<void> _verify(LocalIssueReport report) async {
    await _submitDecision(
      newStatus: 'Verified',
      note: 'Report verified by administrator.',
    );
  }

  Future<void> _rejectReport(String reason) async {
    await _submitDecision(newStatus: 'Rejected', note: reason);
  }

  Future<void> _submitDecision({
    required String newStatus,
    required String note,
  }) async {
    if (_submitting) return;

    final user = FirebaseAuth.instance.currentUser;

    if (user == null) {
      _showMessage('No authenticated user. Please log in again.');
      return;
    }

    setState(() {
      _submitting = true;
    });

    try {
      final profile = await FirestoreService.instance.getUserProfile(user.uid);

      final profileName = profile?['name']?.toString().trim() ?? '';

      final changedByName = (user.displayName?.trim().isNotEmpty ?? false)
          ? user.displayName!.trim()
          : profileName.isNotEmpty
          ? profileName
          : UserProfileStore.instance.profile.name;

      final result = await FirestoreService.instance.updateReportStatus(
        reportId: widget.report.id,
        newStatus: newStatus,
        changedByUid: user.uid,
        changedByName: changedByName,
        note: note,
      );

      if (!mounted) return;

      if (result == null) {
        _showMessage(
          'Decision could not be saved. '
          'Please check the current report status.',
        );
        return;
      }

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            newStatus == 'Verified'
                ? 'Report verified successfully.'
                : 'Report rejected successfully.',
          ),
        ),
      );

      Navigator.pop(context, true);
    } catch (e) {
      if (!mounted) return;
      _showMessage(FirestoreService.friendlyError(e));
    } finally {
      if (mounted) {
        setState(() {
          _submitting = false;
        });
      }
    }
  }

  void _showRejectDialog(LocalIssueReport report) {
    _reasonController.clear();

    showDialog(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Reject Report'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Text('Please enter a reason for rejecting this report.'),
            const SizedBox(height: 12),
            TextField(
              controller: _reasonController,
              maxLines: 3,
              maxLength: 300,
              decoration: const InputDecoration(
                hintText: 'Rejection reason',
                border: OutlineInputBorder(),
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () {
              Navigator.pop(dialogContext);
            },
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () {
              final reason = _reasonController.text.trim();

              if (reason.isEmpty) {
                ScaffoldMessenger.of(dialogContext).showSnackBar(
                  const SnackBar(
                    content: Text('Please enter a rejection reason.'),
                  ),
                );
                return;
              }

              Navigator.pop(dialogContext);
              _rejectReport(reason);
            },
            child: const Text('Reject'),
          ),
        ],
      ),
    );
  }

  void _showMessage(String message) {
    if (!mounted) return;

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(message), duration: const Duration(seconds: 5)),
    );
  }

  String _formatDate(DateTime dt) {
    final day = dt.day.toString().padLeft(2, '0');
    final month = dt.month.toString().padLeft(2, '0');
    final year = dt.year;

    final hour = dt.hour.toString().padLeft(2, '0');
    final minute = dt.minute.toString().padLeft(2, '0');

    return '$day/$month/$year $hour:$minute';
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
              (item) => Padding(
                padding: const EdgeInsets.only(bottom: 6),
                child: Text(
                  '• $item',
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
