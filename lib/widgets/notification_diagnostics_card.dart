import 'package:flutter/material.dart';

import '../services/push_notification_service.dart';
import '../theme/app_palette.dart';

/// Admin "Notifications" diagnostics card (Settings + Admin Profile).
///
/// Makes the closed-app push chain visible instead of silent:
/// permission state, whether this device's token is actually saved on
/// the Admin profile document (and when), the stored role /
/// adminAuthorized values the worker's recipient query depends on, and
/// a self-only "Test notification" button whose result shows the
/// worker's recipients / sent / failed counts plus how many authorized
/// admins (with tokens) a new-report push would resolve to.
///
/// The test is push only — it does not create an in-app notification.
class NotificationDiagnosticsCard extends StatefulWidget {
  const NotificationDiagnosticsCard({
    super.key,
    this.diagnosticsLoader,
    this.testSender,
  });

  /// Injectable for widget tests; defaults to the real push service.
  final Future<PushDiagnostics> Function()? diagnosticsLoader;
  final Future<PushTestResult> Function()? testSender;

  @override
  State<NotificationDiagnosticsCard> createState() =>
      _NotificationDiagnosticsCardState();
}

class _NotificationDiagnosticsCardState
    extends State<NotificationDiagnosticsCard> {
  PushDiagnostics? _diagnostics;
  PushTestResult? _testResult;
  bool _loading = true;
  bool _testing = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final diagnostics =
          await (widget.diagnosticsLoader ??
              PushNotificationService.instance.getDiagnostics)();
      if (!mounted) return;
      setState(() {
        _diagnostics = diagnostics;
        _loading = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() => _loading = false);
    }
  }

  Future<void> _runTest() async {
    if (_testing) return;
    setState(() {
      _testing = true;
      _testResult = null;
    });
    try {
      final result =
          await (widget.testSender ??
              PushNotificationService.instance.sendTestNotification)();
      if (!mounted) return;
      setState(() {
        _testResult = result;
        _testing = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _testing = false;
        _testResult = const PushTestResult(
          ok: false,
          message: 'Test could not run. Check internet and try again.',
        );
      });
    }
    // Token state may have been repaired by the test; refresh lines.
    await _load();
  }

  String _formatDate(DateTime value) {
    String two(int n) => n.toString().padLeft(2, '0');
    return '${value.year}-${two(value.month)}-${two(value.day)} '
        '${two(value.hour)}:${two(value.minute)}';
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.palette;
    final diagnostics = _diagnostics;
    final test = _testResult;

    Widget statusLine(String label, String value, {bool? good}) {
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 3),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(
              good == null
                  ? Icons.info_outline
                  : good
                  ? Icons.check_circle_outline
                  : Icons.error_outline,
              size: 18,
              color: good == null
                  ? colors.textSecondary
                  : good
                  ? colors.success
                  : colors.error,
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                '$label: $value',
                style: TextStyle(color: colors.textPrimary, fontSize: 13.5),
              ),
            ),
          ],
        ),
      );
    }

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(Icons.notifications_outlined, color: colors.primary),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    'Notifications',
                    style: Theme.of(context).textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.w800,
                      color: colors.textPrimary,
                    ),
                  ),
                ),
                IconButton(
                  tooltip: 'Refresh status',
                  icon: const Icon(Icons.refresh, size: 20),
                  onPressed: _loading ? null : _load,
                ),
              ],
            ),
            const SizedBox(height: 6),
            if (_loading)
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 8),
                child: Row(
                  children: [
                    SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    ),
                    SizedBox(width: 10),
                    Expanded(child: Text('Checking notification status...')),
                  ],
                ),
              )
            else if (diagnostics == null)
              statusLine('Status', 'Could not check. Tap refresh.', good: false)
            else ...[
              statusLine(
                'Permission',
                diagnostics.permissionAllowed ? 'Allowed' : 'Not allowed',
                good: diagnostics.permissionAllowed,
              ),
              statusLine(
                'Token registered on this account',
                diagnostics.tokenRegistered ? 'Yes' : 'No',
                good: diagnostics.tokenRegistered,
              ),
              statusLine(
                'Token last updated',
                diagnostics.tokenUpdatedAt == null
                    ? 'Never'
                    : _formatDate(diagnostics.tokenUpdatedAt!),
                good: diagnostics.tokenUpdatedAt == null ? false : null,
              ),
              if (diagnostics.storedRole != null)
                statusLine(
                  'Stored role / admin authorized',
                  '${diagnostics.storedRole} / '
                      '${diagnostics.adminAuthorized == true ? 'Yes' : 'No'}',
                  good:
                      diagnostics.storedRole == 'Admin' &&
                      diagnostics.adminAuthorized == true,
                ),
              if (diagnostics.detail != null)
                statusLine('Note', diagnostics.detail!, good: false),
            ],
            const SizedBox(height: 12),
            SizedBox(
              width: double.infinity,
              height: 50,
              child: FilledButton.icon(
                onPressed: _testing ? null : _runTest,
                icon: _testing
                    ? const SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Icon(Icons.send_outlined),
                label: Text(_testing ? 'Sending test...' : 'Test notification'),
              ),
            ),
            if (test != null) ...[
              const SizedBox(height: 12),
              Text(
                test.message,
                style: TextStyle(
                  color: test.ok ? colors.success : colors.error,
                  fontWeight: FontWeight.w700,
                  fontSize: 13.5,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                'Server result — recipients: ${test.recipients}, '
                'sent: ${test.sent}, failed: ${test.failed}'
                '${test.noToken > 0 ? ', no token: ${test.noToken}' : ''}'
                '${test.stage != null ? ' [${test.stage}]' : ''}${test.reason != null ? ' (${test.reason})' : ''}',
                style: TextStyle(color: colors.textSecondary, fontSize: 13),
              ),
              if (test.adminRecipients != null)
                Text(
                  'New-report push would go to '
                  '${test.adminRecipients} admin(s), '
                  '${test.adminsWithToken ?? 0} with a saved token.',
                  style: TextStyle(color: colors.textSecondary, fontSize: 13),
                ),
            ],
          ],
        ),
      ),
    );
  }
}
