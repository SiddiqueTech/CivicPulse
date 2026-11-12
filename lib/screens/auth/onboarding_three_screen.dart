import 'package:flutter/material.dart';

import '../../theme/app_palette.dart';
import '../../widgets/brand_logo.dart';
import '../../widgets/primary_button.dart';
import '../../widgets/theme_toggle_button.dart';
import 'login_screen.dart';

class OnboardingThreeScreen extends StatelessWidget {
  const OnboardingThreeScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final colors = context.palette;
    return Scaffold(
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(18, 8, 18, 28),
          child: Column(
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  const ThemeToggleButton(),
                  TextButton(
                    onPressed: () => Navigator.push(
                      context,
                      MaterialPageRoute(builder: (_) => const LoginScreen()),
                    ),
                    child: Text(
                      'Skip',
                      style: TextStyle(
                        color: colors.textSecondary,
                        fontSize: 14,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 4),
              Container(
                height: 190,
                width: double.infinity,
                decoration: BoxDecoration(
                  color: colors.surfaceAlt,
                  borderRadius: BorderRadius.circular(15),
                  border: Border.all(color: colors.border),
                ),
                child: Column(
                  children: [
                    const SizedBox(height: 16),
                    const BrandLogo(iconSize: 17, fontSize: 14),
                    const Spacer(),
                    Container(
                      width: 82,
                      height: 82,
                      decoration: BoxDecoration(
                        color: colors.primary,
                        borderRadius: BorderRadius.circular(17),
                      ),
                      child: Icon(
                        Icons.home_outlined,
                        color: colors.onPrimary,
                        size: 36,
                      ),
                    ),
                    const Spacer(),
                  ],
                ),
              ),
              const SizedBox(height: 18),
              Text(
                'Help build a better neighborhood',
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 22,
                  height: 1.25,
                  fontWeight: FontWeight.w700,
                  color: colors.textPrimary,
                ),
              ),
              const SizedBox(height: 10),
              Text(
                'Small reports become visible progress for the whole community.',
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 13.5,
                  height: 1.5,
                  color: colors.textSecondary,
                ),
              ),
              const SizedBox(height: 13),
              const _PageDots(active: 2),
              const Spacer(),
              PrimaryButton(
                label: 'Get started',
                icon: Icons.arrow_forward_rounded,
                onPressed: () => Navigator.push(
                  context,
                  MaterialPageRoute(builder: (_) => const LoginScreen()),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _PageDots extends StatelessWidget {
  final int active;
  const _PageDots({required this.active});

  @override
  Widget build(BuildContext context) {
    final colors = context.palette;
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: List.generate(
        3,
        (i) => Container(
          margin: const EdgeInsets.symmetric(horizontal: 3),
          width: i == active ? 15 : 5,
          height: 4,
          decoration: BoxDecoration(
            color: i == active ? colors.primary : colors.borderStrong,
            borderRadius: BorderRadius.circular(4),
          ),
        ),
      ),
    );
  }
}
