import 'package:civic_pulse/models/local_issue_report.dart';
import 'package:civic_pulse/screens/shared/app_screens.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

LocalIssueReport report(String id, String status, String description) {
  return LocalIssueReport(
    id: id,
    category: 'Water Supply',
    description: description,
    address: 'Sahiwal',
    createdAt: DateTime(2026, 12, 26),
    status: status,
    citizenId: 'citizen-1',
  );
}

void main() {
  test('resolved filter keeps Resolved, drops active', () {
    final reports = [
      report('1', 'Resolved', 'Fixed leakage'),
      report('2', 'In progress', 'Still working'),
      report('3', 'resolved', 'Legacy lowercase'),
    ];
    final history = filterIncidentHistory(reports);
    expect(history.map((r) => r.id), containsAll(['1', '3']));
    expect(history.map((r) => r.id), isNot(contains('2')));
  });

  testWidgets('Incident History shows resolved report from stream', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        home: IncidentHistoryScreen(
          reportsStream: Stream.value([
            report('1', 'Resolved', 'Fixed leakage'),
            report('2', 'Reported', 'New report'),
          ]),
        ),
      ),
    );
    await tester.pump();
    expect(find.text('Fixed leakage'), findsOneWidget);
    expect(find.text('New report'), findsNothing);
    expect(find.text('No resolved incidents yet'), findsNothing);
  });
}
