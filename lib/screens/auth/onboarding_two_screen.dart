import 'package:flutter/material.dart';
import '../../theme/app_theme.dart';
import '../../widgets/brand_logo.dart';
import '../../widgets/primary_button.dart';
import 'onboarding_three_screen.dart';

class OnboardingTwoScreen extends StatelessWidget {
  const OnboardingTwoScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.white,
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(18, 14, 18, 28),
          child: Column(
            children: [
              Align(
                alignment: Alignment.centerRight,
                child: TextButton(
                  onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const OnboardingThreeScreen())),
                  child: const Text('Skip', style: TextStyle(color: AppTheme.muted, fontSize: 12)),
                ),
              ),
              const SizedBox(height: 4),
              Container(
                height: 190,
                width: double.infinity,
                decoration: BoxDecoration(color: AppTheme.paleMint, borderRadius: BorderRadius.circular(15)),
                child: Column(
                  children: [
                    const SizedBox(height: 16),
                    const BrandLogo(iconSize: 17, fontSize: 14),
                    const Spacer(),
                    Container(
                      width: 82, height: 82,
                      decoration: BoxDecoration(color: AppTheme.tealLight, borderRadius: BorderRadius.circular(17)),
                      child: const Icon(Icons.format_list_bulleted_rounded, color: Colors.white, size: 36),
                    ),
                    const Spacer(),
                  ],
                ),
              ),
              const SizedBox(height: 18),
              const Text('Follow every update',
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 19, fontWeight: FontWeight.w500, color: AppTheme.ink)),
              const SizedBox(height: 10),
              const Text('See when your report is verified, assigned,repaired and resolved.',
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 10.5, height: 1.45, color: AppTheme.muted)),
              const SizedBox(height: 13),
              const _PageDots(active: 1),
              const Spacer(),
              PrimaryButton(
                label: 'Next',
                icon: Icons.arrow_forward_rounded,
                onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const OnboardingThreeScreen())),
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
  Widget build(BuildContext context) => Row(
    mainAxisAlignment: MainAxisAlignment.center,
    children: List.generate(3, (i) => Container(
      margin: const EdgeInsets.symmetric(horizontal: 3),
      width: i == active ? 15 : 5, height: 4,
      decoration: BoxDecoration(color: i == active ? AppTheme.deepTeal : const Color(0xFFC7D6D6), borderRadius: BorderRadius.circular(4)),
    )),
  );
}
