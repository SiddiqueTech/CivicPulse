import 'package:flutter/material.dart';
import '../../theme/app_theme.dart';

class CategoryScreen extends StatefulWidget {
  const CategoryScreen({super.key});

  @override
  State<CategoryScreen> createState() => _CategoryScreenState();
}

class _CategoryScreenState extends State<CategoryScreen> {
  String selected = 'Roads';
  final categories = const [
    ('Roads', Icons.add_road_rounded),
    ('Water', Icons.water_drop_outlined),
    ('Electricity', Icons.bolt_rounded),
    ('Garbage', Icons.delete_outline_rounded),
    ('Gas', Icons.local_fire_department_outlined),
    ('Safety', Icons.shield_outlined),
  ];

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Report an Issue'),
        backgroundColor: AppTheme.deepTeal,
      ),
      body: Padding(
        padding: const EdgeInsets.all(18),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('What would you like to report?',
              style: TextStyle(fontSize: 21, fontWeight: FontWeight.w800, color: AppTheme.deepTeal)),
            const SizedBox(height: 7),
            const Text('Choose the category that best matches the problem.',
              style: TextStyle(fontSize: 12, color: AppTheme.muted)),
            const SizedBox(height: 22),
            Expanded(
              child: GridView.builder(
                itemCount: categories.length,
                gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                  crossAxisCount: 2, crossAxisSpacing: 12, mainAxisSpacing: 12, childAspectRatio: 1.15),
                itemBuilder: (context, index) {
                  final item = categories[index];
                  final active = selected == item.$1;
                  return InkWell(
                    borderRadius: BorderRadius.circular(15),
                    onTap: () => setState(() => selected = item.$1),
                    child: Container(
                      decoration: BoxDecoration(
                        color: active ? AppTheme.paleMint : Colors.white,
                        borderRadius: BorderRadius.circular(15),
                        border: Border.all(color: active ? AppTheme.teal : AppTheme.border, width: active ? 1.5 : 1),
                      ),
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Icon(item.$2, size: 32, color: AppTheme.teal),
                          const SizedBox(height: 10),
                          Text(item.$1, style: const TextStyle(fontWeight: FontWeight.w700, color: AppTheme.ink)),
                          if (active) const Icon(Icons.check_circle, color: AppTheme.teal, size: 16),
                        ],
                      ),
                    ),
                  );
                },
              ),
            ),
            SizedBox(
              width: double.infinity, height: 48,
              child: ElevatedButton(
                onPressed: () => ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(content: Text('$selected selected. Issue details screen is next.'))),
                style: ElevatedButton.styleFrom(backgroundColor: AppTheme.deepTeal, foregroundColor: Colors.white,
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10))),
                child: const Text('Continue'),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
