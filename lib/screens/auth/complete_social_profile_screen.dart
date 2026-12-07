import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';

import '../../services/auth_service.dart';
import '../../services/firestore_service.dart';
import '../../services/user_profile_store.dart';
import '../../theme/app_palette.dart';
import '../../widgets/brand_mark.dart';
import '../../widgets/primary_button.dart';
import '../../widgets/theme_toggle_button.dart';

/// Screen displayed to first-time Google or Facebook users to complete their profile
/// (Full Name, Phone Number, Role selection: Citizen or Worker, Department if Worker).
class CompleteSocialProfileScreen extends StatefulWidget {
  const CompleteSocialProfileScreen({
    super.key,
    required this.user,
  });

  final User user;

  @override
  State<CompleteSocialProfileScreen> createState() =>
      _CompleteSocialProfileScreenState();
}

class _CompleteSocialProfileScreenState
    extends State<CompleteSocialProfileScreen> {
  late final TextEditingController nameController;
  late final TextEditingController emailController;
  late final TextEditingController phoneController;

  String selectedRole = 'Citizen';
  String? selectedDepartment;
  bool _isSubmitting = false;

  static const departments = <String>[
    'Water',
    'Electricity',
    'Sanitation',
    'Roads & Infrastructure',
    'Gas',
    'Public Safety',
  ];

  @override
  void initState() {
    super.initState();
    nameController = TextEditingController(
      text: widget.user.displayName ?? '',
    );
    // For Facebook sign-ins, email may be unavailable; allow user to edit
    emailController = TextEditingController(
      text: widget.user.email ?? '',
    );
    phoneController = TextEditingController(
      text: widget.user.phoneNumber ?? '',
    );
  }

  @override
  void dispose() {
    nameController.dispose();
    emailController.dispose();
    phoneController.dispose();
    super.dispose();
  }

  void _showMessage(String text) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(text)),
    );
  }

  bool _isValidEmail(String email) {
    final regex = RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$');
    return regex.hasMatch(email);
  }

  Future<void> _handleCompleteProfile() async {
    if (_isSubmitting) return;

    final name = nameController.text.trim();
    final email = emailController.text.trim();
    final phone = phoneController.text.trim();

    if (name.isEmpty) {
      _showMessage('Please enter your full name.');
      return;
    }

    if (email.isEmpty || !_isValidEmail(email)) {
      _showMessage('Please enter a valid email address.');
      return;
    }

    if (phone.length < 10) {
      _showMessage('Please enter a valid phone number (at least 10 digits).');
      return;
    }

    if (selectedRole != 'Citizen' && selectedRole != 'Worker') {
      _showMessage('Please select a valid role.');
      return;
    }

    if (selectedRole == 'Worker' &&
        (selectedDepartment == null || selectedDepartment!.isEmpty)) {
      _showMessage('Please select your department.');
      return;
    }

    setState(() => _isSubmitting = true);

    try {
      final uid = widget.user.uid;

      await FirestoreService.instance.createUserProfile(
        uid: uid,
        name: name,
        email: email,
        role: selectedRole,
        phone: phone,
        department: selectedRole == 'Worker' ? selectedDepartment : null,
        departmentName: selectedRole == 'Worker' ? selectedDepartment : null,
        workerApproved: selectedRole == 'Worker' ? false : null,
        emailVerified: widget.user.emailVerified,
        status: selectedRole == 'Worker' ? 'Pending' : 'Active',
      );

      UserProfileStore.instance.updateProfile(
        uid: uid,
        name: name,
        email: email,
        phone: phone,
        role: selectedRole,
        department: selectedRole == 'Worker' ? selectedDepartment : null,
        workerApproved: selectedRole == 'Worker' ? false : null,
        hasProfile: true,
        emailVerified: widget.user.emailVerified,
        status: selectedRole == 'Worker' ? 'Pending' : 'Active',
      );

      if (!mounted) return;

      await AuthService.instance.navigateAfterAuth(context);
    } on FirebaseException catch (e) {
      if (!mounted) return;
      _showMessage('Firestore error (${e.code}). Please try again.');
    } catch (e) {
      if (!mounted) return;
      _showMessage('Could not save profile: $e. Please try again.');
    } finally {
      if (mounted) {
        setState(() => _isSubmitting = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.palette;
    final textTheme = Theme.of(context).textTheme;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Complete Profile'),
        actions: const [ThemeToggleButton()],
      ),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(24, 8, 24, 28),
          children: [
            const Center(child: BrandMark(size: 64)),
            const SizedBox(height: 14),
            Text(
              'Complete Your Profile',
              textAlign: TextAlign.center,
              style: textTheme.headlineMedium?.copyWith(
                fontSize: 26,
                fontWeight: FontWeight.w800,
                color: colors.primary,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              'Specify your details and role to continue to CivicPulse',
              textAlign: TextAlign.center,
              style: textTheme.bodyMedium?.copyWith(
                color: colors.textSecondary,
              ),
            ),
            const SizedBox(height: 24),
            Text(
              'I am joining as',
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
                    onTap: () => setState(() {
                      selectedRole = 'Worker';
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
                items: departments.map((department) {
                  return DropdownMenuItem<String>(
                    value: department,
                    child: Text(department),
                  );
                }).toList(),
                onChanged: (value) {
                  setState(() {
                    selectedDepartment = value;
                  });
                },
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
              readOnly: widget.user.email != null && widget.user.email!.isNotEmpty,
              decoration: const InputDecoration(
                hintText: 'Enter your email address',
                prefixIcon: Icon(Icons.email_outlined),
              ),
            ),
            const SizedBox(height: 16),
            _FieldLabel('Phone Number'),
            const SizedBox(height: 8),
            TextField(
              controller: phoneController,
              keyboardType: TextInputType.phone,
              textInputAction: TextInputAction.done,
              decoration: const InputDecoration(
                hintText: 'Enter your phone number',
                prefixIcon: Icon(Icons.phone_outlined),
              ),
            ),
            const SizedBox(height: 28),
            PrimaryButton(
              label: _isSubmitting ? 'Saving Profile...' : 'Complete Profile',
              onPressed: _isSubmitting ? null : _handleCompleteProfile,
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

    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(14),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        padding: const EdgeInsets.symmetric(
          horizontal: 12,
          vertical: 14,
        ),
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
            Icon(
              icon,
              color: colors.primary,
              size: 25,
            ),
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
              style: TextStyle(
                fontSize: 12.5,
                color: colors.textSecondary,
              ),
            ),
            const SizedBox(height: 7),
            Align(
              alignment: Alignment.centerRight,
              child: Icon(
                selected ? Icons.radio_button_checked : Icons.radio_button_off,
                color: selected ? colors.primary : colors.textMuted,
                size: 19,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
