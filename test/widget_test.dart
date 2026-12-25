import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:assets_management/features/auth/presentation/widgets/three_dots_loader.dart';

void main() {
  testWidgets('ThreeDotsLoader renders 3 dots', (WidgetTester tester) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          body: Center(
            child: ThreeDotsLoader(
              color: Colors.blue,
              size: 10.0,
              spacing: 6.0,
            ),
          ),
        ),
      ),
    );

    // Verify that the ThreeDotsLoader is rendered
    expect(find.byType(ThreeDotsLoader), findsOneWidget);

    // Verify that 3 Container widgets representing the dots are rendered
    final dotContainers = find.descendant(
      of: find.byType(ThreeDotsLoader),
      matching: find.byType(Container),
    );
    expect(dotContainers, findsNWidgets(3));
  });
}
