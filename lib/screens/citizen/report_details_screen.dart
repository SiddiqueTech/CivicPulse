import 'package:flutter/material.dart';

import '../../models/issue_report_draft.dart';
import '../../theme/app_palette.dart';
import '../../widgets/report_step_indicator.dart';
import '../../widgets/theme_toggle_button.dart';
import 'report_photo_screen.dart';

class ReportDetailsScreen extends StatefulWidget {
  final IssueReportDraft draft;
  const ReportDetailsScreen({super.key, required this.draft});

  @override
  State<ReportDetailsScreen> createState() => _ReportDetailsScreenState();
}

class _ReportDetailsScreenState extends State<ReportDetailsScreen> {
  late final TextEditingController desc;

  @override
  void initState() {
    super.initState();
    desc = TextEditingController(text: widget.draft.description);
  }

  @override
  void dispose() {
    desc.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.palette;
    return Scaffold(
      appBar: AppBar(
        title: const Text('Issue Details'),
        actions: const [ThemeToggleButton()],
        bottom: const ReportStepIndicator(currentStep: 2),
      ),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(20),
          children: [
            const _Step('STEP 2 OF 5', 'Tell us what happened'),
            const SizedBox(height: 8),
            Text(
              'Give us a few details so the right team can help.',
              style: TextStyle(color: colors.textSecondary, fontSize: 14),
            ),
            const SizedBox(height: 22),
            const _Label('Issue category'),
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: colors.primaryContainer,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: colors.border),
              ),
              child: Row(
                children: [
                  Icon(Icons.category_outlined, color: colors.primary),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      widget.draft.category,
                      style: TextStyle(
                        fontWeight: FontWeight.w700,
                        color: colors.textPrimary,
                      ),
                    ),
                  ),
                  Icon(Icons.check_circle, color: colors.primary),
                ],
              ),
            ),
            const SizedBox(height: 18),
            const _Label('Description *'),
            TextField(
              controller: desc,
              minLines: 4,
              maxLines: 6,
              maxLength: 500,
              decoration: _dec(
                context,
                'Describe the issue and where you noticed it...',
              ),
            ),
            const SizedBox(height: 24),
            SizedBox(
              height: 54,
              child: ElevatedButton(
                onPressed: () {
                  if (desc.text.trim().length < 10) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(
                        content: Text('Please enter at least 10 characters.'),
                      ),
                    );
                    return;
                  }
                  widget.draft.description = desc.text.trim();
                  Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (_) => ReportPhotoScreen(draft: widget.draft),
                    ),
                  );
                },
                style: _btn(context),
                child: const Text('Continue'),
              ),
            ),
          ],
        ),
      ),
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

class _Label extends StatelessWidget {
  final String text;
  const _Label(this.text);

  @override
  Widget build(BuildContext c) => Padding(
    padding: const EdgeInsets.only(bottom: 8),
    child: Text(
      text,
      style: TextStyle(
        fontSize: 14,
        fontWeight: FontWeight.w700,
        color: c.palette.textPrimary,
      ),
    ),
  );
}

InputDecoration _dec(BuildContext context, String hint) =>
    InputDecoration(hintText: hint, contentPadding: const EdgeInsets.all(14));

ButtonStyle _btn(BuildContext context) {
  final colors = context.palette;
  return ElevatedButton.styleFrom(
    backgroundColor: colors.primary,
    foregroundColor: colors.onPrimary,
    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
  );
}
