import 'package:flutter/material.dart';

import '../../services/user_profile_store.dart';
import '../../theme/app_palette.dart';
import '../../theme/theme_controller.dart';
import '../../widgets/notification_diagnostics_card.dart';
import '../../widgets/theme_toggle_button.dart';

class SettingsScreen extends StatelessWidget {
  const SettingsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final colors = context.palette;
    final textTheme = Theme.of(context).textTheme;

    return Scaffold(
      appBar: AppBar(title: const Text('Settings')),
      body: AnimatedBuilder(
        animation: UserProfileStore.instance,
        builder: (context, _) {
          final isAdmin = UserProfileStore.instance.profile.isAdmin;
          return ListView(
            padding: const EdgeInsets.all(20),
            children: [
              Text(
                'Appearance',
                style: textTheme.titleLarge?.copyWith(
                  fontWeight: FontWeight.w800,
                  color: colors.textPrimary,
                ),
              ),
              const SizedBox(height: 18),
              ValueListenableBuilder<ThemeMode>(
                valueListenable: ThemeController.mode,
                builder: (context, mode, _) {
                  final isDark = mode == ThemeMode.dark;
                  return Card(
                    child: ListTile(
                      title: Text(
                        isDark ? 'Dark mode is on' : 'Light mode is on',
                      ),
                      trailing: const ThemeToggleButton(),
                    ),
                  );
                },
              ),
              // Push diagnostics are an Admin tool: token state, stored
              // role/authorization, and a self-only test push with the
              // server's recipient/sent counts.
              if (isAdmin) ...[
                const SizedBox(height: 26),
                Text(
                  'Notifications',
                  style: textTheme.titleLarge?.copyWith(
                    fontWeight: FontWeight.w800,
                    color: colors.textPrimary,
                  ),
                ),
                const SizedBox(height: 14),
                const NotificationDiagnosticsCard(),
              ],
            ],
          );
        },
      ),
    );
  }
}
