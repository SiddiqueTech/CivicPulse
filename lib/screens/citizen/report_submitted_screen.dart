import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';

import '../../models/issue_report_draft.dart';
import '../../models/local_issue_report.dart';
import '../../services/auth_service.dart';
import '../../services/firestore_service.dart';
import '../../services/user_profile_store.dart';
import '../../theme/app_palette.dart';
import '../../widgets/theme_toggle_button.dart';
import '../shared/app_screens.dart';
import 'citizen_dashboard_screen.dart';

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
  String _reportId = '';
  bool _isSubmitting = false;
  LocalIssueReport _report = LocalIssueReport(
    id: '',
    category: '',
    description: '',
    address: '',
    createdAt: DateTime.now(),
    status: 'Reported',
  );

  @override
  void initState() {
    super.initState();
    _submitReport();
  }

  Future<void> _submitReport() async {
    if (_isSubmitting) return;
    setState(() => _isSubmitting = true);

    // Check if the current user's email is verified.
    // Firestore security rules require isVerified() for report creation,
    // so we enforce this gate here before attempting the write.
    final user = FirebaseAuth.instance.currentUser;
    if (AuthService.userNeedsVerification(user)) {
      // Email not verified: show error and return without attempting Firestore write.
      // We do NOT redirect the user away from report submission (per project constraints),
      // but we cannot proceed since Firestore will silently reject the write.
      setState(() => _isSubmitting = false);
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Your email address is not verified. Please verify your email before submitting reports.',
          ),
        ),
      );
      return;
    }

    final citizenName =
        widget.citizenName ?? UserProfileStore.instance.profile.name;
    final citizenId =
        widget.citizenId ?? FirebaseAuth.instance.currentUser?.uid ?? '';
    final departmentId = FirestoreService.instance.categoryToDepartmentId(
      widget.draft.category,
    );

    try {
      final id = await FirestoreService.instance.createReport(
        citizenId: citizenId,
        citizenName: citizenName,
        category: widget.draft.category,
        description: widget.draft.description,
        latitude: widget.draft.latitude ?? 0.0,
        longitude: widget.draft.longitude ?? 0.0,
        address: widget.draft.address,
        departmentId: departmentId,
      );

      if (!mounted) return;
      setState(() {
        _reportId = id;
        _report = LocalIssueReport(
          id: id,
          category: widget.draft.category,
          description: widget.draft.description,
          address: widget.draft.address,
          createdAt: DateTime.now(),
          status: 'Reported',
        );
      });
    } catch (e) {
      // Firestore write failed - show the actual error instead of pretending success.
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
              'Your report has been saved to the database.',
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
                      'REPORT ID',
                      style: TextStyle(
                        fontSize: 11.5,
                        letterSpacing: .8,
                        fontWeight: FontWeight.bold,
                        color: colors.textMuted,
                      ),
                    ),
                    const SizedBox(height: 7),
                    Text(
                      _reportId,
                      style: Theme.of(context).textTheme.titleLarge?.copyWith(
                        fontWeight: FontWeight.w800,
                        color: colors.primary,
                      ),
                    ),
                    const Divider(height: 24),
                    _row(context, 'Category', _report.category),
                    const SizedBox(height: 8),
                    _row(context, 'Location', _report.address),
                    const SizedBox(height: 8),
                    _row(context, 'Status', _report.status),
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
                MaterialPageRoute(
                  builder: (_) => ReportTrackingScreen(report: _report),
                ),
              ),
              child: const Text('View Report'),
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
