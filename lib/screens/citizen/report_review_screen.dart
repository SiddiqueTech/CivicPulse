import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';

import '../../models/issue_report_draft.dart';
import '../../services/auth_service.dart';
import '../../services/firestore_service.dart';
import '../../services/user_profile_store.dart';
import '../../theme/app_palette.dart';
import '../../widgets/report_step_indicator.dart';
import '../../widgets/theme_toggle_button.dart';
import '../shared/dashboard_return.dart';

class ReportReviewScreen extends StatefulWidget {
  final IssueReportDraft draft;
  const ReportReviewScreen({super.key, required this.draft});

  @override
  State<ReportReviewScreen> createState() => _ReportReviewScreenState();
}

class _ReportReviewScreenState extends State<ReportReviewScreen> {
  bool _isSubmitting = false;

  /// Submits the report, then returns straight to the Citizen dashboard
  /// (Home tab) with a success snackbar. On failure the user stays on
  /// this screen so they can retry.
  Future<void> _submitReport() async {
    if (_isSubmitting) return;

    // Firestore security rules require a verified email for report
    // creation, so enforce that gate before attempting the write.
    final user = FirebaseAuth.instance.currentUser;
    if (AuthService.userNeedsVerification(user)) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Your email address is not verified. Please verify your email before submitting reports.',
          ),
        ),
      );
      return;
    }

    setState(() => _isSubmitting = true);
    try {
      await FirestoreService.instance.createReport(
        citizenId: user?.uid ?? '',
        citizenName: UserProfileStore.instance.profile.name,
        category: widget.draft.category,
        description: widget.draft.description,
        latitude: widget.draft.latitude ?? 0.0,
        longitude: widget.draft.longitude ?? 0.0,
        address: widget.draft.address,
        departmentId: FirestoreService.instance.categoryToDepartmentId(
          widget.draft.category,
        ),
      );
      if (!mounted) return;
      returnToDashboard(context, message: 'Report submitted successfully.');
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(FirestoreService.friendlyError(e))),
      );
    } finally {
      if (mounted) setState(() => _isSubmitting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.palette;
    final draft = widget.draft;
    final hasPhoto = draft.photoBytes != null;
    return Scaffold(
      appBar: AppBar(
        title: const Text('Review Report'),
        actions: const [ThemeToggleButton()],
        bottom: const ReportStepIndicator(currentStep: 5),
      ),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(20),
          children: [
            const _Step('STEP 5 OF 5', 'Check before submitting'),
            const SizedBox(height: 20),
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: colors.surfaceElevated,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: colors.border),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'CATEGORY',
                    style: TextStyle(
                      fontSize: 11.5,
                      color: colors.textMuted,
                      fontWeight: FontWeight.w700,
                      letterSpacing: 0.5,
                    ),
                  ),
                  const SizedBox(height: 5),
                  Text(
                    draft.category,
                    style: TextStyle(
                      fontSize: 19,
                      fontWeight: FontWeight.w800,
                      color: colors.textPrimary,
                    ),
                  ),
                  const Divider(height: 28),
                  _item(
                    context,
                    Icons.description_outlined,
                    'Description',
                    draft.description,
                  ),
                  const SizedBox(height: 16),
                  _item(
                    context,
                    Icons.location_on_outlined,
                    'Location',
                    draft.address,
                  ),
                  const SizedBox(height: 16),
                  _item(
                    context,
                    Icons.photo_camera_outlined,
                    'Photo',
                    hasPhoto ? 'Photo added' : 'No photo added',
                  ),
                  if (hasPhoto) ...[
                    const SizedBox(height: 12),
                    ClipRRect(
                      borderRadius: BorderRadius.circular(16),
                      child: Image.memory(
                        draft.photoBytes!,
                        height: 180,
                        width: double.infinity,
                        fit: BoxFit.cover,
                      ),
                    ),
                  ],
                ],
              ),
            ),
            const SizedBox(height: 22),
            SizedBox(
              height: 54,
              child: ElevatedButton.icon(
                onPressed: _isSubmitting ? null : _submitReport,
                icon: _isSubmitting
                    ? const SizedBox(
                        width: 20,
                        height: 20,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Icon(Icons.send_rounded),
                label: Text(_isSubmitting ? 'Submitting...' : 'Submit Report'),
              ),
            ),
          ],
        ),
      ),
    );
  }

  static Widget _item(
    BuildContext context,
    IconData icon,
    String label,
    String value,
  ) {
    final colors = context.palette;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(icon, color: colors.primary, size: 19),
        const SizedBox(width: 10),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                label,
                style: TextStyle(fontSize: 12, color: colors.textMuted),
              ),
              const SizedBox(height: 4),
              Text(
                value.isEmpty ? 'Not provided' : value,
                style: TextStyle(fontSize: 14, color: colors.textPrimary),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _Step extends StatelessWidget {
  final String step, title;
  const _Step(this.step, this.title);

  @override
  Widget build(BuildContext c) {
    final colors = c.palette;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          step,
          style: TextStyle(
            color: colors.primary,
            fontSize: 12,
            fontWeight: FontWeight.w800,
            letterSpacing: 1,
          ),
        ),
        const SizedBox(height: 7),
        Text(
          title,
          style: TextStyle(
            fontSize: 24,
            fontWeight: FontWeight.w800,
            color: colors.textPrimary,
          ),
        ),
      ],
    );
  }
}
