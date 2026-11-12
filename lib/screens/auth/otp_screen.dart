import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../services/user_profile_store.dart';
import '../../theme/app_palette.dart';
import '../../widgets/brand_mark.dart';
import '../../widgets/primary_button.dart';
import '../../widgets/theme_toggle_button.dart';
import '../citizen/citizen_dashboard_screen.dart';
import '../worker/worker_screens.dart';
import '../admin/admin_screens.dart';

class OtpScreen extends StatefulWidget {
  final String email;
  final String name;
  final String role;
  final String? department;

  const OtpScreen({
    super.key,
    required this.email,
    required this.name,
    this.role = 'Citizen',
    this.department,
  });

  @override
  State<OtpScreen> createState() => _OtpScreenState();
}

class _OtpScreenState extends State<OtpScreen> {
  final otpController = TextEditingController();

  @override
  void dispose() {
    otpController.dispose();
    super.dispose();
  }

  void _message(String message) {
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(SnackBar(content: Text(message)));
  }

  void _navigateAfterVerification() {
    final store = UserProfileStore.instance;

    if (widget.role == 'Admin' || UserProfileStore.adminEmails.contains(widget.email)) {
      store.updateProfile(
        name: widget.name.isNotEmpty ? widget.name : 'CivicPulse Admin',
        email: widget.email,
        role: 'Admin',
        adminAuthorized: true,
      );
      Navigator.pushAndRemoveUntil(
        context,
        MaterialPageRoute(builder: (_) => const AdminDashboardScreen()),
        (route) => false,
      );
      return;
    }

    if (widget.role == 'Worker') {
      store.updateProfile(
        name: widget.name.isNotEmpty ? widget.name : 'CivicPulse Worker',
        email: widget.email,
        role: 'Worker',
        workerApproved: true,
        department: widget.department ?? 'Public Works',
      );
      Navigator.pushAndRemoveUntil(
        context,
        MaterialPageRoute(builder: (_) => const WorkerDashboardScreen()),
        (route) => false,
      );
      return;
    }

    // Citizen (default)
    store.updateProfile(
      name: widget.name.isNotEmpty ? widget.name : 'CivicPulse Citizen',
      email: widget.email,
      role: 'Citizen',
    );
    Navigator.pushAndRemoveUntil(
      context,
      MaterialPageRoute(builder: (_) => const CitizenDashboardScreen()),
      (route) => false,
    );
  }

  void _verifyOtp() {
    if (otpController.text.trim().length != 6) {
      _message('Please enter the 6-digit code.');
      return;
    }
    // Demo flow only: real email OTP verification will be connected to the backend later.
    _navigateAfterVerification();
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.palette;
    final textTheme = Theme.of(context).textTheme;

    return Scaffold(
      appBar: AppBar(actions: const [ThemeToggleButton()]),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(24, 12, 24, 28),
          children: [
            const Center(child: BrandMark(size: 66)),
            const SizedBox(height: 24),
            Center(
              child: Container(
                width: 76,
                height: 76,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: colors.primaryContainer,
                  shape: BoxShape.circle,
                  border: Border.all(color: colors.border),
                ),
                child: Icon(
                  Icons.mark_email_read_outlined,
                  size: 38,
                  color: colors.primary,
                ),
              ),
            ),
            const SizedBox(height: 22),
            Text(
              'Verify Your Email',
              textAlign: TextAlign.center,
              style: textTheme.headlineMedium?.copyWith(
                fontSize: 26,
                fontWeight: FontWeight.w800,
                color: colors.primary,
              ),
            ),
            const SizedBox(height: 10),
            Text(
              'Enter the 6-digit code to verify your account.',
              textAlign: TextAlign.center,
              style: textTheme.bodyMedium?.copyWith(
                color: colors.textSecondary,
                height: 1.5,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              widget.email,
              textAlign: TextAlign.center,
              style: textTheme.bodyMedium?.copyWith(
                color: colors.textPrimary,
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 28),
            TextField(
              controller: otpController,
              keyboardType: TextInputType.number,
              textAlign: TextAlign.center,
              maxLength: 6,
              inputFormatters: [FilteringTextInputFormatter.digitsOnly],
              style: TextStyle(
                fontSize: 24,
                letterSpacing: 12,
                fontWeight: FontWeight.w700,
                color: colors.textPrimary,
              ),
              decoration: const InputDecoration(
                hintText: '------',
                counterText: '',
              ),
            ),
            const SizedBox(height: 22),
            PrimaryButton(label: 'Verify Code', onPressed: _verifyOtp),
            const SizedBox(height: 12),
            TextButton(
              onPressed: () => _message(
                'A new code can be sent after email service is connected.',
              ),
              child: const Text('Didn’t receive the code? Resend OTP'),
            ),
            const SizedBox(height: 6),
            OutlinedButton(
              onPressed: _verifyOtp,
              style: OutlinedButton.styleFrom(
                minimumSize: const Size.fromHeight(48),
              ),
              child: const Text(
                'Verify and Continue',
                style: TextStyle(fontWeight: FontWeight.w700),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
