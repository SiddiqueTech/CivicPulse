import 'package:flutter/material.dart';
import '../../theme/app_theme.dart';
import '../../widgets/brand_mark.dart';
import '../../widgets/primary_button.dart';
import 'otp_screen.dart';

class SignupScreen extends StatefulWidget {
  const SignupScreen({super.key});

  @override
  State<SignupScreen> createState() => _SignupScreenState();
}

class _SignupScreenState extends State<SignupScreen> {
  final nameController = TextEditingController();
  final emailController = TextEditingController();
  final passwordController = TextEditingController();
  final confirmPasswordController = TextEditingController();
  bool hidePassword = true;
  bool hideConfirmPassword = true;
  String selectedRole = 'Citizen';
  String? selectedDepartment;

  static const departments = <String>[
    'Water',
    'Electricity',
    'Sanitation',
    'Roads & Infrastructure',
    'Gas',
    'Public Safety',
  ];

  @override
  void dispose() {
    nameController.dispose();
    emailController.dispose();
    passwordController.dispose();
    confirmPasswordController.dispose();
    super.dispose();
  }

  void _message(String message) {
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(message)));
  }

  void _continueToOtp() {
    final name = nameController.text.trim();
    final email = emailController.text.trim();
    final password = passwordController.text;
    final confirmPassword = confirmPasswordController.text;

    if (selectedRole == 'Worker' && selectedDepartment == null) {
      _message('Please select your department.');
      return;
    }

    if (name.isEmpty || email.isEmpty || password.isEmpty || confirmPassword.isEmpty) {
      _message('Please fill in all fields.');
      return;
    }
    if (!email.contains('@') || !email.contains('.')) {
      _message('Please enter a valid email address.');
      return;
    }
    if (password.length < 6) {
      _message('Password must be at least 6 characters.');
      return;
    }
    if (password != confirmPassword) {
      _message('Passwords do not match.');
      return;
    }

    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => OtpScreen(
          email: email,
          name: name,
          role: selectedRole,
          department: selectedDepartment,
        ),
      ),
    );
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
          padding: const EdgeInsets.fromLTRB(24, 8, 24, 28),
          children: [
            const Center(child: BrandMark(size: 62)),
            const SizedBox(height: 12),
            const Text(
              'Create Account',
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 27, fontWeight: FontWeight.w800, color: AppTheme.teal),
            ),
            const SizedBox(height: 6),
            const Text(
              'Join your community with CivicPulse',
              textAlign: TextAlign.center,
              style: TextStyle(color: AppTheme.muted),
            ),
            const SizedBox(height: 26),
            const Text('I am signing up as', style: TextStyle(fontWeight: FontWeight.w700)),
            const SizedBox(height: 10),
            Row(
              children: [
                Expanded(
                  child: _RoleOption(
                    title: 'Citizen',
                    subtitle: 'Report local issues',
                    icon: Icons.person_outline_rounded,
                    selected: selectedRole == 'Citizen',
                    onTap: () => setState(() {
                      selectedRole = 'Citizen';
                      selectedDepartment = null;
                    }),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: _RoleOption(
                    title: 'Worker',
                    subtitle: 'Resolve assigned issues',
                    icon: Icons.engineering_outlined,
                    selected: selectedRole == 'Worker',
                    onTap: () => setState(() => selectedRole = 'Worker'),
                  ),
                ),
              ],
            ),
            if (selectedRole == 'Worker') ...[
              const SizedBox(height: 18),
              const Text('Select department', style: TextStyle(fontWeight: FontWeight.w700)),
              const SizedBox(height: 8),
              DropdownButtonFormField<String>(
                value: selectedDepartment,
                isExpanded: true,
                decoration: const InputDecoration(
                  hintText: 'Choose your department',
                  prefixIcon: Icon(Icons.apartment_outlined),
                ),
                items: departments.map((department) => DropdownMenuItem<String>(
                  value: department,
                  child: Text(department),
                )).toList(),
                onChanged: (value) => setState(() => selectedDepartment = value),
              ),
            ],
            const SizedBox(height: 20),
            const Text('Full name', style: TextStyle(fontWeight: FontWeight.w700)),
            const SizedBox(height: 8),
            TextField(
              controller: nameController,
              textCapitalization: TextCapitalization.words,
              decoration: const InputDecoration(
                hintText: 'Enter your full name',
                prefixIcon: Icon(Icons.person_outline),
              ),
            ),
            const SizedBox(height: 16),
            const Text('Email address', style: TextStyle(fontWeight: FontWeight.w700)),
            const SizedBox(height: 8),
            TextField(
              controller: emailController,
              keyboardType: TextInputType.emailAddress,
              decoration: const InputDecoration(
                hintText: 'Enter your email',
                prefixIcon: Icon(Icons.email_outlined),
              ),
            ),
            const SizedBox(height: 16),
            const Text('Password', style: TextStyle(fontWeight: FontWeight.w700)),
            const SizedBox(height: 8),
            TextField(
              controller: passwordController,
              obscureText: hidePassword,
              decoration: InputDecoration(
                hintText: 'Create a password (min. 6 characters)',
                prefixIcon: const Icon(Icons.lock_outline),
                suffixIcon: IconButton(
                  icon: Icon(hidePassword ? Icons.visibility_off : Icons.visibility),
                  onPressed: () => setState(() => hidePassword = !hidePassword),
                ),
              ),
            ),
            const SizedBox(height: 16),
            const Text('Confirm password', style: TextStyle(fontWeight: FontWeight.w700)),
            const SizedBox(height: 8),
            TextField(
              controller: confirmPasswordController,
              obscureText: hideConfirmPassword,
              decoration: InputDecoration(
                hintText: 'Enter password again',
                prefixIcon: const Icon(Icons.lock_outline),
                suffixIcon: IconButton(
                  icon: Icon(hideConfirmPassword ? Icons.visibility_off : Icons.visibility),
                  onPressed: () => setState(() => hideConfirmPassword = !hideConfirmPassword),
                ),
              ),
            ),
            const SizedBox(height: 24),
            PrimaryButton(label: 'Sign Up', onPressed: _continueToOtp),
            const SizedBox(height: 16),
            const Text(
              'We will send an email verification code in the connected version of the app.',
              textAlign: TextAlign.center,
              style: TextStyle(color: AppTheme.muted, fontSize: 12),
            ),
          ],
        ),
      ),
    );
  }
}


class _RoleOption extends StatelessWidget {
  final String title;
  final String subtitle;
  final IconData icon;
  final bool selected;
  final VoidCallback onTap;

  const _RoleOption({
    required this.title,
    required this.subtitle,
    required this.icon,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(14),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 14),
        decoration: BoxDecoration(
          color: selected ? AppTheme.paleMint : Colors.white,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(
            color: selected ? AppTheme.teal : const Color(0xFFDDE8E5),
            width: selected ? 1.6 : 1,
          ),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(icon, color: AppTheme.teal, size: 25),
            const SizedBox(height: 8),
            Text(title, style: const TextStyle(fontWeight: FontWeight.w800, color: AppTheme.ink)),
            const SizedBox(height: 3),
            Text(subtitle, style: const TextStyle(fontSize: 11, color: AppTheme.muted)),
            const SizedBox(height: 7),
            Align(
              alignment: Alignment.centerRight,
              child: Icon(
                selected ? Icons.radio_button_checked : Icons.radio_button_off,
                color: selected ? AppTheme.teal : AppTheme.muted,
                size: 19,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
