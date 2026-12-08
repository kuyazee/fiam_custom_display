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

/// Uses [SurveyMessage] for campaigns with the custom data `layout: survey`.
Widget buildMessage(
  BuildContext context,
  FiamMessage message,
  FiamMessageController controller,
) {
  if (message.data['layout'] == 'survey') {
    return SurveyMessage(message: message, controller: controller);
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

/// One sample per common use of in-app messages.
final samples = [
  (
    label: 'Release announcement (card)',
    message: _sample(
      FiamMessageType.card,
      title: 'Now in 15 languages',
      body:
          'You can now use this app in 15 languages. '
          'Change your language in Settings.',
      primary: _button('Choose language'),
      secondary: _button('Not now'),
    ),
  ),
  (
    label: 'Upgrade offer (modal)',
    message: _sample(
      FiamMessageType.modal,
      title: 'Room for busier days',
      body:
          'Your usage is picking up. '
          'Upgrade your plan for higher limits whenever you need them.',
      primary: _button('See plans'),
    ),
  ),
  (
    label: 'Feature education (banner)',
    message: _sample(
      FiamMessageType.banner,
      title: 'Check your device settings',
      body:
          'Battery limits or changed permissions on this phone can mute '
          'alerts. Review your setup now.',
      message: FiamAction(),
    ),
  ),
  (
    label: 'Survey (custom layout from data: layout=survey)',
    message: _sample(
      FiamMessageType.card,
      title: 'What brings you here most?',
      primary: _button('Answer'),
      image: false,
      data: {
        'layout': 'survey',
        'options': 'Work,Personal,Testing,Something else',
        'thanks': 'Thanks. That helps us focus.',
      },
    ),
  ),
  (
    label: 'Seasonal campaign (image only)',
    message: _sample(FiamMessageType.imageOnly, message: FiamAction()),
  ),
  (
    label: 'Feature discovery (modal)',
    message: _sample(
      FiamMessageType.modal,
      title: 'Trigger actions from terminal',
      body:
          'Post updates from your terminal or scripts using the CLI '
          'command and a token.',
      primary: _button('View tokens'),
    ),
  ),
  (
    label: 'Policy notice (banner)',
    message: _sample(
      FiamMessageType.banner,
      title: 'Privacy policy updated',
      body:
          'We updated our privacy policy on how your data is handled. '
          'Read the new terms.',
      message: FiamAction(),
      image: false,
    ),
  ),
];

/// A one-question survey drawn from campaign custom data: `options` is a
/// comma-separated list and `thanks` the line shown after a tap.
class SurveyMessage extends StatefulWidget {
  const SurveyMessage({
    super.key,
    required this.message,
    required this.controller,
  });

  final FiamMessage message;
  final FiamMessageController controller;

  @override
  State<SurveyMessage> createState() => _SurveyMessageState();
}

class _SurveyMessageState extends State<SurveyMessage> {
  bool _answered = false;

  Future<void> _answer() async {
    // Send the answer to your analytics here.
    setState(() => _answered = true);
    await Future<void>.delayed(const Duration(milliseconds: 900));
    widget.controller.click(FiamActionKind.primary);
  }

  @override
  Widget build(BuildContext context) {
    final data = widget.message.data;
    final options = (data['options'] ?? '').split(',');
    final text = Theme.of(context).textTheme;
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Material(
          borderRadius: BorderRadius.circular(24),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(24, 12, 12, 24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Align(
                  alignment: Alignment.topRight,
                  child: IconButton(
                    tooltip: 'Close',
                    onPressed: () => widget.controller.dismiss(),
                    icon: const Icon(Icons.close),
                  ),
                ),
                if (_answered)
                  Text(data['thanks'] ?? '', style: text.titleMedium)
                else ...[
                  Text(widget.message.title ?? '', style: text.titleLarge),
                  const SizedBox(height: 16),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      for (final option in options)
                        ActionChip(label: Text(option), onPressed: _answer),
                    ],
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}
