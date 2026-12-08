import 'package:fiam_custom_display_example/main.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('shows the trigger button', (tester) async {
    await tester.pumpWidget(const ExampleApp());
    expect(
      find.widgetWithText(FilledButton, 'Trigger example_trigger'),
      findsOneWidget,
    );
  });
}
