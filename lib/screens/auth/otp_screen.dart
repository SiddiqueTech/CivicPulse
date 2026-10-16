import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../../theme/app_theme.dart';
import '../../widgets/brand_mark.dart';
import '../../widgets/primary_button.dart';
import '../citizen/citizen_dashboard_screen.dart';

class OtpScreen extends StatefulWidget {
  final String email;
  final String name;

  const OtpScreen({
    super.key,
    required this.email,
    required this.name,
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
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(message)));
  }

  void _navigateToDashboard() {
    Navigator.pushAndRemoveUntil(
      context,
      MaterialPageRoute(builder: (_) => const CitizenDashboardScreen()),
      (route) => false,
    );
  }

  void _verifyOtp() {
    _navigateToDashboard();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.white,
      appBar: AppBar(
        backgroundColor: Colors.white,
        foregroundColor: AppTheme.teal,
        elevation: 0,
      ),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(24, 12, 24, 28),
          children: [
            const Center(child: BrandMark(size: 66)),
            const SizedBox(height: 24),
            Container(
              width: 76,
              height: 76,
              alignment: Alignment.center,
              decoration: const BoxDecoration(
                color: AppTheme.paleMint,
                shape: BoxShape.circle,
              ),
              child: const Icon(Icons.mark_email_read_outlined, size: 38, color: AppTheme.teal),
            ),
            const SizedBox(height: 22),
            const Text(
              'Verify Your Email',
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 26, fontWeight: FontWeight.w800, color: AppTheme.teal),
            ),
            const SizedBox(height: 10),
            const Text(
              'Enter the 6-digit code to verify your account.',
              textAlign: TextAlign.center,
              style: TextStyle(color: AppTheme.muted, height: 1.5),
            ),
            const SizedBox(height: 8),
            Text(
              widget.email,
              textAlign: TextAlign.center,
              style: const TextStyle(color: AppTheme.ink, fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 28),
            TextField(
              controller: otpController,
              keyboardType: TextInputType.number,
              textAlign: TextAlign.center,
              maxLength: 6,
              inputFormatters: [FilteringTextInputFormatter.digitsOnly],
              style: const TextStyle(fontSize: 24, letterSpacing: 12, fontWeight: FontWeight.w700),
              decoration: const InputDecoration(
                hintText: '------',
                counterText: '',
                border: OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 22),
            PrimaryButton(label: 'Verify Code', onPressed: _verifyOtp),
            const SizedBox(height: 14),
            TextButton(
              onPressed: () => _message('A new code can be sent after email service is connected.'),
              child: const Text('Didn’t receive the code? Resend OTP'),
            ),
            const SizedBox(height: 10),
            OutlinedButton(
              onPressed: _navigateToDashboard,
              style: OutlinedButton.styleFrom(
                foregroundColor: AppTheme.teal,
                side: const BorderSide(color: AppTheme.teal),
                minimumSize: const Size.fromHeight(48),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(11)),
              ),
              child: const Text('Go to Citizen Dashboard', style: TextStyle(fontWeight: FontWeight.w700)),
            ),
          ],
        ),
      ),
    );
  }
}
