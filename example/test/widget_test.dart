import 'package:fiam_custom_display_example/main.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('explains a missing Firebase setup', (tester) async {
    firebaseError = 'no config';
    await tester.pumpWidget(const ExampleApp());
    expect(find.textContaining('flutterfire configure'), findsOneWidget);
  });
}
