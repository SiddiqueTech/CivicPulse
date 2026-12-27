<div align="center">

<img src="assets/Logo.jpeg" alt="Civic Pulse logo" width="140" />

# Civic Pulse

**Report civic issues. Track progress. Build a better community.**

![Flutter](https://img.shields.io/badge/Flutter-Android-02569B?logo=flutter&logoColor=white)
![Dart](https://img.shields.io/badge/Dart-Language-0175C2?logo=dart&logoColor=white)
![Firebase](https://img.shields.io/badge/Firebase-Auth%20%2B%20Firestore-FFCA28?logo=firebase&logoColor=black)
![Cloudflare](https://img.shields.io/badge/Cloudflare-Workers-F38020?logo=cloudflare&logoColor=white)
![Tests](https://img.shields.io/badge/Tests-216%20passing-brightgreen)

</div>

Civic Pulse is a mobile app for reporting and solving city problems. Citizens report issues like water supply, electricity, gas, sanitation, road damage and street lights with a photo and location. An admin verifies each report and assigns a worker, the worker updates progress and submits the completed work, and the citizen tracks everything live until the issue is resolved.

A smart detection system also watches for many reports coming from the same area in a short time and alerts the admin about a possible **Critical Zone**, so serious problems get attention early.

## How it works

```text
Citizen reports an issue
        |
Admin verifies the report
        |
Admin assigns a worker
        |
Worker accepts and starts the work
        |
Worker submits completed work
        |
Admin verifies and marks it Resolved
```

Report statuses: `Reported -> Verified -> Assigned -> Accepted -> In Progress -> Submitted for Verification -> Resolved`

If a report is not valid, the admin can reject it with a reason. If a worker cannot take a task, the report goes back to the admin for reassignment.

## Features

### Citizen

- Sign up with email, Google or Facebook
- Report an issue in 9 categories: Water Supply, Electricity, Gas, Sanitation, Road Maintenance, Street Lights, Drainage, Public Property and Other
- Add a photo from the camera or gallery
- Pick the location on a map or use GPS
- Track report status live, view incident history and city overview
- Get notifications on every status change
- Add and change a profile photo

### Admin

- Dashboard with live counts (In Progress is counted only after the worker presses Start)
- Verify reports and assign workers in one flow, with an "Assign Later" option
- Search and filter all incidents by status, category, priority and department
- Approve or reject new worker registrations
- Manage departments — add, rename and delete with safety checks
- Statistics screen with status, category and department breakdowns
- Critical Zone alerts with map, risk score and a suggested worker
- Duplicate report review

### Worker

- Registration stays in "Approval Pending" until the admin approves it
- Rejected workers can apply again from the same account
- See assigned tasks, accept or decline, start work and update progress
- Submit completed work for admin verification
- Get notified about new assignments and approvals

## Smart Critical Detection

When several reports come from the same area, the system checks them automatically:

- Reports within a **500 metre** radius and a **2 hour** window are grouped together
- A **risk score from 0 to 100** is calculated from the number of reports, category severity, number of different citizens, recent growth and same-category concentration
- If the score crosses the threshold, the admin gets a Critical Zone alert with the cluster on a map and a suggested worker from the matching department
- The admin always makes the final decision — the system only suggests, it never assigns work by itself

This is an explainable rule-based detection system, not a trained machine learning model. It can be upgraded to a real ML model later when enough report data is available.

## Notifications

Every important step sends a notification — new report, verification, assignment, work started, work submitted, resolution, worker approval and Critical Zone alerts.

Push delivery uses **Firebase Cloud Messaging (FCM)**, which is free. Sending notifications needs a trusted server, and Firebase Cloud Functions require a paid plan, so this project uses a small free **Cloudflare Worker** as its notification server. The app informs the Worker about an event, the Worker checks who should be notified, and FCM delivers the push — even when the app is closed. The whole setup runs on free tiers.

## Tech stack

| Area | Technology |
| --- | --- |
| App | Flutter + Dart, Material 3 |
| Authentication | Firebase Authentication (Email, Google, Facebook) |
| Database | Cloud Firestore with real-time streams |
| Push notifications | Firebase Cloud Messaging + Cloudflare Worker |
| Maps | flutter_map with OpenStreetMap tiles (free, no API key) |
| Location | geolocator (GPS + permissions) |
| Photos | image_picker (camera and gallery) |
| Local settings | shared_preferences (theme, onboarding) |
| State management | setState + Firestore streams |

Main packages: `firebase_core`, `firebase_auth`, `cloud_firestore`, `firebase_messaging`, `google_sign_in`, `flutter_facebook_auth`, `flutter_map`, `latlong2`, `geolocator`, `image_picker`, `flutter_local_notifications`, `http`, `shared_preferences`.

## Architecture

```text
Flutter app (Citizen / Admin / Worker)
        |
        |-- Firebase Authentication  -> login and signup
        |-- Cloud Firestore          -> reports, users, departments, notifications
        |
        |-- Cloudflare Worker        -> notification decisions + critical detection
                    |
                    |-- Firebase Cloud Messaging -> push to phones
```

Data access is protected by Firestore security rules: a citizen can only see their own reports, a worker only sees assigned tasks, and the admin sees everything. These checks run on the server, not just in the app.

## Project structure

```text
lib/
  screens/     auth, citizen, admin, worker and shared screens
  services/    Firebase, notifications, critical detection
  models/      data models
  widgets/     reusable UI components
  theme/       app colors and light/dark theme
notifications-worker/   Cloudflare Worker (notification server)
firestore.rules         database security rules
test/                   automated tests
```

## Screenshots

Screenshots will be added here soon.

## Getting started

You need Flutter installed and your own Firebase project.

1. Clone the repository and install packages:

   ```bash
   flutter pub get
   ```

2. Create a Firebase project, enable **Authentication** (Email/Password, Google, Facebook) and **Cloud Firestore**, and add your own Firebase configuration files to the app.
3. Publish the security rules from `firestore.rules` in the Firebase Console.
4. Deploy the notification server from the `notifications-worker/` folder using Wrangler, and set its secrets in Cloudflare (never commit secrets to the repository).
5. Run the app:

   ```bash
   flutter run
   ```

6. Build a release APK:

   ```bash
   flutter build apk --release
   ```

## Testing

The project has **216 automated Flutter tests** covering screens, report flows, filters, critical detection scoring and notification logic, plus tests for the Cloudflare Worker.

```bash
flutter test
flutter analyze
```

## Future work

- Save report photos to cloud storage
- Train a real ML model for critical detection when enough data is available
- iOS version
- One account with both Citizen and Worker roles, with a block on assigning your own report to yourself

## Developer

**Muhammad Siddique**
BS Software Engineering, COMSATS University Islamabad, Sahiwal Campus

Contact: siddique.se.dev@gmail.com
