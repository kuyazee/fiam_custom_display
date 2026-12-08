import 'package:fiam_custom_display/fiam_custom_display.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:material_ui/material_ui.dart';

final navigatorKey = GlobalKey<NavigatorState>();

/// Null when Firebase started, otherwise why it did not.
String? firebaseError;

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  try {
    // Reads the config files that `flutterfire configure` adds.
    await Firebase.initializeApp();
    await FiamCustomDisplay.instance.initialize(
      navigatorKey: navigatorKey,
      builder: buildMessage,
    );
  } catch (e) {
    firebaseError = '$e';
  }
  runApp(const ExampleApp());
}

/// Uses [SheetMessage] for campaigns with the custom data `layout: sheet`.
Widget buildMessage(
  BuildContext context,
  FiamMessage message,
  FiamMessageController controller,
) {
  if (message.data['layout'] == 'sheet') {
    return SheetMessage(message: message, controller: controller);
  }
  return FiamDefaultMessage(message: message, controller: controller);
}

class ExampleApp extends StatelessWidget {
  const ExampleApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      navigatorKey: navigatorKey,
      theme: ThemeData(colorSchemeSeed: Colors.deepOrange),
      home: const HomePage(),
    );
  }
}

class HomePage extends StatelessWidget {
  const HomePage({super.key});

  @override
  Widget build(BuildContext context) {
    final error = firebaseError;
    return Scaffold(
      appBar: AppBar(title: const Text('fiam_custom_display')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Text(
            'Firebase campaign',
            style: Theme.of(context).textTheme.titleMedium,
          ),
          const SizedBox(height: 8),
          if (error != null)
            Text('Firebase is not set up. Run flutterfire configure.\n$error')
          else ...[
            FilledButton(
              onPressed: () =>
                  FiamCustomDisplay.instance.triggerEvent('example_trigger'),
              child: const Text('Trigger example_trigger'),
            ),
            const SizedBox(height: 24),
            Text('Samples', style: Theme.of(context).textTheme.titleMedium),
            const SizedBox(height: 8),
            // Shown the same way a campaign would be. Firebase ignores the
            // callbacks because it did not send these display ids.
            for (final sample in samples)
              ListTile(
                title: Text(sample.label),
                trailing: const Icon(Icons.play_arrow),
                onTap: () =>
                    FiamCustomDisplay.instance.displayMessage(sample.message),
              ),
          ],
        ],
      ),
    );
  }
}

const _image = 'https://picsum.photos/seed/fiam/800/500';
var _nextId = 0;

FiamMessage _sample(
  FiamMessageType type, {
  String? title,
  String? body,
  FiamAction? primary,
  FiamAction? secondary,
  FiamAction? message,
  bool image = true,
  Map<String, String> data = const {},
}) => FiamMessage(
  displayId: 'sample-${_nextId++}',
  campaignId: 'sample',
  campaignName: 'Sample',
  isTestMessage: true,
  type: type,
  title: title,
  body: body,
  imageUrl: image ? _image : null,
  primaryAction: primary,
  secondaryAction: secondary,
  messageAction: message,
  data: data,
);

FiamAction _button(String text) => FiamAction(button: FiamButton(text: text));

final samples = [
  (
    label: 'Card',
    message: _sample(
      FiamMessageType.card,
      title: 'Your weekly summary is ready',
      body: 'See what changed since last Monday.',
      primary: _button('Open'),
      secondary: _button('Later'),
    ),
  ),
  (
    label: 'Modal',
    message: _sample(
      FiamMessageType.modal,
      title: 'New: dark mode',
      body: 'Switch it on in Settings.',
      primary: _button('Try it'),
    ),
  ),
  (
    label: 'Banner',
    message: _sample(
      FiamMessageType.banner,
      title: 'Back online',
      body: 'Your changes are synced.',
      message: FiamAction(),
      image: false,
    ),
  ),
  (
    label: 'Image only',
    message: _sample(FiamMessageType.imageOnly, message: FiamAction()),
  ),
  (
    label: 'Custom sheet (data layout: sheet)',
    message: _sample(
      FiamMessageType.modal,
      title: 'Invite a friend',
      body: 'You both get a month free.',
      primary: _button('Invite'),
      image: false,
      data: {'layout': 'sheet'},
    ),
  ),
];

/// A bottom sheet layout picked by campaign custom data.
class SheetMessage extends StatelessWidget {
  const SheetMessage({
    super.key,
    required this.message,
    required this.controller,
  });

  final FiamMessage message;
  final FiamMessageController controller;

  @override
  Widget build(BuildContext context) {
    return Align(
      alignment: Alignment.bottomCenter,
      child: Material(
        borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
        child: SafeArea(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  message.title ?? '',
                  style: Theme.of(context).textTheme.headlineSmall,
                ),
                const SizedBox(height: 8),
                Text(message.body ?? ''),
                const SizedBox(height: 16),
                FilledButton(
                  onPressed: () => controller.click(FiamActionKind.primary),
                  child: Text(message.primaryAction?.button?.text ?? 'OK'),
                ),
                TextButton(
                  onPressed: () => controller.dismiss(),
                  child: const Text('Not now'),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
