import 'package:fiam_custom_display/fiam_custom_display.dart';
import 'package:fiam_custom_display/src/messages.g.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final calls = <String>[];

  setUp(() {
    calls.clear();
    const prefix = 'dev.flutter.pigeon.fiam_custom_display.FiamHostApi.';
    const codec = FiamHostApi.pigeonChannelCodec;
    for (final method in [
      'attach',
      'impressionDetected',
      'messageClicked',
      'messageDismissed',
      'displayErrorEncountered',
    ]) {
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMessageHandler('$prefix$method', (data) async {
        final args = codec.decodeMessage(data) as List<Object?>?;
        calls.add([method, ...?args].join(' '));
        return codec.encodeMessage(<Object?>[null]);
      });
    }
  });

  FiamMessage modal() => FiamMessage(
        displayId: '7',
        campaignId: 'c',
        campaignName: 'Spring',
        isTestMessage: true,
        type: FiamMessageType.modal,
        title: 'Hello',
        primaryAction: FiamAction(
          url: 'https://example.com',
          button: FiamButton(text: 'Go'),
        ),
        data: {},
      );

  testWidgets('reports one impression and the click', (tester) async {
    final key = GlobalKey<NavigatorState>();
    await tester.pumpWidget(_app(key));
    await FiamCustomDisplay.instance.initialize(navigatorKey: key);

    FiamCustomDisplay.instance.displayMessage(modal());
    await tester.pumpAndSettle();
    expect(find.text('Hello'), findsOneWidget);

    await tester.tap(find.text('Go'));
    await tester.pumpAndSettle();

    expect(find.text('Hello'), findsNothing);
    expect(calls, [
      'attach',
      'impressionDetected 7',
      'messageClicked 7 FiamActionKind.primary',
    ]);
  });

  testWidgets('back button counts as a dismiss', (tester) async {
    final key = GlobalKey<NavigatorState>();
    await tester.pumpWidget(_app(key));
    await FiamCustomDisplay.instance.initialize(navigatorKey: key);

    FiamCustomDisplay.instance.displayMessage(modal());
    await tester.pumpAndSettle();
    key.currentState!.pop();
    await tester.pumpAndSettle();

    expect(calls.last, 'messageDismissed 7 FiamDismissType.click');
  });

  testWidgets('a second message waits until the first is closed', (
    tester,
  ) async {
    final key = GlobalKey<NavigatorState>();
    await tester.pumpWidget(_app(key));
    await FiamCustomDisplay.instance.initialize(navigatorKey: key);

    FiamCustomDisplay.instance.displayMessage(modal());
    await tester.pumpAndSettle();
    FiamCustomDisplay.instance.displayMessage(
      modal()
        ..displayId = '8'
        ..title = 'Second',
    );
    await tester.pumpAndSettle();

    expect(find.text('Hello'), findsOneWidget);
    expect(find.text('Second'), findsNothing);
    expect(
      calls,
      contains('displayErrorEncountered 8 FiamDisplayError.render'),
    );
    expect(calls, isNot(contains('impressionDetected 8')));

    await tester.tap(find.text('Go'));
    await tester.pumpAndSettle();
    FiamCustomDisplay.instance.displayMessage(
      modal()
        ..displayId = '9'
        ..title = 'Third',
    );
    await tester.pumpAndSettle();
    expect(find.text('Third'), findsOneWidget);
  });
}

/// A bare app, so the tests prove nothing depends on Material.
Widget _app(GlobalKey<NavigatorState> key) => WidgetsApp(
      navigatorKey: key,
      color: const Color(0xFFFFFFFF),
      home: const SizedBox(),
      pageRouteBuilder: <T>(settings, builder) => PageRouteBuilder<T>(
        settings: settings,
        pageBuilder: (context, animation, secondary) => builder(context),
      ),
    );
