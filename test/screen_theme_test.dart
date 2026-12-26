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

import 'firebase_test_setup.dart';

/// Pumps frames until the widget tree settles, or until [maxFrames] is hit.
///
/// [WidgetTester.pumpAndSettle] cannot be used on screens that render a
/// continuously animating progress indicator, which never settles and makes
/// it time out. This bounded equivalent stops as soon as no frame is
/// scheduled, and always stops at [maxFrames].
Future<void> pumpFrames(WidgetTester tester, {int maxFrames = 30}) async {
  for (var i = 0; i < maxFrames; i++) {
    await tester.pump(const Duration(milliseconds: 100));
    if (!tester.binding.hasScheduledFrame) return;
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(initializeTestFirebase);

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

  /// Every screen in the app, paired with whether its design exposes a theme
  /// toggle.
  ///
  /// The rule used throughout the app is that a screen shows a
  /// [ThemeToggleButton] only when its own `AppBar` declares
  /// `actions: const [ThemeToggleButton()]`.
  ///
  /// `hasThemeToggle: false` marks screens deliberately designed without one:
  /// their `AppBar` declares no `actions` at all (or the screen has no
  /// `AppBar` when presented as the root route). These are:
  /// `MyReportsScreen`, `IncidentHistoryScreen`, `ReportTrackingScreen`,
  /// `NotificationsScreen`, `CitizenProfileScreen`, `SearchReportsScreen`,
  /// `HelpScreen`, `ContactSupportScreen`, `AboutCivicPulseScreen` (all in
  /// `shared/app_screens.dart`), `WorkerProfileScreen`,
  /// `AllReportedIncidentsScreen` and `WorkerManagementScreen`.
  ///
  /// [SplashScreen] is marked `true` because it auto-navigates to the login
  /// screen - which does declare the toggle - within the pumped window.
  final screens = <String, ({Widget screen, bool hasThemeToggle})>{
    'Splash': (screen: const SplashScreen(), hasThemeToggle: true),
    'Onboarding 1': (screen: const OnboardingOneScreen(), hasThemeToggle: true),
    'Onboarding 2': (screen: const OnboardingTwoScreen(), hasThemeToggle: true),
    'Onboarding 3': (
      screen: const OnboardingThreeScreen(),
      hasThemeToggle: true,
    ),
    'Login': (screen: const LoginScreen(), hasThemeToggle: true),
    'Signup': (screen: const SignupScreen(), hasThemeToggle: true),
    'OTP': (
      screen: const OtpScreen(email: 'citizen@example.com', name: 'Citizen'),
      hasThemeToggle: true,
    ),
    'Forgot password': (
      screen: const ForgotPasswordScreen(),
      hasThemeToggle: true,
    ),
    'Reset password': (
      screen: const ResetPasswordScreen(email: 'citizen@example.com'),
      hasThemeToggle: true,
    ),
    'Worker pending': (
      screen: const WorkerPendingApprovalScreen(
        name: 'Worker',
        department: 'Roads & Infrastructure',
      ),
      hasThemeToggle: true,
    ),
    'Citizen dashboard': (
      screen: const CitizenDashboardScreen(),
      hasThemeToggle: true,
    ),
    'Categories': (screen: const CategoryScreen(), hasThemeToggle: true),
    'Report details': (
      screen: ReportDetailsScreen(draft: draft),
      hasThemeToggle: true,
    ),
    'Report photo': (
      screen: ReportPhotoScreen(draft: draft),
      hasThemeToggle: true,
    ),
    'Report location': (
      screen: ReportLocationScreen(draft: draft),
      hasThemeToggle: true,
    ),
    'Report review': (
      screen: ReportReviewScreen(draft: draft),
      hasThemeToggle: true,
    ),
    'Report submitted': (
      screen: ReportSubmittedScreen(draft: draft),
      hasThemeToggle: true,
    ),
    'My reports': (screen: const MyReportsScreen(), hasThemeToggle: false),
    'Incident history': (
      screen: const IncidentHistoryScreen(),
      hasThemeToggle: false,
    ),
    'Report tracking': (
      screen: ReportTrackingScreen(report: report),
      hasThemeToggle: false,
    ),
    'Notifications': (
      screen: const NotificationsScreen(),
      hasThemeToggle: false,
    ),
    'Citizen profile': (
      screen: const CitizenProfileScreen(),
      hasThemeToggle: false,
    ),
    'Search reports': (
      screen: const SearchReportsScreen(),
      hasThemeToggle: false,
    ),
    'Help': (screen: const HelpScreen(), hasThemeToggle: false),
    'Contact support': (
      screen: const ContactSupportScreen(),
      hasThemeToggle: false,
    ),
    'About': (screen: const AboutCivicPulseScreen(), hasThemeToggle: false),
    'Settings': (screen: const SettingsScreen(), hasThemeToggle: true),
    'Worker dashboard': (
      screen: const WorkerDashboardScreen(),
      hasThemeToggle: true,
    ),
    'Worker task details': (
      screen: WorkerTaskDetailsScreen(report: report),
      hasThemeToggle: true,
    ),
    'Worker update task': (
      screen: UpdateTaskStatusScreen(report: report),
      hasThemeToggle: true,
    ),
    'Worker completion': (
      screen: WorkEvidenceScreen(report: report),
      hasThemeToggle: true,
    ),
    'Worker profile': (
      screen: const WorkerProfileScreen(),
      hasThemeToggle: false,
    ),
    'Admin dashboard': (
      screen: const AdminDashboardScreen(),
      hasThemeToggle: true,
    ),
    'Admin incidents': (
      screen: const AllReportedIncidentsScreen(),
      hasThemeToggle: false,
    ),
    'Admin incident details': (
      screen: AdminIncidentDetailsScreen(report: report),
      hasThemeToggle: true,
    ),
    'Admin assign incident': (
      screen: AssignIncidentScreen(report: report),
      hasThemeToggle: true,
    ),
    'Admin duplicate review': (
      screen: const DuplicateReviewScreen(),
      hasThemeToggle: true,
    ),
    'Admin departments': (
      screen: const DepartmentManagementScreen(),
      hasThemeToggle: true,
    ),
    'Admin workers': (
      screen: const WorkerManagementScreen(),
      hasThemeToggle: false,
    ),
    'Admin progress': (
      screen: const WorkProgressScreen(),
      hasThemeToggle: true,
    ),
    'Admin analytics': (screen: const AnalyticsScreen(), hasThemeToggle: true),
    'Admin profile': (screen: const AdminProfileScreen(), hasThemeToggle: true),
  };

  for (final mode in <ThemeMode>[ThemeMode.light, ThemeMode.dark]) {
    for (final entry in screens.entries) {
      testWidgets('${entry.key} renders in ${mode.name} mode', (tester) async {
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
            home: entry.value.screen,
          ),
        );
        await pumpFrames(tester);

        // Both themes must render every screen without throwing (this also
        // exercises the AppPalette theme extension each screen reads).
        expect(
          tester.takeException(),
          isNull,
          reason: '${entry.key} should render without exceptions',
        );

        // Assert the screen's actual design in both directions, so a toggle
        // added to (or removed from) a screen is always caught.
        if (entry.value.hasThemeToggle) {
          expect(
            find.byType(ThemeToggleButton),
            findsOneWidget,
            reason:
                '${entry.key} should expose exactly one shared theme toggle',
          );
        } else {
          expect(
            find.byType(ThemeToggleButton),
            findsNothing,
            reason:
                '${entry.key} is designed without a theme toggle '
                '(its AppBar declares no actions)',
          );
        }

        if (entry.key == 'Report submitted') {
          // Flush the 15s submit timeout timer so no timer is pending.
          await tester.pump(const Duration(seconds: 16));
        }
      });
    }
  }
}
