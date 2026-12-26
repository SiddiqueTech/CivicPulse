import 'package:flutter/material.dart';

import '../../theme/app_palette.dart';
import '../../widgets/brand_logo.dart';
import '../../widgets/primary_button.dart';
import '../../widgets/theme_toggle_button.dart';
import 'onboarding_three_screen.dart';

class OnboardingTwoScreen extends StatelessWidget {
  const OnboardingTwoScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final colors = context.palette;
    return Scaffold(
      body: SafeArea(
        child: LayoutBuilder(
          builder: (context, constraints) => SingleChildScrollView(
            child: ConstrainedBox(
              constraints: BoxConstraints(minHeight: constraints.maxHeight),
              child: IntrinsicHeight(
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
                              MaterialPageRoute(
                                builder: (_) => const OnboardingThreeScreen(),
                              ),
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
                        height: (MediaQuery.sizeOf(context).height * 0.26)
                            .clamp(140.0, 210.0),
                        width: double.infinity,
                        decoration: BoxDecoration(
                          gradient: LinearGradient(
                            colors: [
                              colors.primaryContainer,
                              colors.surfaceAlt,
                            ],
                            begin: Alignment.topLeft,
                            end: Alignment.bottomRight,
                          ),
                          borderRadius: BorderRadius.circular(18),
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
                                Icons.format_list_bulleted_rounded,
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
                        'Follow every update',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          fontSize: 22,
                          fontWeight: FontWeight.w700,
                          color: colors.textPrimary,
                        ),
                      ),
                      const SizedBox(height: 10),
                      Text(
                        'See when your report is verified, assigned, repaired and resolved.',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          fontSize: 13.5,
                          height: 1.5,
                          color: colors.textSecondary,
                        ),
                      ),
                      const SizedBox(height: 13),
                      const _PageDots(active: 1),
                      const Spacer(),
                      PrimaryButton(
                        label: 'Next',
                        icon: Icons.arrow_forward_rounded,
                        onPressed: () => Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (_) => const OnboardingThreeScreen(),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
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
