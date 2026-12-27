import 'dart:typed_data';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';

import '../../models/department.dart';
import '../../services/user_profile_store.dart';
import '../../services/firestore_service.dart';
import '../../services/profile_photo.dart';
import '../../services/social_auth_service.dart';
import '../../theme/app_palette.dart';
import '../../widgets/brand_mark.dart';
import '../../widgets/department_dropdown.dart';
import '../../widgets/primary_button.dart';
import '../../widgets/profile_avatar.dart';
import '../../widgets/profile_photo_picker.dart';
import '../../widgets/theme_toggle_button.dart';
import 'verification_waiting_screen.dart';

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
  CivicDepartment? selectedDepartment;

  bool _isSubmitting = false;

  /// Optional profile photo chosen at signup (saved with the profile).
  Uint8List? _photoBytes;

  User? _createdUser;
  bool _profileSaved = false;

  // Automatic verification email is attempted only once
  // during this signup flow.
  bool _verificationEmailAttempted = false;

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

  Future<void> _pickPhoto() async {
    final result = await showProfilePhotoOptions(
      context,
      hasPhoto: _photoBytes != null,
    );
    if (result == null || !mounted) return;
    setState(() => _photoBytes = result.removed ? null : result.bytes);
  }

  Future<void> _continueToOtp() async {
    if (_isSubmitting) return;

    final name = nameController.text.trim();
    final email = emailController.text.trim();
    final phone = phoneController.text.trim();
    final password = passwordController.text;
    final confirmPassword = confirmPasswordController.text;

    // -------------------- VALIDATION --------------------

    if (name.isEmpty ||
        email.isEmpty ||
        phone.isEmpty ||
        password.isEmpty ||
        confirmPassword.isEmpty) {
      _message('Please fill in all fields.');
      return;
    }

    if (!_isValidEmail(email)) {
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

    if (selectedRole != 'Citizen' && selectedRole != 'Worker') {
      _message('Invalid role selection.');
      return;
    }

    if (selectedRole == 'Worker' && selectedDepartment == null) {
      _message('Please select your department.');
      return;
    }

    setState(() {
      _isSubmitting = true;
    });

    try {
      // ---------------- 1. CREATE FIREBASE AUTH ACCOUNT ----------------

      User? user = _createdUser;

      if (user == null) {
        final userCredential = await FirebaseAuth.instance
            .createUserWithEmailAndPassword(email: email, password: password);

        user = userCredential.user;

        if (user == null) {
          throw FirebaseAuthException(
            code: 'unknown',
            message: 'Account creation returned no user.',
          );
        }

        _createdUser = user;
      }

      final uid = user.uid;

      // ---------------- 2. SAVE FIRESTORE PROFILE ----------------

      if (!_profileSaved) {
        try {
          await FirestoreService.instance.createUserProfile(
            uid: uid,
            name: name,
            email: email,
            role: selectedRole,
            phone: phone,
            department: selectedRole == 'Worker'
                ? selectedDepartment?.name
                : null,
            departmentId: selectedRole == 'Worker'
                ? selectedDepartment?.id
                : null,
            departmentName: selectedRole == 'Worker'
                ? selectedDepartment?.name
                : null,
            workerApproved: selectedRole == 'Worker' ? false : null,
            emailVerified: user.emailVerified,
            status: selectedRole == 'Worker' ? 'Pending' : 'Active',
            profileImageBase64: encodeProfilePhoto(_photoBytes),
          );

          _profileSaved = true;
        } on FirebaseException catch (e) {
          if (!mounted) return;

          _message(
            'Your account was created, but saving your profile failed '
            '(${e.code}). Please tap Sign Up again to retry. '
            'No duplicate account will be created.',
          );

          return;
        }
      }

      // ---------------- 3. UPDATE LOCAL PROFILE ----------------

      UserProfileStore.instance.updateProfile(
        uid: uid,
        name: name,
        email: email,
        phone: phone,
        role: selectedRole,
        department: selectedRole == 'Worker' ? selectedDepartment?.name : null,
        departmentId: selectedRole == 'Worker' ? selectedDepartment?.id : null,
        workerApproved: selectedRole == 'Worker' ? false : null,
        hasProfile: true,
        emailVerified: user.emailVerified,
        status: selectedRole == 'Worker' ? 'Pending' : 'Active',
        imageBytes: _photoBytes,
        clearImage: _photoBytes == null,
        clearProfileImageUrl: true,
      );

      // ---------------- 4. AUTOMATIC VERIFICATION EMAIL ----------------

      // This block attempts automatic sending only once.
      // If it fails, the user can use Resend on the next screen.

      if (!_verificationEmailAttempted) {
        _verificationEmailAttempted = true;

        try {
          await user.sendEmailVerification();
        } on FirebaseAuthException catch (e) {
          // Do not stop signup navigation.
          // The user can resend the email from the waiting screen.
          debugPrint('Verification email sending failed: ${e.code}');
        } catch (e) {
          debugPrint('Unexpected verification email error: $e');
        }
      }

      // ---------------- 5. NAVIGATE TO VERIFICATION SCREEN ----------------

      if (!mounted) return;

      Navigator.pushAndRemoveUntil(
        context,
        MaterialPageRoute(builder: (_) => const VerificationWaitingScreen()),
        (route) => false,
      );
    } on FirebaseAuthException catch (e) {
      if (!mounted) return;

      _message(_authErrorMessage(e));
    } on FirebaseException catch (e) {
      if (!mounted) return;

      _message('Firestore error (${e.code}). Please try again.');
    } catch (e) {
      if (!mounted) return;

      _message(
        'Something went wrong. Please check your connection and try again.',
      );
    } finally {
      if (mounted) {
        setState(() {
          _isSubmitting = false;
        });
      }
    }
  }

  Future<void> _handleGoogleSignIn() async {
    if (_isSubmitting) return;

    setState(() => _isSubmitting = true);

    try {
      final userCred = await SocialAuthService.instance.signInWithGoogle();

      if (!mounted) return;

      if (userCred == null || userCred.user == null) {
        setState(() => _isSubmitting = false);
        return;
      }

      await SocialAuthService.instance.handleSocialAuthSuccess(
        context: context,
        user: userCred.user!,
      );
    } on FirebaseAuthException catch (e) {
      if (!mounted) return;
      _message(SocialAuthService.instance.mapAuthErrorMessage(e));
    } catch (e) {
      if (!mounted) return;
      final detail = e.toString().replaceFirst('Exception: ', '').trim();
      _message(
        detail.isNotEmpty
            ? detail
            : 'Google sign-in failed. Please check your connection and try again.',
      );
    } finally {
      if (mounted) setState(() => _isSubmitting = false);
    }
  }

  Future<void> _handleFacebookSignIn() async {
    if (_isSubmitting) return;

    setState(() => _isSubmitting = true);

    try {
      final userCred = await SocialAuthService.instance.signInWithFacebook();

      if (!mounted) return;

      if (userCred == null || userCred.user == null) {
        setState(() => _isSubmitting = false);
        return;
      }

      await SocialAuthService.instance.handleSocialAuthSuccess(
        context: context,
        user: userCred.user!,
      );
    } on FirebaseAuthException catch (e) {
      if (!mounted) return;
      _message(SocialAuthService.instance.mapAuthErrorMessage(e));
    } catch (e) {
      if (!mounted) return;
      final detail = e.toString().replaceFirst('Exception: ', '').trim();
      _message(
        detail.isNotEmpty
            ? detail
            : 'Facebook login failed. Please check your connection and try again.',
      );
    } finally {
      if (mounted) setState(() => _isSubmitting = false);
    }
  }

  bool _isValidEmail(String email) {
    final regex = RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$');
    return regex.hasMatch(email);
  }

  String _authErrorMessage(FirebaseAuthException e) {
    switch (e.code) {
      case 'email-already-in-use':
        return 'An account with this email already exists. Please log in instead.';

      case 'invalid-email':
        return 'Please enter a valid email address.';

      case 'weak-password':
        return 'Password is too weak. Use at least 6 characters.';

      case 'operation-not-allowed':
        return 'Email/password sign-up is not enabled. Contact support.';

      case 'network-request-failed':
        return 'Network error. Check your connection and try again.';

      case 'too-many-requests':
        return 'Too many attempts. Please wait a moment and try again.';

      default:
        return 'Could not create account: ${e.message ?? e.code}. Please try again.';
    }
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

            const SizedBox(height: 20),

            Center(
              child: Column(
                children: [
                  GestureDetector(
                    onTap: _isSubmitting ? null : _pickPhoto,
                    child: ProfileAvatar(
                      name: nameController.text.trim(),
                      role: selectedRole,
                      imageBytes: _photoBytes,
                      radius: 40,
                      backgroundColor: colors.primaryContainer,
                    ),
                  ),
                  TextButton.icon(
                    onPressed: _isSubmitting ? null : _pickPhoto,
                    icon: const Icon(Icons.camera_alt_outlined, size: 18),
                    label: Text(
                      _photoBytes == null
                          ? 'Add profile photo'
                          : 'Change profile photo',
                    ),
                  ),
                ],
              ),
            ),

            const SizedBox(height: 10),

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
                    subtitle: 'Report civic issues',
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

              DepartmentDropdown(
                selectedDepartmentId: selectedDepartment?.id,
                selectedDepartmentName: selectedDepartment?.name,
                enabled: !_isSubmitting,
                onChanged: (department) {
                  setState(() {
                    selectedDepartment = department;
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
                  onPressed: () {
                    setState(() {
                      hidePassword = !hidePassword;
                    });
                  },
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
                  onPressed: () {
                    setState(() {
                      hideConfirmPassword = !hideConfirmPassword;
                    });
                  },
                ),
              ),
            ),

            const SizedBox(height: 24),

            PrimaryButton(
              label: _isSubmitting ? 'Creating account...' : 'Sign Up',
              onPressed: _isSubmitting ? null : _continueToOtp,
            ),

            const SizedBox(height: 20),

            Row(
              children: [
                const Expanded(child: Divider()),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 12),
                  child: Text(
                    'or sign up with',
                    style: textTheme.bodySmall?.copyWith(
                      color: colors.textSecondary,
                    ),
                  ),
                ),
                const Expanded(child: Divider()),
              ],
            ),

            const SizedBox(height: 16),

            OutlinedButton.icon(
              onPressed: _isSubmitting ? null : _handleGoogleSignIn,
              icon: const Icon(Icons.g_mobiledata, size: 26),
              label: const Text('Google'),
              style: OutlinedButton.styleFrom(
                foregroundColor: colors.textPrimary,
                side: BorderSide(color: colors.borderStrong),
                minimumSize: const Size.fromHeight(52),
              ),
            ),

            const SizedBox(height: 10),

            OutlinedButton.icon(
              onPressed: _isSubmitting ? null : _handleFacebookSignIn,
              icon: const Icon(Icons.facebook, size: 22),
              label: const Text('Facebook'),
              style: OutlinedButton.styleFrom(
                foregroundColor: colors.textPrimary,
                side: BorderSide(color: colors.borderStrong),
                minimumSize: const Size.fromHeight(52),
              ),
            ),

            const SizedBox(height: 16),

            Text(
              'After signing up, a verification link will be sent to your email. Please check your inbox and spam folder.',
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
        borderRadius: BorderRadius.circular(18),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 180),
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 14),
          decoration: BoxDecoration(
            color: selected ? colors.primaryContainer : colors.surface,
            borderRadius: BorderRadius.circular(18),
            border: Border.all(
              color: selected ? colors.primary : colors.borderStrong,
              width: selected ? 1.6 : 1,
            ),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 42,
                height: 42,
                decoration: BoxDecoration(
                  color: colors.primary.withValues(alpha: 0.14),
                  shape: BoxShape.circle,
                ),
                child: Icon(icon, color: colors.primary, size: 22),
              ),

              const SizedBox(height: 8),

              Text(
                title,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontWeight: FontWeight.w800,
                  color: colors.textPrimary,
                ),
              ),

              const SizedBox(height: 3),

              Text(
                subtitle,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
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
