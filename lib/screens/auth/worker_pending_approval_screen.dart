import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';

import '../../services/auth_service.dart';
import '../../services/user_profile_store.dart';
import '../../services/worker_approval.dart';
import '../../theme/app_palette.dart';
import '../../widgets/brand_mark.dart';
import '../../widgets/primary_button.dart';
import '../../widgets/theme_toggle_button.dart';
import 'login_screen.dart';

/// Holding screen for a Worker whose account has not been approved yet.
///
/// The worker stays here until an Admin approves the account in Worker
/// Management (`workerApproved: true, status: 'Active'`). This screen
/// listens live to the worker's own `users/{uid}` document, so approval
/// takes the worker straight to the dashboard without re-login; an Admin
/// rejection (`status: 'Rejected'`) switches it to a rejected message.
class WorkerPendingApprovalScreen extends StatefulWidget {
  final String name;
  final String department;

  /// Test seam: stream of the worker's profile document. Production code
  /// leaves this null and the screen subscribes to Firestore itself.
  final Stream<Map<String, dynamic>?>? profileStream;

  const WorkerPendingApprovalScreen({
    super.key,
    required this.name,
    required this.department,
    this.profileStream,
  });

  @override
  State<WorkerPendingApprovalScreen> createState() =>
      _WorkerPendingApprovalScreenState();
}

class _WorkerPendingApprovalScreenState
    extends State<WorkerPendingApprovalScreen> {
  StreamSubscription<Map<String, dynamic>?>? _subscription;
  WorkerApprovalState _state = WorkerApprovalState.pending;
  bool _checking = false;
  bool _leaving = false;
  String? _error;

  String? get _uid =>
      FirebaseAuth.instance.currentUser?.uid ??
      UserProfileStore.instance.profile.uid;

  @override
  void initState() {
    super.initState();
    _subscribe();
  }

  @override
  void dispose() {
    _subscription?.cancel();
    super.dispose();
  }

  void _subscribe() {
    final injected = widget.profileStream;
    if (injected != null) {
      _subscription = injected.listen(
        _onProfile,
        onError: (Object e) => _onError(),
      );
      return;
    }
    final uid = _uid;
    if (uid == null) {
      _error = 'Your session could not be found. Please log in again.';
      return;
    }
    _subscription = FirebaseFirestore.instance
        .collection('users')
        .doc(uid)
        .snapshots()
        .map((doc) => doc.data())
        .listen(_onProfile, onError: (Object e) => _onError());
  }

  void _onError() {
    if (!mounted || _leaving) return;
    setState(() {
      _error =
          'Could not check your approval status. '
          'Check your connection and tap Check Again.';
    });
  }

  void _onProfile(Map<String, dynamic>? profile) {
    if (!mounted || _leaving || profile == null) return;
    final state = workerApprovalFromProfile(profile);
    if (state == WorkerApprovalState.approved ||
        state == WorkerApprovalState.notWorker) {
      // Approved (or role changed by Admin): enter through the shared
      // router so the correct dashboard opens.
      _leaving = true;
      unawaited(AuthService.instance.navigateAfterAuth(context));
      return;
    }
    setState(() {
      _state = state;
      _error = null;
    });
  }

  /// Manual re-check for slow connections / when the live stream stalls.
  Future<void> _checkAgain() async {
    if (_checking || _leaving) return;
    setState(() {
      _checking = true;
      _error = null;
    });
    try {
      final uid = _uid;
      if (uid == null) {
        setState(() {
          _error = 'Your session could not be found. Please log in again.';
        });
        return;
      }
      final doc = await FirebaseFirestore.instance
          .collection('users')
          .doc(uid)
          .get()
          .timeout(const Duration(seconds: 15));
      _onProfile(doc.data());
      if (mounted && !_leaving && _state == WorkerApprovalState.pending) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Still awaiting admin approval. Please wait.'),
          ),
        );
      }
    } catch (_) {
      _onError();
    } finally {
      if (mounted) setState(() => _checking = false);
    }
  }

  Future<void> _logout() async {
    if (_leaving) return;
    _leaving = true;
    await AuthService.instance.logout();
    if (!mounted) return;
    Navigator.pushAndRemoveUntil(
      context,
      MaterialPageRoute(builder: (_) => const LoginScreen()),
      (route) => false,
    );
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.palette;
    final textTheme = Theme.of(context).textTheme;
    final rejected = _state == WorkerApprovalState.rejected;
    final name = widget.name;
    final department = widget.department;

    return Scaffold(
      appBar: AppBar(actions: const [ThemeToggleButton()]),
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const BrandMark(size: 72),
                const SizedBox(height: 24),
                Container(
                  width: 86,
                  height: 86,
                  decoration: BoxDecoration(
                    color: rejected
                        ? colors.errorContainer
                        : colors.primaryContainer,
                    shape: BoxShape.circle,
                    border: Border.all(color: colors.border),
                  ),
                  child: Icon(
                    rejected
                        ? Icons.cancel_outlined
                        : Icons.hourglass_top_rounded,
                    color: rejected ? colors.error : colors.primary,
                    size: 42,
                  ),
                ),
                const SizedBox(height: 22),
                Text(
                  rejected ? 'Registration Not Approved' : 'Approval Pending',
                  textAlign: TextAlign.center,
                  style: textTheme.headlineSmall?.copyWith(
                    fontSize: 24,
                    fontWeight: FontWeight.w800,
                    color: rejected ? colors.error : colors.primary,
                  ),
                ),
                const SizedBox(height: 12),
                Text(
                  rejected
                      ? 'Sorry, $name. Your worker registration for '
                            '$department was not approved by the admin.'
                      : 'Thanks, $name. Your selected department is '
                            '$department.',
                  textAlign: TextAlign.center,
                  style: textTheme.bodyMedium?.copyWith(
                    color: colors.textPrimary,
                    height: 1.5,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  rejected
                      ? 'You cannot access worker tasks with this account. '
                            'Please contact the admin office if you believe '
                            'this is a mistake.'
                      : 'Your worker account is awaiting admin approval. '
                            'You will enter the worker dashboard automatically '
                            'as soon as the admin approves you - keep this '
                            'screen open or log in again later.',
                  textAlign: TextAlign.center,
                  style: textTheme.bodyMedium?.copyWith(
                    color: colors.textSecondary,
                    height: 1.5,
                  ),
                ),
                if (_error != null) ...[
                  const SizedBox(height: 14),
                  Text(
                    _error!,
                    textAlign: TextAlign.center,
                    style: textTheme.bodySmall?.copyWith(color: colors.error),
                  ),
                ],
                const SizedBox(height: 28),
                PrimaryButton(
                  label: _checking ? 'Checking...' : 'Check Again',
                  icon: Icons.refresh_rounded,
                  onPressed: _checking ? null : _checkAgain,
                ),
                const SizedBox(height: 12),
                SizedBox(
                  width: double.infinity,
                  child: OutlinedButton(
                    onPressed: _logout,
                    style: OutlinedButton.styleFrom(
                      minimumSize: const Size.fromHeight(50),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(16),
                      ),
                    ),
                    child: const Text(
                      'Logout',
                      style: TextStyle(fontWeight: FontWeight.w700),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
