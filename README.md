# CivicPulse

CivicPulse is a Flutter community issue reporting semester project. The checked-in app currently provides a demo onboarding/authentication flow and a citizen report submission flow. It does not have a connected backend or persistent report store.

## Run

From this directory, run `flutter pub get`, then `flutter run`. The project uses the Flutter SDK constraint declared in `pubspec.yaml` (`^3.12.2`).

## Current project structure

```text
lib/
  app.dart
  main.dart
  models/issue_report_draft.dart, local_issue_report.dart
  services/demo_civic_store.dart
  screens/
    auth/       splash, onboarding, login, signup, OTP, password reset, worker approval
    citizen/    dashboard, categories, report flow
    worker/     task list, task details, status, completion, profile
    admin/      reports, verification, assignment, duplicate review, analytics
    shared/     reports, tracking, search, notifications, profile, help, support, about
    settings/   theme settings
  theme/        app_theme.dart, theme_controller.dart
  widgets/      brand mark/logo, primary button
test/widget_test.dart
```

## Confirmed screen inventory

Status: **Implemented (local demo)** means the screen/action is in the app and uses temporary in-memory state where applicable. **Existing; needs service** means the original UI/flow remains but its real integration is not configured. **Not implemented** means no corresponding screen exists.

### Authentication and onboarding

| # | Screen | Status |
|---|---|---|
| 1 | Splash | Implemented (local demo) |
| 2 | Onboarding / Welcome | Implemented (three onboarding pages) |
| 3 | Login | Existing; needs authentication service |
| 4 | Signup / Registration | Existing; Citizen and Worker only, Worker requires approval |
| 5 | OTP Verification | Existing; needs OTP service |
| 6 | Forgot Password | Implemented (form; no email delivery) |
| 7 | Reset Password | Implemented (form; no account change without identity service) |

### Citizen module

| # | Screen | Status |
|---|---|---|
| 8 | Citizen Dashboard | Implemented (live local session counts and reports) |
| 9 | Issue Categories | Implemented (compact three-column grid) |
| 10 | Report Issue Details | Existing; validated demo form |
| 11 | Add Photo / Evidence | Existing; camera/gallery service needed |
| 12 | Select / Confirm Location | Existing; GPS/map service needed |
| 13 | Review and Submit Report | Implemented (local demo submission) |
| 14 | Report Submission Success | Implemented (session-local report ID) |
| 15 | My Reports | Implemented (reports submitted in current app session) |
| 16 | Report Details / Status Tracking | Implemented (local status timeline) |
| 17 | Notifications | Implemented (local report status summaries) |
| 18 | Incident History | Implemented (resolved reports filter) |
| 19 | Citizen Profile / Settings Entry | Implemented (demo profile and settings/help links) |

### Worker module

| # | Screen | Status |
|---|---|---|
| 20 | Worker Dashboard | Implemented (local demo; authorized account service needed) |
| 21 | Assigned Tasks | Implemented (local assigned-report list) |
| 22 | Task Details | Implemented |
| 23 | Accept or Reject Task | Implemented (local workflow) |
| 24 | Update Task Status | Implemented (local workflow) |
| 25 | Before/After Photos and Completion Details | Completion note implemented; photo service needed |
| 26 | Submit Completion for Admin Verification | Implemented (local status transition) |
| 27 | Worker Profile / Task History | Profile screen implemented; account history service needed |

### Admin module

| # | Screen | Status |
|---|---|---|
| 28 | Admin Dashboard | Implemented (local demo screens; admin authorization service needed) |
| 29 | All Reported Incidents | Implemented (local reports) |
| 30 | Incident Details | Implemented |
| 31 | Verify or Reject Report | Implemented (local workflow) |
| 32 | Duplicate Incident Review / Aggregation | Candidate review implemented; exact category/address only, no merge |
| 33 | Department and Category Management | Department list implemented; persistent editing service needed |
| 34 | Worker Management | Information screen; approval/account management service needed |
| 35 | Assign Incident to Worker | Implemented (local assignment) |
| 36 | Monitor Work Progress | Implemented (local statuses) |
| 37 | Verify Completed Work | Implemented (local resolution transition) |
| 38 | Analytics and Reports | Implemented (session-local counts) |
| 39 | Admin Profile / Settings | Profile information screen; authorized profile service needed |

### Shared screens

| # | Screen | Status |
|---|---|---|
| 40 | Global Search and Filters | Implemented (local report search/status filters) |
| 41 | Help / Frequently Asked Questions | Implemented |
| 42 | Contact / Support | Implemented (validated local form; no delivery service) |
| 43 | Application Settings / Theme | Implemented (one-click Light/Dark toggle) |
| 44 | About CivicPulse | Implemented |

## Integration limits

- Login and OTP are local demo navigation. No identity provider, OTP delivery, or authenticated role authorization is configured.
- Worker signup asks for a department and ends at a pending-approval screen. Demo worker/admin pages are included in source, but access must be connected to trusted authorization before release.
- No admin account can be authorized by this app. Admin and worker operation screens are local demo previews and are not securely routed from login.
- Reports are held in memory only for the current app process; they are not persisted after app restart or sent to a city service.
- Photo selection and GPS/maps are not configured. The current photo and location screens explicitly present demo behavior.
- The theme switches immediately using the single toggle in each screen's app bar (moon in Light Mode, sun in Dark Mode) and is restored after app restart through `shared_preferences`.
