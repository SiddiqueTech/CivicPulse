import 'package:civic_pulse/theme/app_theme.dart';
import 'package:civic_pulse/widgets/report_filter_bar.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  Widget harness({
    required List<ReportFilterGroup> groups,
    required ValueChanged<Map<String, String>> onChanged,
    Size size = const Size(360, 800),
    double textScale = 1.0,
  }) {
    return MaterialApp(
      theme: AppTheme.light,
      home: MediaQuery(
        data: MediaQueryData(
          size: size,
          textScaler: TextScaler.linear(textScale),
        ),
        child: Scaffold(
          body: ReportFilterBar(
            searchController: TextEditingController(),
            onSearchChanged: (_) {},
            searchHint: 'Search reports...',
            status: 'All',
            onStatusChanged: (_) {},
            groups: groups,
            onGroupsChanged: onChanged,
          ),
        ),
      ),
    );
  }

  const groups = [
    ReportFilterGroup(
      label: 'Category',
      options: ['All', 'Road Damage', 'Garbage'],
      selected: 'All',
      defaultValue: 'All',
    ),
    ReportFilterGroup(
      label: 'Sort',
      options: ['Newest first', 'Oldest first'],
      selected: 'Newest first',
      defaultValue: 'Newest first',
    ),
  ];

  testWidgets('filter sheet apply returns selections', (tester) async {
    Map<String, String>? result;
    await tester.pumpWidget(
      harness(groups: groups, onChanged: (v) => result = v),
    );
    expect(find.text('Filters'), findsOneWidget);
    // No active badge / chips initially.
    expect(find.text('Clear all'), findsNothing);

    await tester.tap(find.text('Filters'));
    await tester.pumpAndSettle();
    expect(find.text('Category'), findsOneWidget);
    await tester.tap(find.text('Garbage'));
    await tester.tap(find.text('Oldest first'));
    await tester.pump();
    await tester.tap(find.text('Apply filters'));
    await tester.pumpAndSettle();
    expect(result, {'Category': 'Garbage', 'Sort': 'Oldest first'});
  });

  testWidgets('sheet clear all resets to defaults', (tester) async {
    Map<String, String>? result;
    await tester.pumpWidget(
      harness(
        groups: const [
          ReportFilterGroup(
            label: 'Category',
            options: ['All', 'Garbage'],
            selected: 'Garbage',
            defaultValue: 'All',
          ),
        ],
        onChanged: (v) => result = v,
      ),
    );
    // Active chip + badge visible.
    expect(find.text('Category: Garbage'), findsOneWidget);
    expect(find.text('1'), findsOneWidget);

    await tester.tap(find.text('Filters'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Clear all').last);
    await tester.pump();
    await tester.tap(find.text('Apply filters'));
    await tester.pumpAndSettle();
    expect(result, {'Category': 'All'});
  });

  testWidgets('removing active chip clears only that group', (tester) async {
    Map<String, String>? result;
    await tester.pumpWidget(
      harness(
        groups: const [
          ReportFilterGroup(
            label: 'Category',
            options: ['All', 'Garbage'],
            selected: 'Garbage',
            defaultValue: 'All',
          ),
          ReportFilterGroup(
            label: 'Sort',
            options: ['Newest first', 'Oldest first'],
            selected: 'Oldest first',
            defaultValue: 'Newest first',
          ),
        ],
        onChanged: (v) => result = v,
      ),
    );
    expect(find.text('2'), findsOneWidget);
    await tester.tap(find.descendant(of: find.byType(InputChip).first, matching: find.byType(Icon)).last);
    await tester.pump();
    expect(result, {'Category': 'All', 'Sort': 'Oldest first'});
  });

  testWidgets('filter bar fits 320dp at 1.3x text, light and dark', (
    tester,
  ) async {
    for (final theme in [AppTheme.light, AppTheme.dark]) {
      await tester.pumpWidget(
        MaterialApp(
          theme: theme,
          home: MediaQuery(
            data: const MediaQueryData(
              size: Size(320, 640),
              textScaler: TextScaler.linear(1.3),
            ),
            child: Scaffold(
              body: ReportFilterBar(
                searchController: TextEditingController(),
                onSearchChanged: (_) {},
                searchHint: 'Search title, category, location',
                status: 'Submitted for verification',
                onStatusChanged: (_) {},
                groups: const [
                  ReportFilterGroup(
                    label: 'Department',
                    options: ['All', 'Road Maintenance'],
                    selected: 'Road Maintenance',
                    defaultValue: 'All',
                  ),
                ],
                onGroupsChanged: (_) {},
              ),
            ),
          ),
        ),
      );
      await tester.pump();
      expect(tester.takeException(), isNull);
      await tester.tap(find.text('Filters'));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      await tester.tap(find.text('Apply filters'));
      await tester.pumpAndSettle();
    }
  });
}
