import 'package:flutter/material.dart';

import '../theme/app_palette.dart';

/// Slim progress bar shown under the app bar during the report flow
/// (Category -> Details -> Photo -> Location -> Review).
///
/// Presentation only: it reads no data and changes no navigation.
class ReportStepIndicator extends StatelessWidget
    implements PreferredSizeWidget {
  const ReportStepIndicator({super.key, required this.currentStep});

  /// 1-based step number, 1..5.
  final int currentStep;

  static const int totalSteps = 5;

  @override
  Size get preferredSize => const Size.fromHeight(34);

  @override
  Widget build(BuildContext context) {
    final colors = context.palette;
    return Container(
      color: colors.appBarBackground,
      padding: const EdgeInsets.fromLTRB(16, 2, 16, 10),
      child: Row(
        children: [
          for (var step = 1; step <= totalSteps; step++) ...[
            Expanded(
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 250),
                height: 5,
                decoration: BoxDecoration(
                  color: step <= currentStep
                      ? Colors.white
                      : Colors.white.withValues(alpha: 0.35),
                  borderRadius: BorderRadius.circular(999),
                ),
              ),
            ),
            if (step < totalSteps) const SizedBox(width: 6),
          ],
          const SizedBox(width: 10),
          Text(
            '$currentStep/$totalSteps',
            style: const TextStyle(
              color: Colors.white,
              fontSize: 12,
              fontWeight: FontWeight.w700,
            ),
          ),
        ],
      ),
    );
  }
}
