import 'package:flutter/material.dart';

import '../../services/user_profile_store.dart';
import '../../services/auth_service.dart';
import '../../theme/app_palette.dart';
import '../../theme/theme_controller.dart';
import '../../widgets/notification_diagnostics_card.dart';
import '../../widgets/profile_avatar.dart';
import '../../widgets/profile_photo_picker.dart';
import '../../widgets/theme_toggle_button.dart';
import '../auth/login_screen.dart';
import '../shared/app_screens.dart';

/// Admin profile with picture sync across Dashboard, Drawer, and Profile.
///
/// Uses the same [UserProfileStore] as the rest of the app. Profile picture
/// changes are immediately reflected everywhere. Logout resets the session to
/// Citizen defaults — Admin access is never granted through profile editing.
class AdminProfileScreen extends StatefulWidget {
  const AdminProfileScreen({super.key});

  @override
  State<AdminProfileScreen> createState() => _AdminProfileScreenState();
}

class _AdminProfileScreenState extends State<AdminProfileScreen> {
  // Photo changes persist to Firestore and sync everywhere; removing
  // the uploaded photo falls back to the bundled Admin picture.
  Future<void> _showPhotoOptions() => changeOwnProfilePhoto(context);

  Future<void> _logout() async {
    final shouldLogout = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Logout'),
        content: const Text('Are you sure you want to logout?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Logout'),
          ),
        ],
      ),
    );
    if (shouldLogout == true && mounted) {
      // Admin privileges are not editable via profile. Logout signs out and
      // clears session; admin re-authorization comes from the identity service.
      await AuthService.instance.logout();
      if (!mounted) return;
      Navigator.pushAndRemoveUntil(
        context,
        MaterialPageRoute(builder: (_) => const LoginScreen()),
        (route) => false,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final profile = UserProfileStore.instance.profile;
    final canPop = ModalRoute.of(context)?.canPop ?? false;

    if (!profile.canAccessAdminScreens) {
      return _NotAuthorizedScreen();
    }

    return Scaffold(
      appBar: canPop
          ? AppBar(
              title: const Text('Admin Profile & Settings'),
              actions: [
                IconButton(
                  icon: const Icon(Icons.logout),
                  tooltip: 'Logout',
                  onPressed: _logout,
                ),
              ],
            )
          : null,
      body: AnimatedBuilder(
        animation: UserProfileStore.instance,
        builder: (context, _) {
          return ListView(
            padding: const EdgeInsets.all(20),
            children: [
              GestureDetector(
                onTap: _showPhotoOptions,
                child: Stack(
                  alignment: Alignment.center,
                  children: [
                    ProfileAvatar.fromProfile(
                      profile,
                      radius: 44,
                      backgroundColor: context.palette.primaryContainer,
                    ),
                    Positioned(
                      bottom: 0,
                      right: MediaQuery.of(context).size.width / 2 - 50,
                      child: Container(
                        padding: const EdgeInsets.all(6),
                        decoration: BoxDecoration(
                          color: context.palette.primary,
                          shape: BoxShape.circle,
                          border: Border.all(
                            color: context.palette.surface,
                            width: 2,
                          ),
                        ),
                        child: Icon(
                          Icons.camera_alt,
                          size: 16,
                          color: context.palette.onPrimary,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 16),
              Text(
                profile.name,
                textAlign: TextAlign.center,
                style: Theme.of(context).textTheme.titleLarge,
              ),
              const SizedBox(height: 4),
              Text(
                profile.email.isEmpty ? 'Add Email' : profile.email,
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: Theme.of(context).colorScheme.onSurfaceVariant,
                ),
              ),
              const SizedBox(height: 24),
              _SectionTitle('Account'),
              const SizedBox(height: 8),
              _SettingTile(
                icon: Icons.admin_panel_settings_outlined,
                title: 'Admin Status',
                subtitle: 'Authorized administrator',
                trailing: const Icon(Icons.verified, color: Colors.green),
                onTap: null,
              ),
              const SizedBox(height: 8),
              _SettingTile(
                icon: Icons.email_outlined,
                title: 'Email',
                subtitle: profile.email.isEmpty ? 'Not set' : profile.email,
                onTap: null,
              ),
              const SizedBox(height: 8),
              _SettingTile(
                icon: Icons.phone_outlined,
                title: 'Phone',
                subtitle: profile.phone.isEmpty ? 'Not set' : profile.phone,
                onTap: null,
              ),
              const SizedBox(height: 22),
              _SectionTitle('Notifications'),
              const SizedBox(height: 8),
              const NotificationDiagnosticsCard(),
              const SizedBox(height: 22),
              _SectionTitle('Appearance'),
              const SizedBox(height: 8),
              ValueListenableBuilder<ThemeMode>(
                valueListenable: ThemeController.mode,
                builder: (context, mode, _) {
                  final isDark = mode == ThemeMode.dark;
                  return Card(
                    child: ListTile(
                      leading: Icon(
                        isDark
                            ? Icons.dark_mode_rounded
                            : Icons.light_mode_rounded,
                        color: context.palette.primary,
                      ),
                      title: Text(
                        isDark ? 'Dark mode is on' : 'Light mode is on',
                      ),
                      trailing: const Icon(Icons.chevron_right),
                      onTap: () => ThemeController.toggle(),
                    ),
                  );
                },
              ),
              const SizedBox(height: 22),
              _SectionTitle('Support'),
              const SizedBox(height: 8),
              _SettingTile(
                icon: Icons.help_outline,
                title: 'Help & FAQs',
                onTap: () => Navigator.push(
                  context,
                  MaterialPageRoute(builder: (_) => const HelpScreen()),
                ),
              ),
              _SettingTile(
                icon: Icons.support_agent_outlined,
                title: 'Contact Support',
                onTap: () => Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (_) => const ContactSupportScreen(),
                  ),
                ),
              ),
              const SizedBox(height: 22),
              _SectionTitle('About'),
              const SizedBox(height: 8),
              _SettingTile(
                icon: Icons.info_outline,
                title: 'About CivicPulse',
                onTap: () => Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (_) => const AboutCivicPulseScreen(),
                  ),
                ),
              ),
              const SizedBox(height: 24),
              SizedBox(
                width: double.infinity,
                height: 54,
                child: OutlinedButton.icon(
                  onPressed: _logout,
                  icon: const Icon(Icons.logout),
                  label: const Text('Logout'),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: context.palette.error,
                    side: BorderSide(color: context.palette.error),
                  ),
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}

class _NotAuthorizedScreen extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    final colors = context.palette;
    return Scaffold(
      appBar: AppBar(
        title: const Text('Admin Profile'),
        actions: const [ThemeToggleButton()],
      ),
      body: Center(
        child: Padding(
          padding: const EdgeInsets.all(28),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(Icons.lock_outline, size: 56, color: colors.error),
              const SizedBox(height: 16),
              Text(
                'Admin access not authorized',
                textAlign: TextAlign.center,
                style: Theme.of(context).textTheme.titleLarge?.copyWith(
                  fontWeight: FontWeight.w800,
                  color: colors.textPrimary,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                'Admin access requires authorization from a trusted identity service.',
                textAlign: TextAlign.center,
                style: TextStyle(color: colors.textSecondary),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _SectionTitle extends StatelessWidget {
  final String text;
  const _SectionTitle(this.text);

  @override
  Widget build(BuildContext context) {
    final colors = context.palette;
    return Text(
      text,
      style: TextStyle(
        fontSize: 12,
        fontWeight: FontWeight.w800,
        letterSpacing: 1,
        color: colors.primary,
      ),
    );
  }
}

class _SettingTile extends StatelessWidget {
  final IconData icon;
  final String title;
  final String? subtitle;
  final Widget? trailing;
  final VoidCallback? onTap;

  const _SettingTile({
    required this.icon,
    required this.title,
    this.subtitle,
    this.trailing,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final colors = context.palette;
    return Card(
      child: ListTile(
        leading: Icon(icon, color: colors.primary),
        title: Text(title),
        subtitle: subtitle == null ? null : Text(subtitle!),
        trailing:
            trailing ??
            (onTap != null ? const Icon(Icons.chevron_right) : null),
        onTap: onTap,
      ),
    );
  }
}
