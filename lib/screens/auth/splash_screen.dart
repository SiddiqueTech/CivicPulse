import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../theme/app_theme.dart';
import '../../widgets/brand_logo.dart';
import '../../widgets/primary_button.dart';
import '../../widgets/theme_toggle_button.dart';
import 'onboarding_one_screen.dart';

class SplashScreen extends StatelessWidget {
  const SplashScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light,
      child: Scaffold(
        backgroundColor: AppTheme.splashBackground,
        body: SafeArea(
          child: Stack(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(24, 18, 24, 18),
                child: Column(
                  children: [
                    const SizedBox(height: 72),
                    const BrandLogo(light: true, iconSize: 20, fontSize: 19),
                    const SizedBox(height: 18),
                    const Text(
                      'Report local issues. Track progress.\nBuild a better community.',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        color: AppTheme.splashMuted,
                        fontSize: 13.5,
                        height: 1.55,
                      ),
                    ),
                    const Spacer(),
                    SizedBox(
                      height: 132,
                      width: double.infinity,
                      child: CustomPaint(painter: _CityPainter()),
                    ),
                    const SizedBox(height: 65),
                    PrimaryButton(
                      label: 'Continue',
                      onBrand: true,
                      icon: Icons.arrow_forward_rounded,
                      onPressed: () => Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (_) => const OnboardingOneScreen(),
                        ),
                      ),
                    ),
                    const SizedBox(height: 3),
                  ],
                ),
              ),
              const Positioned(
                top: 4,
                right: 4,
                child: ThemeToggleButton(onBrand: true),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _CityPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final buildingPaint = Paint()..color = const Color(0xFF52777B);
    final linePaint = Paint()
      ..color = const Color(0xFF78989A)
      ..strokeWidth = 1;
    final buildings = <Rect>[
      Rect.fromLTWH(
        size.width * .05,
        size.height * .65,
        size.width * .10,
        size.height * .35,
      ),
      Rect.fromLTWH(
        size.width * .22,
        size.height * .40,
        size.width * .15,
        size.height * .60,
      ),
      Rect.fromLTWH(
        size.width * .45,
        size.height * .55,
        size.width * .12,
        size.height * .45,
      ),
      Rect.fromLTWH(
        size.width * .63,
        size.height * .30,
        size.width * .14,
        size.height * .70,
      ),
      Rect.fromLTWH(
        size.width * .81,
        size.height * .48,
        size.width * .12,
        size.height * .52,
      ),
    ];
    for (final rect in buildings) {
      canvas.drawRRect(
        RRect.fromRectAndRadius(rect, const Radius.circular(2)),
        buildingPaint,
      );
    }
    canvas.drawLine(
      Offset(0, size.height),
      Offset(size.width, size.height),
      linePaint,
    );
    final arcPaint = Paint()
      ..color = const Color(0xFFB8C8C9)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 3;
    final path = Path()
      ..moveTo(size.width * .16, size.height * .97)
      ..quadraticBezierTo(
        size.width * .5,
        size.height * .65,
        size.width * .82,
        size.height * .97,
      );
    canvas.drawPath(path, arcPaint);
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
