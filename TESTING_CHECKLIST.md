# CivicPulse — Authentication / Onboarding Testing Checklist

Status legend:
- **[CODE]** Verified through source inspection, static analysis, and unit/widget tests (`flutter test`).
- **[BUILD]** Verified to compile / produce a debug APK (`flutter build apk --debug`).
- **[FIREBASE]** Verified against a real Firebase project (Auth + Firestore). **NOT performed in this environment** (no device/emulator, no live project access).
- **[DEVICE]** Requires physical-device / emulator testing. **NOT performed.**

Verification performed here: `flutter pub get`, `flutter analyze` (0 errors; 35 pre-existing infos/warnings),
`flutter build apk --debug` (success), `flutter test` (105/105 passing), plus mocked-Firebase widget/unit tests.
**No live Firebase/device testing was performed.** Items marked FIREBASE/DEVICE must be checked manually.

| # | Scenario | Status | Notes |
|---|----------|--------|-------|
| 1 | Fresh installation | CODE / DEVICE | `hasCompletedOnboarding` defaults `false`; first launch shows onboarding. Verify clean install. |
| 2 | Splash screen | CODE / BUILD | Always first (`initialRoute:'/home'`); always-splash + route after 800 ms; `_hasNavigated`; safe fallback to Login. |
| 3 | Onboarding screen 1 | CODE | Existing `OnboardingOneScreen`, unchanged UI; Next → 2. |
| 4 | Onboarding screen 2 | CODE | Existing `OnboardingTwoScreen`, unchanged UI; Next → 3. |
| 5 | Onboarding screen 3 | CODE | Existing `OnboardingThreeScreen`, unchanged UI; marks completion. |
| 6 | Navigation to Login | CODE | Onboarding 3 → Login (`pushAndRemoveUntil`); persisted `civic_pulse_onboarding_completed`. |
| 7 | Citizen signup | CODE / FIREBASE | Validation; Firebase Auth; `users/{uid}`; verification; needs real Firebase to confirm end-to-end. |
| 8 | Authentication account creation | CODE / FIREBASE | `createUserWithEmailAndPassword`; error mapping; no duplicate submissions; safe retry. Needs live Firebase. |
| 9 | Firestore user document creation | CODE / FIREBASE | `createUserProfile` → `users/{uid}`, merge, serverTimestamp; failures surfaced. Needs live Firestore + rules. |
| 10 | Verification email delivery | FIREBASE | `sendEmailVerification()` called AFTER profile saved; delivery depends on Firebase Auth email config. Needs real inbox. |
| 11 | Email verification | FIREBASE / DEVICE | `reload()` + `emailVerified`; Firebase-hosted action page verifies server-side. Needs real link click. |
| 12 | Automatic navigation after verification | CODE / FIREBASE | app-resume + manual check + `navigateAfterAuth`; `_hasNavigated`; needs device resume test. |
| 13 | Citizen dashboard | CODE / BUILD | routed when role==Citizen + verified; UI unchanged. |
| 14 | Logout | CODE | `AuthService.logout()` → `signOut()` + `clearProfile()` + → Login; all 5 call sites. |
| 15 | Login with existing account | CODE / FIREBASE | `signInWithEmailAndPassword` + reload + Firestore + routing; error mapping. Needs live Firebase. |
| 16 | Application restart & session restoration | CODE / FIREBASE | Firebase persists session; `authService.init` restores; `navigateAfterAuth`. Needs device restart test. |
| 17 | Worker signup & pending approval | CODE / FIREBASE | role Worker; department; `status:'Pending'`; `workerApproved:false`; → `WorkerPendingApprovalScreen`. |
| 18 | Approved Worker dashboard | CODE / FIREBASE | `workerApproved==true` or `status:'approved'`; `canAccessWorkerScreens`. Approval set by admin. |
| 19 | Admin authorization & dashboard | CODE / FIREBASE | role Admin + `adminAuthorized` from Firestore; NOT self-grantable; `canAccessAdminScreens`. Needs console-provisioned admin. |
| 20 | Missing Firestore profile recovery | CODE / FIREBASE | no auto-create; retry once; → Login + message; never incorrect dashboard; no dashboard for missing role. |

## Extra checks
- Unverified user can never reach a dashboard (`navigateAfterAuth` hard gate; Splash/Verification routing).
- Unauthorized Admin falls back to least-privilege Citizen, never admin.
- Firestore write failures are NOT silently ignored (signup shows error + safe retry on same account).
- Firestore security rules proposed in `firestore.rules` (NOT deployed).
