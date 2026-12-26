import 'package:flutter/material.dart';

import '../../models/issue_report_draft.dart';
import '../../theme/app_palette.dart';
import '../../widgets/report_step_indicator.dart';
import '../../widgets/theme_toggle_button.dart';
import 'report_details_screen.dart';

class CategoryScreen extends StatefulWidget {
  const CategoryScreen({super.key});

  @override
  State<CategoryScreen> createState() => _CategoryScreenState();
}

class _CategoryScreenState extends State<CategoryScreen> {
  String selected = 'Water Supply';
  // Each category keeps its own friendly colour so citizens can spot it
  // quickly, even at a glance.
  final categories = const [
    ('Water Supply', Icons.water_drop_outlined, Color(0xFF0284C7)),
    ('Electricity', Icons.bolt_rounded, Color(0xFFD97706)),
    ('Gas', Icons.local_fire_department_outlined, Color(0xFFEA580C)),
    ('Sanitation', Icons.delete_outline_rounded, Color(0xFF059669)),
    ('Road Maintenance', Icons.add_road_rounded, Color(0xFF475569)),
    ('Street Lights', Icons.lightbulb_outline_rounded, Color(0xFFCA8A04)),
    ('Drainage', Icons.water_outlined, Color(0xFF0F766E)),
    ('Public Property', Icons.apartment_outlined, Color(0xFF7C3AED)),
    ('Other', Icons.more_horiz_rounded, Color(0xFF64748B)),
  ];

  @override
  Widget build(BuildContext context) {
    final colors = context.palette;
    return Scaffold(
      appBar: AppBar(
        title: const Text('Report an Issue'),
        actions: const [ThemeToggleButton()],
        bottom: const ReportStepIndicator(currentStep: 1),
      ),
      body: Padding(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'What would you like to report?',
              style: TextStyle(
                fontSize: 22,
                fontWeight: FontWeight.w800,
                color: colors.textPrimary,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              'Choose the category that best matches the problem.',
              style: TextStyle(
                fontSize: 13.5,
                height: 1.4,
                color: colors.textSecondary,
              ),
            ),
            const SizedBox(height: 15),
            Expanded(
              child: GridView.builder(
                itemCount: categories.length,
                padding: const EdgeInsets.only(bottom: 8),
                gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                  crossAxisCount: 2,
                  crossAxisSpacing: 8,
                  mainAxisSpacing: 8,
                  mainAxisExtent: 74,
                ),
                itemBuilder: (context, index) {
                  final item = categories[index];
                  final active = selected == item.$1;
                  return Material(
                    color: active
                        ? colors.primaryContainer
                        : colors.surfaceElevated,
                    borderRadius: BorderRadius.circular(18),
                    child: InkWell(
                      borderRadius: BorderRadius.circular(18),
                      onTap: () => setState(() => selected = item.$1),
                      child: AnimatedContainer(
                        duration: const Duration(milliseconds: 150),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 6,
                        ),
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(18),
                          border: Border.all(
                            color: active ? colors.primary : colors.border,
                            width: active ? 1.8 : 1,
                          ),
                        ),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.start,
                          children: [
                            Container(
                              width: 38,
                              height: 38,
                              decoration: BoxDecoration(
                                color: item.$3.withValues(alpha: 0.14),
                                shape: BoxShape.circle,
                              ),
                              child: Icon(item.$2, size: 20, color: item.$3),
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                item.$1,
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  fontSize: 13,
                                  fontWeight: active
                                      ? FontWeight.w700
                                      : FontWeight.w600,
                                  color: colors.textPrimary,
                                ),
                              ),
                            ),
                            if (active)
                              Icon(
                                Icons.check_circle,
                                color: colors.primary,
                                size: 16,
                              ),
                          ],
                        ),
                      ),
                    ),
                  );
                },
              ),
            ),
            SizedBox(
              width: double.infinity,
              height: 54,
              child: ElevatedButton(
                onPressed: () => Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (_) => ReportDetailsScreen(
                      draft: IssueReportDraft(category: selected),
                    ),
                  ),
                ),
                child: const Text(
                  'Continue',
                  style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
