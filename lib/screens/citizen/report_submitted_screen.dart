import 'package:flutter/material.dart';

import '../../models/issue_report_draft.dart';
import '../../models/local_issue_report.dart';
import '../../services/demo_civic_store.dart';
import '../../theme/app_palette.dart';
import '../../widgets/theme_toggle_button.dart';
import '../shared/app_screens.dart';
import 'citizen_dashboard_screen.dart';

class ReportSubmittedScreen extends StatelessWidget {
  ReportSubmittedScreen({
    super.key,
    required this.draft,
    this.citizenName,
    this.citizenEmail,
    this.citizenId,
  }) : report = DemoCivicStore.instance.submitReport(
          draft,
          citizenName: citizenName,
          citizenEmail: citizenEmail,
          citizenId: citizenId,
        );

  final IssueReportDraft draft;
  final String? citizenName;
  final String? citizenEmail;
  final String? citizenId;
  final LocalIssueReport report;

  @override
  Widget build(BuildContext context) {
    final colors = context.palette;
    return Scaffold(
      appBar: AppBar(actions: const [ThemeToggleButton()]),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(24),
          children: [
            const SizedBox(height: 24),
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
              style: Theme.of(
                context,
              ).textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.w800),
            ),
            const SizedBox(height: 8),
            Text(
              'Your report is saved for this app session. No city service is connected.',
              textAlign: TextAlign.center,
              style: Theme.of(
                context,
              ).textTheme.bodyMedium?.copyWith(color: colors.textSecondary),
            ),
            const SizedBox(height: 22),
            Card(
              child: Padding(
                padding: const EdgeInsets.all(18),
                child: Column(
                  children: [
                    Text(
                      'DEMO REPORT ID',
                      style: TextStyle(
                        fontSize: 11.5,
                        letterSpacing: .8,
                        fontWeight: FontWeight.bold,
                        color: colors.textMuted,
                      ),
                    ),
                    const SizedBox(height: 7),
                    Text(
                      report.id,
                      style: Theme.of(context).textTheme.titleLarge?.copyWith(
                        fontWeight: FontWeight.w800,
                        color: colors.primary,
                      ),
                    ),
                    const Divider(height: 24),
                    _row(context, 'Category', draft.category),
                    const SizedBox(height: 8),
                    _row(context, 'Location', draft.address),
                    const SizedBox(height: 8),
                    _row(context, 'Status', report.status),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 20),
            SizedBox(
              width: double.infinity,
              child: FilledButton(
                onPressed: () => Navigator.pushAndRemoveUntil(
                  context,
                  MaterialPageRoute(
                    builder: (_) => const CitizenDashboardScreen(),
                  ),
                  (r) => false,
                ),
                child: const Text('Back to Home'),
              ),
            ),
            TextButton(
              onPressed: () => Navigator.push(
                context,
                MaterialPageRoute(builder: (_) => const MyReportsScreen()),
              ),
              child: const Text('View My Reports'),
            ),
          ],
        ),
      ),
    );
  }

  static Widget _row(BuildContext context, String label, String value) {
    final colors = context.palette;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label, style: TextStyle(color: colors.textSecondary)),
        const SizedBox(width: 12),
        Expanded(
          child: Text(
            value.isEmpty ? 'Not provided' : value,
            textAlign: TextAlign.end,
            style: TextStyle(color: colors.textPrimary),
          ),
        ),
      ],
    );
  }
}
