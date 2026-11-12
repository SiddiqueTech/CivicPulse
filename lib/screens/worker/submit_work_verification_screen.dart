import 'dart:typed_data';

import 'package:flutter/material.dart';

import '../../models/local_issue_report.dart';
import '../../services/demo_civic_store.dart';
import '../../services/user_profile_store.dart';
import '../../theme/app_palette.dart';
import '../../widgets/theme_toggle_button.dart';

/// Worker reviews completion details and submits completed work to Admin.
///
/// After submission the task moves to 'Submitted for verification' — it is
/// NOT automatically resolved. Admin must verify before resolution.
class SubmitWorkVerificationScreen extends StatefulWidget {
  const SubmitWorkVerificationScreen({super.key, required this.report});

  final LocalIssueReport report;

  @override
  State<SubmitWorkVerificationScreen> createState() =>
      _SubmitWorkVerificationScreenState();
}

class _SubmitWorkVerificationScreenState
    extends State<SubmitWorkVerificationScreen> {
  bool _submitting = false;

  @override
  Widget build(BuildContext context) {
    final profile = UserProfileStore.instance.profile;
    final isAssigned = widget.report.assignedTo == profile.name ||
        widget.report.assignedWorkerName == profile.name;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Submit for Verification'),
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

          if (!isAssigned) {
            return _NotAssignedScreen(report: current);
          }

          final hasBefore = current.beforePhotoBytes != null;
          final hasAfter = current.afterPhotoBytes != null;
          final hasNote = current.completionNote != null &&
              current.completionNote!.isNotEmpty;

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
                        'Review Before Submission',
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
                        icon: Icons.person_outline,
                        label: 'Assigned To',
                        value: current.assignedWorkerName ?? current.assignedTo ?? 'Unassigned',
                      ),
                      _DetailRow(
                        icon: Icons.event_outlined,
                        label: 'Completed At',
                        value: current.completedAt != null
                            ? _formatDate(current.completedAt!)
                            : 'Not set',
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 18),
              Text(
                'Completion Details',
                style: Theme.of(context).textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.w800,
                      color: context.palette.textPrimary,
                    ),
              ),
              const SizedBox(height: 10),
              if (hasNote)
                _InfoRow(
                  icon: Icons.description_outlined,
                  label: 'Completion Note',
                  value: current.completionNote!,
                )
              else
                _MissingRow(label: 'Completion note not provided'),
              const SizedBox(height: 12),
              if (hasBefore)
                _EvidencePreview(
                  label: 'Before-work photo',
                  imageBytes: current.beforePhotoBytes!,
                )
              else
                _MissingRow(label: 'Before-work photo not provided'),
              const SizedBox(height: 12),
              if (hasAfter)
                _EvidencePreview(
                  label: 'After-work photo',
                  imageBytes: current.afterPhotoBytes!,
                )
              else
                _MissingRow(label: 'After-work photo not provided'),
              const SizedBox(height: 20),
              _ReadinessBox(
                hasNote: hasNote,
                hasBefore: hasBefore,
                hasAfter: hasAfter,
              ),
              const SizedBox(height: 22),
              SizedBox(
                width: double.infinity,
                height: 52,
                child: FilledButton(
                  onPressed: _submitting ||
                          (!hasNote || !hasBefore || !hasAfter)
                      ? null
                      : _submit,
                  child: _submitting
                      ? const SizedBox(
                          height: 20,
                          width: 20,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : const Text('Submit to Admin for Verification'),
                ),
              ),
              const SizedBox(height: 10),
              _InfoBox(
                title: 'What happens next?',
                icon: Icons.info_outline,
                color: context.palette.info,
                children: const [
                  'Your submission will be reviewed by the Admin.',
                  'The task status becomes “Submitted for Verification”.',
                  'Admin may approve (Resolved) or request corrections.',
                  'Work is not Resolved until Admin verifies it.',
                ],
              ),
            ],
          );
        },
      ),
    );
  }

  Future<void> _submit() async {
    final canSubmit = DemoCivicStore.instance
        .canTransition(widget.report.status, 'Submitted for verification');
    if (!canSubmit) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('This task cannot be submitted at this stage.')),
      );
      return;
    }

    setState(() => _submitting = true);

    final ok = DemoCivicStore.instance.submitForVerification(
      widget.report,
      actor: UserProfileStore.instance.profile.name,
    );

    if (!mounted) return;
    setState(() => _submitting = false);

    if (ok) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Submitted to Admin for verification.'),
        ),
      );
      Navigator.pop(context);
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Submission failed. Please try again.')),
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

class _InfoRow extends StatelessWidget {
  final IconData icon;
  final String label;
  final String value;

  const _InfoRow({
    required this.icon,
    required this.label,
    required this.value,
  });

  @override
  Widget build(BuildContext context) {
    final colors = context.palette;
    return Card(
      child: ListTile(
        leading: Icon(icon, color: colors.primary),
        title: Text(label),
        subtitle: Text(
          value,
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(color: colors.textSecondary),
        ),
        trailing: const Icon(Icons.check_circle, color: Colors.green),
      ),
    );
  }
}

class _MissingRow extends StatelessWidget {
  final String label;

  const _MissingRow({required this.label});

  @override
  Widget build(BuildContext context) {
    final colors = context.palette;
    return Card(
      child: ListTile(
        leading: Icon(Icons.error_outline, color: colors.error),
        title: Text(label),
        trailing: const Icon(Icons.cancel, color: Colors.red),
      ),
    );
  }
}

class _EvidencePreview extends StatelessWidget {
  final String label;
  final Uint8List imageBytes;

  const _EvidencePreview({required this.label, required this.imageBytes});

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
              height: 160,
              width: double.infinity,
              fit: BoxFit.cover,
            ),
          ),
        ],
      ),
    );
  }
}

class _ReadinessBox extends StatelessWidget {
  final bool hasNote;
  final bool hasBefore;
  final bool hasAfter;

  const _ReadinessBox({
    required this.hasNote,
    required this.hasBefore,
    required this.hasAfter,
  });

  @override
  Widget build(BuildContext context) {
    final colors = context.palette;
    final allReady = hasNote && hasBefore && hasAfter;
    return Card(
      color: allReady
          ? colors.successContainer.withValues(alpha: 0.6)
          : colors.warningContainer.withValues(alpha: 0.6),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Row(
          children: [
            Icon(
              allReady ? Icons.check_circle : Icons.warning,
              color: allReady ? colors.success : colors.warning,
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    allReady ? 'Ready to submit' : 'Incomplete submission',
                    style: TextStyle(
                      fontWeight: FontWeight.w800,
                      color: colors.textPrimary,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    allReady
                        ? 'All completion details and photos are attached.'
                        : 'Provide all required items before submitting.',
                    style: TextStyle(
                      fontSize: 13,
                      color: colors.textSecondary,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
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
              'Not assigned to you',
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.titleLarge?.copyWith(
                    fontWeight: FontWeight.w800,
                    color: colors.textPrimary,
                  ),
            ),
            const SizedBox(height: 8),
            Text(
              'You can only submit work for tasks assigned to your account.',
              textAlign: TextAlign.center,
              style: TextStyle(color: colors.textSecondary),
            ),
            const SizedBox(height: 24),
            SizedBox(
              width: double.infinity,
              height: 50,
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
