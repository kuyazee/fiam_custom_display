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
      'detach',
      'setMessagesSuppressed',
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

  testWidgets('initializing again reattaches and displays a message once', (
    tester,
  ) async {
    final key = GlobalKey<NavigatorState>();
    await tester.pumpWidget(_app(key));
    final display = FiamCustomDisplay.instance;
    await display.initialize(navigatorKey: key);
    await display.initialize(navigatorKey: key);
    display.displayMessage(modal());
    await tester.pumpAndSettle();

    expect(find.text('Hello'), findsOneWidget);
    expect(calls, ['attach', 'attach', 'impressionDetected 7']);
    key.currentState!.pop();
    await tester.pumpAndSettle();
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
    key.currentState!.pop();
    await tester.pumpAndSettle();
  });
  group('held messages', () {
    tearDown(() async {
      await FiamCustomDisplay.instance.dispose();
    });

    testWidgets('dispose turns holding off', (tester) async {
      final key = GlobalKey<NavigatorState>();
      await tester.pumpWidget(_app(key));
      await FiamCustomDisplay.instance.initialize(navigatorKey: key);
      FiamCustomDisplay.instance.setMessagesHeld(true);
      await FiamCustomDisplay.instance.dispose();
      await FiamCustomDisplay.instance.initialize(navigatorKey: key);

      FiamCustomDisplay.instance.displayMessage(modal());
      await tester.pumpAndSettle();
      expect(find.text('Hello'), findsOneWidget);
      key.currentState!.pop();
      await tester.pumpAndSettle();
    });

    testWidgets('released from initState of a pushed screen, it shows', (
      tester,
    ) async {
      final key = GlobalKey<NavigatorState>();
      await tester.pumpWidget(_app(key));
      await FiamCustomDisplay.instance.initialize(navigatorKey: key);

      FiamCustomDisplay.instance.setMessagesHeld(true);
      FiamCustomDisplay.instance.displayMessage(modal());
      key.currentState!.push(PageRouteBuilder<void>(
        pageBuilder: (context, animation, secondary) => const _ReleaseOnInit(),
      ));
      await tester.pumpAndSettle();

      expect(tester.takeException(), isNull);
      expect(find.text('Hello'), findsOneWidget);
      expect(calls, ['attach', 'impressionDetected 7']);
      await tester.tap(find.text('Go'));
      await tester.pumpAndSettle();
    });

    testWidgets('a released message goes before a newer one', (tester) async {
      final key = GlobalKey<NavigatorState>();
      await FiamCustomDisplay.instance.initialize(navigatorKey: key);

      FiamCustomDisplay.instance.setMessagesHeld(true);
      FiamCustomDisplay.instance.displayMessage(modal());
      FiamCustomDisplay.instance.setMessagesHeld(false);
      await tester.pumpWidget(_app(key));

      FiamCustomDisplay.instance.displayMessage(
        modal()
          ..displayId = '8'
          ..title = 'Second',
      );
      await tester.pumpAndSettle();

      expect(find.text('Hello'), findsOneWidget);
      expect(find.text('Second'), findsNothing);
      expect(
          calls, contains('displayErrorEncountered 8 FiamDisplayError.render'));
      expect(calls, contains('impressionDetected 7'));
      await tester.tap(find.text('Go'));
      await tester.pumpAndSettle();
    });

    testWidgets('the timeout does nothing once the message is shown', (
      tester,
    ) async {
      final key = GlobalKey<NavigatorState>();
      await tester.pumpWidget(_app(key));
      await FiamCustomDisplay.instance.initialize(
        navigatorKey: key,
        heldMessageTimeout: const Duration(minutes: 1),
      );

      FiamCustomDisplay.instance.setMessagesHeld(true);
      FiamCustomDisplay.instance.displayMessage(modal());
      FiamCustomDisplay.instance.setMessagesHeld(false);
      await tester.pumpAndSettle();
      await tester.pump(const Duration(seconds: 61));

      expect(find.text('Hello'), findsOneWidget);
      expect(calls, ['attach', 'impressionDetected 7']);
      await tester.tap(find.text('Go'));
      await tester.pumpAndSettle();
    });

    testWidgets('closing a dialog with back shows the released message', (
      tester,
    ) async {
      final key = GlobalKey<NavigatorState>();
      await tester.pumpWidget(_app(key));
      await FiamCustomDisplay.instance.initialize(navigatorKey: key);

      FiamCustomDisplay.instance.displayMessage(modal());
      await tester.pumpAndSettle();
      FiamCustomDisplay.instance.setMessagesHeld(true);
      FiamCustomDisplay.instance.displayMessage(
        modal()
          ..displayId = '8'
          ..title = 'Second',
      );
      FiamCustomDisplay.instance.setMessagesHeld(false);
      key.currentState!.pop();
      await tester.pumpAndSettle();

      expect(find.text('Hello'), findsNothing);
      expect(find.text('Second'), findsOneWidget);
      expect(calls, contains('messageDismissed 7 FiamDismissType.click'));
      expect(calls, contains('impressionDetected 8'));
      key.currentState!.pop();
      await tester.pumpAndSettle();
    });

    testWidgets('a held banner shows on release and closes by itself', (
      tester,
    ) async {
      final key = GlobalKey<NavigatorState>();
      await tester.pumpWidget(_app(key));
      await FiamCustomDisplay.instance.initialize(navigatorKey: key);

      FiamCustomDisplay.instance.setMessagesHeld(true);
      FiamCustomDisplay.instance.displayMessage(
        modal()
          ..type = FiamMessageType.banner
          ..title = 'Banner',
      );
      await tester.pump();
      expect(find.text('Banner'), findsNothing);

      FiamCustomDisplay.instance.setMessagesHeld(false);
      await tester.pump();
      await tester.pump();
      expect(find.text('Banner'), findsOneWidget);

      await tester.pump(const Duration(seconds: 13));
      await tester.pumpAndSettle();
      expect(find.text('Banner'), findsNothing);
      expect(calls.last, 'messageDismissed 7 FiamDismissType.auto');
    });

    testWidgets('suppression does not release or discard a held message', (
      tester,
    ) async {
      final key = GlobalKey<NavigatorState>();
      await tester.pumpWidget(_app(key));
      final display = FiamCustomDisplay.instance;
      await display.initialize(navigatorKey: key);
      display.setMessagesHeld(true);
      display.displayMessage(modal());

      await display.setMessagesSuppressed(true);
      await display.setMessagesSuppressed(false);
      await tester.pumpAndSettle();
      expect(find.text('Hello'), findsNothing);
      expect(calls, [
        'attach',
        'setMessagesSuppressed true',
        'setMessagesSuppressed false',
      ]);

      display.setMessagesHeld(false);
      await tester.pumpAndSettle();
      expect(find.text('Hello'), findsOneWidget);
      expect(calls.last, 'impressionDetected 7');
      key.currentState!.pop();
      await tester.pumpAndSettle();
    });

    testWidgets('waits while held and shows on release', (tester) async {
      final key = GlobalKey<NavigatorState>();
      await tester.pumpWidget(_app(key));
      await FiamCustomDisplay.instance.initialize(navigatorKey: key);

      FiamCustomDisplay.instance.setMessagesHeld(true);
      FiamCustomDisplay.instance.displayMessage(modal());
      await tester.pumpAndSettle();
      expect(find.text('Hello'), findsNothing);
      expect(calls, ['attach']);

      FiamCustomDisplay.instance.setMessagesHeld(false);
      await tester.pumpAndSettle();
      expect(find.text('Hello'), findsOneWidget);
      expect(calls, ['attach', 'impressionDetected 7']);

      await tester.tap(find.text('Go'));
      await tester.pumpAndSettle();
      expect(calls.last, 'messageClicked 7 FiamActionKind.primary');
    });

    testWidgets('keeps the first held message and turns the next away', (
      tester,
    ) async {
      final key = GlobalKey<NavigatorState>();
      await tester.pumpWidget(_app(key));
      await FiamCustomDisplay.instance.initialize(navigatorKey: key);

      FiamCustomDisplay.instance.setMessagesHeld(true);
      FiamCustomDisplay.instance.displayMessage(modal());
      FiamCustomDisplay.instance.displayMessage(
        modal()
          ..displayId = '8'
          ..title = 'Second',
      );
      await tester.pumpAndSettle();
      expect(calls,
          ['attach', 'displayErrorEncountered 8 FiamDisplayError.render']);

      FiamCustomDisplay.instance.setMessagesHeld(false);
      await tester.pumpAndSettle();
      expect(find.text('Hello'), findsOneWidget);
      expect(find.text('Second'), findsNothing);
      key.currentState!.pop();
      await tester.pumpAndSettle();
    });

    testWidgets('a held message runs out after the timeout', (tester) async {
      final key = GlobalKey<NavigatorState>();
      await tester.pumpWidget(_app(key));
      await FiamCustomDisplay.instance.initialize(
        navigatorKey: key,
        heldMessageTimeout: const Duration(minutes: 1),
      );

      FiamCustomDisplay.instance.setMessagesHeld(true);
      FiamCustomDisplay.instance.displayMessage(modal());
      await tester.pump(const Duration(seconds: 61));
      expect(calls.last, 'displayErrorEncountered 7 FiamDisplayError.render');

      FiamCustomDisplay.instance.setMessagesHeld(false);
      await tester.pumpAndSettle();
      expect(find.text('Hello'), findsNothing);
      expect(calls, isNot(contains('impressionDetected 7')));
    });

    testWidgets('released while another message is open, it shows next', (
      tester,
    ) async {
      final key = GlobalKey<NavigatorState>();
      await tester.pumpWidget(_app(key));
      await FiamCustomDisplay.instance.initialize(navigatorKey: key);

      FiamCustomDisplay.instance.displayMessage(modal());
      await tester.pumpAndSettle();
      FiamCustomDisplay.instance.setMessagesHeld(true);
      FiamCustomDisplay.instance.displayMessage(
        modal()
          ..displayId = '8'
          ..title = 'Second',
      );
      FiamCustomDisplay.instance.setMessagesHeld(false);
      await tester.pumpAndSettle();
      expect(find.text('Hello'), findsOneWidget);
      expect(find.text('Second'), findsNothing);
      expect(calls,
          isNot(contains('displayErrorEncountered 8 FiamDisplayError.render')));

      await tester.tap(find.text('Go'));
      await tester.pumpAndSettle();
      expect(find.text('Second'), findsOneWidget);
      expect(calls, contains('impressionDetected 8'));
      key.currentState!.pop();
      await tester.pumpAndSettle();
    });

    testWidgets('released with no navigator, it stays held', (tester) async {
      final key = GlobalKey<NavigatorState>();
      await FiamCustomDisplay.instance.initialize(navigatorKey: key);

      FiamCustomDisplay.instance.setMessagesHeld(true);
      FiamCustomDisplay.instance.displayMessage(modal());
      FiamCustomDisplay.instance.setMessagesHeld(false);
      expect(calls, ['attach']);

      await tester.pumpWidget(_app(key));
      FiamCustomDisplay.instance.setMessagesHeld(false);
      await tester.pumpAndSettle();
      expect(find.text('Hello'), findsOneWidget);
      key.currentState!.pop();
      await tester.pumpAndSettle();
    });

    testWidgets('dispose hands a held message back first', (tester) async {
      final key = GlobalKey<NavigatorState>();
      await tester.pumpWidget(_app(key));
      await FiamCustomDisplay.instance.initialize(navigatorKey: key);

      FiamCustomDisplay.instance.setMessagesHeld(true);
      FiamCustomDisplay.instance.displayMessage(modal());
      await FiamCustomDisplay.instance.dispose();
      expect(calls, [
        'attach',
        'displayErrorEncountered 7 FiamDisplayError.render',
        'detach',
      ]);
    });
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

/// A screen that releases held messages as it is built, like a home screen.
class _ReleaseOnInit extends StatefulWidget {
  const _ReleaseOnInit();

  @override
  State<_ReleaseOnInit> createState() => _ReleaseOnInitState();
}

class _ReleaseOnInitState extends State<_ReleaseOnInit> {
  @override
  void initState() {
    super.initState();
    FiamCustomDisplay.instance.setMessagesHeld(false);
  }

  @override
  Widget build(BuildContext context) => const SizedBox();
}
