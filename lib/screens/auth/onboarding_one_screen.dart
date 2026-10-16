import 'package:flutter/material.dart';
import '../../theme/app_theme.dart';
import '../../widgets/brand_logo.dart';
import '../../widgets/primary_button.dart';
import 'onboarding_two_screen.dart';

class OnboardingOneScreen extends StatelessWidget {
  const OnboardingOneScreen({super.key});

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
                  onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const OnboardingTwoScreen())),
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
                      decoration: const BoxDecoration(color: AppTheme.tealLight, shape: BoxShape.circle),
                      child: const Icon(Icons.location_on_outlined, color: Colors.white, size: 36),
                    ),
                    const Spacer(),
                  ],
                ),
              ),
              const SizedBox(height: 18),
              const Text('Report problems in your community',
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 19, height: 1.2, fontWeight: FontWeight.w500, color: AppTheme.ink)),
              const SizedBox(height: 10),
              const Text('Tell the right department what needs attention in a few clear steps.',
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 10.5, height: 1.45, color: AppTheme.muted)),
              const SizedBox(height: 13),
              const _PageDots(active: 0),
              const Spacer(),
              PrimaryButton(
                label: 'Next',
                icon: Icons.arrow_forward_rounded,
                onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const OnboardingTwoScreen())),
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
      width: i == active ? 15 : 5,
      height: 4,
      decoration: BoxDecoration(
        color: i == active ? AppTheme.deepTeal : const Color(0xFFC7D6D6),
        borderRadius: BorderRadius.circular(4),
      ),
    )),
  );
}
