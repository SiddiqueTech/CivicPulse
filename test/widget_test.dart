import 'package:flutter_test/flutter_test.dart';
import 'package:civic_pulse/app.dart';

void main() {
  testWidgets('CivicPulseApp smoke test', (WidgetTester tester) async {
    // Build our app and trigger a frame.
    await tester.pumpWidget(const CivicPulseApp());

    // Verify that CivicPulse text is rendered on splash screen.
    expect(find.text('CivicPulse'), findsOneWidget);
  });
}
