/// Free push-notification configuration for CivicPulse.
///
/// FCM itself is free. The small sender that asks FCM to deliver a push
/// lives in `notifications-worker/` and is meant to run on Cloudflare's
/// free tier (no Firebase Blaze plan / Cloud Functions needed).
///
/// After deploying that worker, paste its URL below, for example:
/// `https://civic-pulse-notifications.<your-subdomain>.workers.dev`
///
/// While this is empty, push *sending* is disabled gracefully: the app
/// still receives/saves FCM tokens and in-app notifications keep working,
/// but no push is sent when the app is closed.
const String notificationWorkerUrl =
    'https://civic-pulse-notifications.siddique786.workers.dev';

/// Android notification channel used for every CivicPulse alert.
/// The Cloudflare worker sends the same channel id.
const String civicPulseNotificationChannelId = 'civic_pulse_alerts';
const String civicPulseNotificationChannelName = 'CivicPulse Alerts';
const String civicPulseNotificationChannelDescription =
    'Report updates, assignments and admin alerts';

/// True only when a deployed free worker URL has been configured.
bool get isPushSendingEnabled => notificationWorkerUrl.trim().isNotEmpty;

/// Endpoint the app calls after a successful action. The worker derives
/// recipients server-side; the app never sends recipient tokens.
Uri? get notificationWorkerNotifyUri {
  final base = notificationWorkerUrl.trim();
  if (base.isEmpty) return null;
  return Uri.parse(base.endsWith('/') ? '${base}notify' : '$base/notify');
}
