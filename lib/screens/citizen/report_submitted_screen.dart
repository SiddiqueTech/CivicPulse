import 'package:flutter/material.dart';

import '../../models/issue_report_draft.dart';
import '../../theme/app_palette.dart';
import '../../widgets/theme_toggle_button.dart';
import '../shared/dashboard_return.dart';

/// Legacy success screen. Report submission now happens on the review
/// screen, which returns straight to the Citizen dashboard, so nothing
/// navigates here anymore. If this route is ever reached, it shows the
/// confirmation briefly and auto-returns to the dashboard instead of
/// waiting on "View Report" / "View My Reports" buttons.
class ReportSubmittedScreen extends StatefulWidget {
  const ReportSubmittedScreen({
    super.key,
    required this.draft,
    this.citizenName,
    this.citizenEmail,
    this.citizenId,
  });

  final IssueReportDraft draft;
  final String? citizenName;
  final String? citizenEmail;
  final String? citizenId;

  @override
  State<ReportSubmittedScreen> createState() => _ReportSubmittedScreenState();
}

class _ReportSubmittedScreenState extends State<ReportSubmittedScreen> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      returnToDashboard(context, message: 'Report submitted successfully.');
    });
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.palette;
    return Scaffold(
      appBar: AppBar(actions: const [ThemeToggleButton()]),
      body: SafeArea(
        child: Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              CircleAvatar(
                radius: 48,
                backgroundColor: colors.primaryContainer,
                child: Icon(
                  Icons.check_circle_rounded,
                  size: 70,
                  color: colors.primary,
                ),
              ),
              const SizedBox(height: 22),
              Text(
                'Report Submitted',
                textAlign: TextAlign.center,
                style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                  fontWeight: FontWeight.w800,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
