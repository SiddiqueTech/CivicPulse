import 'package:flutter/material.dart';

import '../../services/local_storage_service.dart';
import '../../theme/app_palette.dart';
import '../../widgets/brand_logo.dart';
import '../../widgets/primary_button.dart';
import '../../widgets/theme_toggle_button.dart';
import 'onboarding_one_screen.dart';

/// First-launch welcome screen, shown once before onboarding.
///
/// A themed hero image introduces CivicPulse; tapping **Get Started**
/// persists the welcome-seen flag and continues into the existing
/// onboarding sequence. Returning or signed-in users never see this.
class WelcomeScreen extends StatelessWidget {
  const WelcomeScreen({super.key});

  Future<void> _getStarted(BuildContext context) async {
    await LocalStorageService.instance.markWelcomeSeen();
    if (!context.mounted) return;
    Navigator.pushAndRemoveUntil(
      context,
      MaterialPageRoute(builder: (_) => const OnboardingOneScreen()),
      (route) => false,
    );
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.palette;
    return Scaffold(
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(24, 20, 24, 28),
          child: Column(
            children: [
              Row(
                children: [
                  const SizedBox(width: 48),
                  const Expanded(
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      child: BrandLogo(iconSize: 26, fontSize: 28),
                    ),
                  ),
                  const ThemeToggleButton(),
                ],
              ),
              const SizedBox(height: 20),
              // Hero image in a rounded card so its light background looks
              // intentional in both light and dark themes. Cover crops the
              // image's empty top/bottom space first, keeping the citizen,
              // worker and pulse line visible on tall and short screens. The
              // illustration is green-tinted, so a royal-blue overlay tint shifts it
              // into the Theme 4 blue family without replacing the artwork.
              Expanded(
                child: Container(
                  width: double.infinity,
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(28),
                    border: Border.all(color: colors.border),
                    boxShadow: [
                      BoxShadow(
                        color: colors.primary.withValues(alpha: 0.14),
                        blurRadius: 24,
                        offset: const Offset(0, 10),
                      ),
                    ],
                  ),
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(28),
                    child: ColorFiltered(
                      colorFilter: ColorFilter.mode(
                        const Color(0xFF2563EB).withValues(alpha: 0.28),
                        BlendMode.overlay,
                      ),
                      child: Image.asset(
                        'assets/images/welcome_hero.webp',
                        fit: BoxFit.cover,
                        alignment: Alignment.center,
                        semanticLabel:
                            'Citizen reporting a civic issue while a worker '
                            'repairs a street light',
                      ),
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 24),
              Text(
                'Report civic issues. Track progress.\n'
                'Build a better community.',
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: colors.textPrimary,
                  fontSize: 17,
                  fontWeight: FontWeight.w700,
                  height: 1.45,
                ),
              ),
              const SizedBox(height: 10),
              Text(
                'Your city, your voice — report a problem and watch '
                'it get fixed.',
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: colors.textMuted,
                  fontSize: 14,
                  height: 1.45,
                ),
              ),
              const SizedBox(height: 24),
              PrimaryButton(
                label: 'Get Started',
                icon: Icons.arrow_forward_rounded,
                onPressed: () => _getStarted(context),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
