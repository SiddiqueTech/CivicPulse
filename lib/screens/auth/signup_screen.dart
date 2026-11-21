import 'package:flutter/material.dart';

import '../../services/demo_accounts.dart';
import '../../services/demo_civic_store.dart';
import '../../services/user_profile_store.dart';
import '../../models/worker.dart';
import '../../theme/app_palette.dart';
import '../../widgets/brand_mark.dart';
import '../../widgets/primary_button.dart';
import '../../widgets/theme_toggle_button.dart';
import 'otp_screen.dart';

class SignupScreen extends StatefulWidget {
  const SignupScreen({super.key});

  @override
  State<SignupScreen> createState() => _SignupScreenState();
}

class _SignupScreenState extends State<SignupScreen> {
  final nameController = TextEditingController();
  final emailController = TextEditingController();
  final phoneController = TextEditingController();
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
    phoneController.dispose();
    passwordController.dispose();
    confirmPasswordController.dispose();
    super.dispose();
  }

  void _message(String message) {
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(SnackBar(content: Text(message)));
  }

  void _continueToOtp() {
    final name = nameController.text.trim();
    final email = emailController.text.trim();
    final phone = phoneController.text.trim();
    final password = passwordController.text;
    final confirmPassword = confirmPasswordController.text;

    if (selectedRole == 'Worker' && selectedDepartment == null) {
      _message('Please select your department.');
      return;
    }

    if (name.isEmpty ||
        email.isEmpty ||
        phone.isEmpty ||
        password.isEmpty ||
        confirmPassword.isEmpty) {
      _message('Please fill in all fields.');
      return;
    }
    if (!email.contains('@') || !email.contains('.')) {
      _message('Please enter a valid email address.');
      return;
    }
    if (phone.length < 10) {
      _message('Please enter a valid phone number.');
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

    UserProfileStore.instance.updateProfile(
      name: name,
      email: email,
      phone: phone,
      role: selectedRole,
      department: selectedRole == 'Worker' ? selectedDepartment : null,
    );

    // Save registration to the persistent demo account service.
    final registered = DemoAccountService.instance.register(
      name: name,
      email: email,
      password: password,
      role: selectedRole,
      department: selectedRole == 'Worker' ? selectedDepartment : null,
    );

    if (registered == null) {
      _message('An account with this email already exists.');
      return;
    }

    // If the user registered as a Worker, add them to pending worker
    // registrations so an Admin can approve them.
    if (selectedRole == 'Worker' && selectedDepartment != null) {
      DemoCivicStore.instance.addPendingWorker(Worker(
        id: 'W-${DateTime.now().millisecondsSinceEpoch}',
        name: name,
        email: email,
        department: selectedDepartment!,
        status: 'pending',
        assignedTaskCount: 0,
        completedTaskCount: 0,
        phone: phone,
      ));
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
    final colors = context.palette;
    final textTheme = Theme.of(context).textTheme;

    return Scaffold(
      appBar: AppBar(actions: const [ThemeToggleButton()]),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(24, 8, 24, 28),
          children: [
            const Center(child: BrandMark(size: 62)),
            const SizedBox(height: 14),
            Text(
              'Create Account',
              textAlign: TextAlign.center,
              style: textTheme.headlineMedium?.copyWith(
                fontSize: 28,
                fontWeight: FontWeight.w800,
                color: colors.primary,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              'Join your community with CivicPulse',
              textAlign: TextAlign.center,
              style: textTheme.bodyMedium?.copyWith(
                color: colors.textSecondary,
              ),
            ),
            const SizedBox(height: 26),
            Text(
              'I am signing up as',
              style: textTheme.titleSmall?.copyWith(
                fontWeight: FontWeight.w700,
                color: colors.textPrimary,
              ),
            ),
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
                const SizedBox(width: 8),
                Expanded(
                  child: _RoleOption(
                    title: 'Worker',
                    subtitle: 'Resolve tasks',
                    icon: Icons.engineering_outlined,
                    selected: selectedRole == 'Worker',
                    onTap: () => setState(() => selectedRole = 'Worker'),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: _RoleOption(
                    title: 'Admin',
                    subtitle: 'Manage portal',
                    icon: Icons.admin_panel_settings_outlined,
                    selected: selectedRole == 'Admin',
                    onTap: () => setState(() {
                      selectedRole = 'Admin';
                      selectedDepartment = null;
                    }),
                  ),
                ),
              ],
            ),
            if (selectedRole == 'Worker') ...[
              const SizedBox(height: 18),
              Text(
                'Select department',
                style: textTheme.titleSmall?.copyWith(
                  fontWeight: FontWeight.w700,
                  color: colors.textPrimary,
                ),
              ),
              const SizedBox(height: 8),
              DropdownButtonFormField<String>(
                initialValue: selectedDepartment,
                isExpanded: true,
                decoration: const InputDecoration(
                  hintText: 'Choose your department',
                  prefixIcon: Icon(Icons.apartment_outlined),
                ),
                items: departments
                    .map(
                      (department) => DropdownMenuItem<String>(
                        value: department,
                        child: Text(department),
                      ),
                    )
                    .toList(),
                onChanged: (value) =>
                    setState(() => selectedDepartment = value),
              ),
            ],
            const SizedBox(height: 20),
            _FieldLabel('Full name'),
            const SizedBox(height: 8),
            TextField(
              controller: nameController,
              textCapitalization: TextCapitalization.words,
              textInputAction: TextInputAction.next,
              decoration: const InputDecoration(
                hintText: 'Enter your full name',
                prefixIcon: Icon(Icons.person_outline),
              ),
            ),
            const SizedBox(height: 16),
            _FieldLabel('Email address'),
            const SizedBox(height: 8),
            TextField(
              controller: emailController,
              keyboardType: TextInputType.emailAddress,
              textInputAction: TextInputAction.next,
              decoration: const InputDecoration(
                hintText: 'Enter your email',
                prefixIcon: Icon(Icons.email_outlined),
              ),
            ),
            const SizedBox(height: 16),
            _FieldLabel('Phone Number'),
            const SizedBox(height: 8),
            TextField(
              controller: phoneController,
              keyboardType: TextInputType.phone,
              textInputAction: TextInputAction.next,
              decoration: const InputDecoration(
                hintText: 'Enter your phone number',
                prefixIcon: Icon(Icons.phone_outlined),
              ),
            ),
            const SizedBox(height: 16),
            _FieldLabel('Password'),
            const SizedBox(height: 8),
            TextField(
              controller: passwordController,
              obscureText: hidePassword,
              textInputAction: TextInputAction.next,
              decoration: InputDecoration(
                hintText: 'Create a password (min. 6 characters)',
                prefixIcon: const Icon(Icons.lock_outline),
                suffixIcon: IconButton(
                  tooltip: hidePassword ? 'Show password' : 'Hide password',
                  icon: Icon(
                    hidePassword ? Icons.visibility_off : Icons.visibility,
                  ),
                  onPressed: () => setState(() => hidePassword = !hidePassword),
                ),
              ),
            ),
            const SizedBox(height: 16),
            _FieldLabel('Confirm password'),
            const SizedBox(height: 8),
            TextField(
              controller: confirmPasswordController,
              obscureText: hideConfirmPassword,
              textInputAction: TextInputAction.done,
              decoration: InputDecoration(
                hintText: 'Enter password again',
                prefixIcon: const Icon(Icons.lock_outline),
                suffixIcon: IconButton(
                  tooltip: hideConfirmPassword
                      ? 'Show password'
                      : 'Hide password',
                  icon: Icon(
                    hideConfirmPassword
                        ? Icons.visibility_off
                        : Icons.visibility,
                  ),
                  onPressed: () => setState(
                    () => hideConfirmPassword = !hideConfirmPassword,
                  ),
                ),
              ),
            ),
            const SizedBox(height: 24),
            PrimaryButton(label: 'Sign Up', onPressed: _continueToOtp),
            const SizedBox(height: 16),
            Text(
              'We will send an email verification code in the connected version of the app.',
              textAlign: TextAlign.center,
              style: textTheme.bodySmall?.copyWith(
                color: colors.textSecondary,
                fontSize: 13,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _FieldLabel extends StatelessWidget {
  final String text;

  const _FieldLabel(this.text);

  @override
  Widget build(BuildContext context) {
    final colors = context.palette;
    return Text(
      text,
      style: Theme.of(context).textTheme.titleSmall?.copyWith(
        fontWeight: FontWeight.w700,
        color: colors.textPrimary,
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
    final colors = context.palette;
    return Semantics(
      button: true,
      selected: selected,
      label: '$title. $subtitle',
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(14),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 180),
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 14),
          decoration: BoxDecoration(
            color: selected ? colors.primaryContainer : colors.surface,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(
              color: selected ? colors.primary : colors.borderStrong,
              width: selected ? 1.6 : 1,
            ),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(icon, color: colors.primary, size: 25),
              const SizedBox(height: 8),
              Text(
                title,
                style: TextStyle(
                  fontWeight: FontWeight.w800,
                  color: colors.textPrimary,
                ),
              ),
              const SizedBox(height: 3),
              Text(
                subtitle,
                style: TextStyle(fontSize: 12.5, color: colors.textSecondary),
              ),
              const SizedBox(height: 7),
              Align(
                alignment: Alignment.centerRight,
                child: Icon(
                  selected
                      ? Icons.radio_button_checked
                      : Icons.radio_button_off,
                  color: selected ? colors.primary : colors.textMuted,
                  size: 19,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
