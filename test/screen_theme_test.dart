import 'package:civic_pulse/models/issue_report_draft.dart';
import 'package:civic_pulse/models/local_issue_report.dart';
import 'package:civic_pulse/screens/admin/admin_screens.dart';
import 'package:civic_pulse/screens/auth/login_screen.dart';
import 'package:civic_pulse/screens/auth/onboarding_one_screen.dart';
import 'package:civic_pulse/screens/auth/onboarding_three_screen.dart';
import 'package:civic_pulse/screens/auth/onboarding_two_screen.dart';
import 'package:civic_pulse/screens/auth/otp_screen.dart';
import 'package:civic_pulse/screens/auth/password_screens.dart';
import 'package:civic_pulse/screens/auth/signup_screen.dart';
import 'package:civic_pulse/screens/auth/splash_screen.dart';
import 'package:civic_pulse/screens/auth/worker_pending_approval_screen.dart';
import 'package:civic_pulse/screens/citizen/category_screen.dart';
import 'package:civic_pulse/screens/citizen/citizen_dashboard_screen.dart';
import 'package:civic_pulse/screens/citizen/report_details_screen.dart';
import 'package:civic_pulse/screens/citizen/report_location_screen.dart';
import 'package:civic_pulse/screens/citizen/report_photo_screen.dart';
import 'package:civic_pulse/screens/citizen/report_review_screen.dart';
import 'package:civic_pulse/screens/citizen/report_submitted_screen.dart';
import 'package:civic_pulse/screens/settings/settings_screen.dart';
import 'package:civic_pulse/screens/shared/app_screens.dart';
import 'package:civic_pulse/screens/worker/worker_screens.dart';
import 'package:civic_pulse/theme/app_theme.dart';
import 'package:civic_pulse/theme/theme_controller.dart';
import 'package:civic_pulse/widgets/theme_toggle_button.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  final draft = IssueReportDraft(
    category: 'Roads',
    description: 'A large pothole is blocking the left lane near the market.',
    landmark: 'Opposite the main market',
    address: 'Main Market, Sahiwal, Punjab',
    photoLabel: 'Sample issue photo added',
  );

  final report = LocalIssueReport(
    id: 'CP-2026-1043',
    category: 'Roads',
    description: 'A large pothole is blocking the left lane near the market.',
    address: 'Main Market, Sahiwal, Punjab',
    createdAt: DateTime(2026, 10, 22),
    status: 'Assigned',
    assignedTo: 'Demo Roads Team',
  );

  final screens = <String, Widget>{
    'Splash': const SplashScreen(),
    'Onboarding 1': const OnboardingOneScreen(),
    'Onboarding 2': const OnboardingTwoScreen(),
    'Onboarding 3': const OnboardingThreeScreen(),
    'Login': const LoginScreen(),
    'Signup': const SignupScreen(),
    'OTP': const OtpScreen(email: 'citizen@example.com', name: 'Citizen'),
    'Forgot password': const ForgotPasswordScreen(),
    'Reset password': const ResetPasswordScreen(email: 'citizen@example.com'),
    'Worker pending': const WorkerPendingApprovalScreen(
      name: 'Worker',
      department: 'Roads & Infrastructure',
    ),
    'Citizen dashboard': const CitizenDashboardScreen(),
    'Categories': const CategoryScreen(),
    'Report details': ReportDetailsScreen(draft: draft),
    'Report photo': ReportPhotoScreen(draft: draft),
    'Report location': ReportLocationScreen(draft: draft),
    'Report review': ReportReviewScreen(draft: draft),
    'Report submitted': ReportSubmittedScreen(draft: draft),
    'My reports': const MyReportsScreen(),
    'Incident history': const IncidentHistoryScreen(),
    'Report tracking': ReportTrackingScreen(report: report),
    'Notifications': const NotificationsScreen(),
    'Citizen profile': const CitizenProfileScreen(),
    'Search reports': const SearchReportsScreen(),
    'Help': const HelpScreen(),
    'Contact support': const ContactSupportScreen(),
    'About': const AboutCivicPulseScreen(),
    'Settings': const SettingsScreen(),
    'Worker dashboard': const WorkerDashboardScreen(),
    'Worker task details': WorkerTaskDetailsScreen(report: report),
    'Worker update task': UpdateTaskStatusScreen(report: report),
    'Worker completion': WorkEvidenceScreen(report: report),
    'Worker profile': const WorkerProfileScreen(),
    'Admin dashboard': const AdminDashboardScreen(),
    'Admin incidents': const AllReportedIncidentsScreen(),
    'Admin incident details': AdminIncidentDetailsScreen(report: report),
    'Admin assign incident': AssignIncidentScreen(report: report),
    'Admin duplicate review': const DuplicateReviewScreen(),
    'Admin departments': const DepartmentManagementScreen(),
    'Admin workers': const WorkerManagementScreen(),
    'Admin progress': const WorkProgressScreen(),
    'Admin analytics': const AnalyticsScreen(),
    'Admin profile': const AdminProfileScreen(),
  };

  for (final mode in <ThemeMode>[ThemeMode.light, ThemeMode.dark]) {
    for (final entry in screens.entries) {
      testWidgets('${entry.key} renders in ${mode.name} mode with one toggle', (
        tester,
      ) async {
        tester.view.physicalSize = const Size(390, 844);
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        ThemeController.resetForTesting(value: mode);

        await tester.pumpWidget(
          MaterialApp(
            theme: AppTheme.light,
            darkTheme: AppTheme.dark,
            themeMode: mode,
            home: entry.value,
          ),
        );
        await tester.pumpAndSettle();

        expect(
          tester.takeException(),
          isNull,
          reason: '${entry.key} should render without exceptions',
        );
        expect(
          find.byType(ThemeToggleButton),
          findsOneWidget,
          reason: '${entry.key} should expose exactly one shared theme toggle',
        );
      });
    }
  }
}
