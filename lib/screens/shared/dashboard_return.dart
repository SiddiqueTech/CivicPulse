import 'package:flutter/material.dart';

/// Incremented every time a completed action returns the user to their
/// role dashboard. Each dashboard listens and resets its bottom-nav /
/// drawer tab to Home (index 0), so the user always lands on the
/// dashboard home tab no matter which tab the action started from.
final ValueNotifier<int> dashboardHomeSignal = ValueNotifier<int>(0);

/// Pops every intermediate route (forms, details, lists) back to the
/// dashboard shell root and shows [message] as a snackbar on the
/// dashboard. The [ScaffoldMessengerState] is captured before popping:
/// it lives above the [Navigator] in [MaterialApp], so the snackbar
/// still displays after the current screen is removed. The back button
/// afterwards cannot return to the completed form because those routes
/// are gone from the stack.
void returnToDashboard(BuildContext context, {String? message}) {
  final messenger = ScaffoldMessenger.of(context);
  final navigator = Navigator.of(context);
  dashboardHomeSignal.value++;
  navigator.popUntil((route) => route.isFirst);
  if (message != null && message.isNotEmpty) {
    messenger
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }
}
