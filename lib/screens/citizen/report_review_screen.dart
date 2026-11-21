import 'package:flutter/material.dart';

import '../../models/issue_report_draft.dart';
import '../../services/demo_accounts.dart';
import '../../services/user_profile_store.dart';
import '../../theme/app_palette.dart';
import '../../widgets/theme_toggle_button.dart';
import 'report_submitted_screen.dart';

class ReportReviewScreen extends StatelessWidget {
  final IssueReportDraft draft;
  const ReportReviewScreen({super.key, required this.draft});

  @override
  Widget build(BuildContext context) {
    final colors = context.palette;
    final hasPhoto = draft.photoBytes != null;
    return Scaffold(
      appBar: AppBar(
        title: const Text('Review Report'),
        actions: const [ThemeToggleButton()],
      ),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(20),
          children: [
            const _Step('STEP 5 OF 5', 'Check before submitting'),
            const SizedBox(height: 8),
            Text(
              'Please make sure the details below are correct.',
              style: TextStyle(color: colors.textSecondary, fontSize: 14),
            ),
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
                  if (draft.landmark.isNotEmpty) ...[
                    const SizedBox(height: 16),
                    _item(
                      context,
                      Icons.near_me_outlined,
                      'Nearby landmark',
                      draft.landmark,
                    ),
                  ],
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
                      borderRadius: BorderRadius.circular(12),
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
            const SizedBox(height: 14),
            Text(
              'After submission, your report can be tracked from My Reports.',
              style: TextStyle(fontSize: 13, color: colors.textSecondary),
            ),
            const SizedBox(height: 22),
            SizedBox(
              height: 50,
              child: ElevatedButton.icon(
                onPressed: () => Navigator.pushReplacement(
                  context,
                  MaterialPageRoute(
                    builder: (_) => ReportSubmittedScreen(
                      draft: draft,
                      citizenName: UserProfileStore.instance.profile.name,
                      citizenEmail: UserProfileStore.instance.profile.email,
                      citizenId: DemoAccountService.instance
                          .currentAccount
                          ?.citizenId,
                    ),
                  ),
                ),
                icon: const Icon(Icons.send_rounded),
                label: const Text('Submit Report'),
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
