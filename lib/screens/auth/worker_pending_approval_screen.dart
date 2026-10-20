import 'package:flutter/material.dart';
import '../../theme/app_theme.dart';
import '../../widgets/brand_mark.dart';
import 'login_screen.dart';

class WorkerPendingApprovalScreen extends StatelessWidget {
  final String name;
  final String department;

  const WorkerPendingApprovalScreen({
    super.key,
    required this.name,
    required this.department,
  });

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF7F9F9),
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
                  decoration: const BoxDecoration(
                    color: AppTheme.paleMint,
                    shape: BoxShape.circle,
                  ),
                  child: const Icon(Icons.hourglass_top_rounded, color: AppTheme.teal, size: 42),
                ),
                const SizedBox(height: 22),
                const Text(
                  'Worker Registration Submitted',
                  textAlign: TextAlign.center,
                  style: TextStyle(fontSize: 24, fontWeight: FontWeight.w800, color: AppTheme.teal),
                ),
                const SizedBox(height: 12),
                Text(
                  'Thanks, $name. Your selected department is $department.',
                  textAlign: TextAlign.center,
                  style: const TextStyle(color: AppTheme.ink, height: 1.5),
                ),
                const SizedBox(height: 8),
                const Text(
                  'Your worker account is awaiting admin approval. You will be able to access assigned tasks after approval is connected.',
                  textAlign: TextAlign.center,
                  style: TextStyle(color: AppTheme.muted, height: 1.5),
                ),
                const SizedBox(height: 28),
                SizedBox(
                  width: double.infinity,
                  child: ElevatedButton(
                    onPressed: () => Navigator.pushAndRemoveUntil(
                      context,
                      MaterialPageRoute(builder: (_) => const LoginScreen()),
                      (route) => false,
                    ),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppTheme.teal,
                      foregroundColor: Colors.white,
                      minimumSize: const Size.fromHeight(50),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                    ),
                    child: const Text('Back to Login', style: TextStyle(fontWeight: FontWeight.w700)),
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
