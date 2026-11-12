import 'package:flutter/material.dart';

import '../../models/local_issue_report.dart';
import '../../services/demo_civic_store.dart';
import '../../theme/app_palette.dart';
import '../../widgets/theme_toggle_button.dart';

/// Admin reviews a citizen report and verifies or rejects it.
///
/// A verified incident becomes eligible for worker assignment. A rejected
/// incident records the reason and history. No automatic merging occurs.
class VerifyRejectReportScreen extends StatefulWidget {
  const VerifyRejectReportScreen({super.key, required this.report});

  final LocalIssueReport report;

  @override
  State<VerifyRejectReportScreen> createState() =>
      _VerifyRejectReportScreenState();
}

class _VerifyRejectReportScreenState extends State<VerifyRejectReportScreen> {
  final _reasonController = TextEditingController();
  bool _submitting = false;

  @override
  void dispose() {
    _reasonController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Verify or Reject Report'),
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

          if (current.status != 'Reported' && current.status != 'Verified') {
            return _WrongStateScreen(
              currentStatus: current.status,
              onBack: () => Navigator.pop(context),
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
                        label: 'Current Status',
                        value: current.status,
                      ),
                      _DetailRow(
                        icon: Icons.event_outlined,
                        label: 'Submitted',
                        value: _formatDate(current.createdAt),
                      ),
                      if (current.photoBytes != null) ...[
                        const SizedBox(height: 12),
                        ClipRRect(
                          borderRadius: BorderRadius.circular(12),
                          child: Image.memory(
                            current.photoBytes!,
                            height: 180,
                            width: double.infinity,
                            fit: BoxFit.cover,
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 20),
              const _StepLabel('Decision'),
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
                  onPressed: _submitting ? null : () => _showRejectDialog(current),
                  icon: const Icon(Icons.cancel_outlined),
                  label: const Text('Reject Report'),
                ),
              ),
              if (current.status == 'Verified') ...[
                const SizedBox(height: 20),
                _InfoBox(
                  title: 'Already verified',
                  icon: Icons.info_outline,
                  color: context.palette.info,
                  children: const [
                    'This report has already been verified and is eligible for assignment.',
                    'Use “Assign to Worker” from the incident details screen.',
                  ],
                ),
              ],
              const SizedBox(height: 22),
              _InfoBox(
                title: 'What verification means',
                icon: Icons.info_outline,
                color: context.palette.info,
                children: const [
                  'Verifying confirms the report is valid and actionable.',
                  'A verified incident becomes eligible for worker assignment.',
                  'Rejecting records the reason and marks the report as Rejected.',
                  'All decisions are recorded in the incident history.',
                ],
              ),
            ],
          );
        },
      ),
    );
  }

  void _showRejectDialog(LocalIssueReport report) {
    showDialog(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Reject Report'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Text(
              'Please provide a reason for rejecting this report.',
            ),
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
                    _reject(report);
                  },
            child: const Text('Reject'),
          ),
        ],
      ),
    );
  }

  Future<void> _verify(LocalIssueReport report) async {
    setState(() => _submitting = true);
    final ok = DemoCivicStore.instance.verifyReport(
      report,
      actor: 'Admin',
    );
    if (!mounted) return;
    setState(() => _submitting = false);
    if (ok) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Report verified. Eligible for assignment.')),
      );
      Navigator.pop(context);
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Could not verify this report.')),
      );
    }
  }

  Future<void> _reject(LocalIssueReport report) async {
    final reason = _reasonController.text.trim();
    final ok = DemoCivicStore.instance.rejectReport(
      report,
      reason,
      actor: 'Admin',
    );
    if (!mounted) return;
    if (ok) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Report rejected: $reason')),
      );
      Navigator.pop(context);
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Could not reject this report.')),
      );
    }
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

  const _WrongStateScreen({
    required this.currentStatus,
    required this.onBack,
  });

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
              'Cannot verify or reject',
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.titleLarge?.copyWith(
                    fontWeight: FontWeight.w800,
                    color: colors.textPrimary,
                  ),
            ),
            const SizedBox(height: 8),
            Text(
              'This report is currently “$currentStatus” and cannot be verified or rejected at this stage.',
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
