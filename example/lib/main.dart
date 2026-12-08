import 'package:fiam_custom_display/fiam_custom_display.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';

final navigatorKey = GlobalKey<NavigatorState>();

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  // Run `flutterfire configure` in this folder first. It adds the Firebase
  // config files this call reads.
  await Firebase.initializeApp();
  await FiamCustomDisplay.instance.initialize(
    navigatorKey: navigatorKey,
    builder: (context, message, controller) {
      // A campaign can pick its own layout with a custom data key.
      if (message.data['layout'] == 'sheet') {
        return _Sheet(message: message, controller: controller);
      }
      return FiamDefaultMessage(message: message, controller: controller);
    },
  );
  runApp(const ExampleApp());
}

class ExampleApp extends StatelessWidget {
  const ExampleApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      navigatorKey: navigatorKey,
      theme: ThemeData(colorSchemeSeed: Colors.deepOrange),
      home: Scaffold(
        appBar: AppBar(title: const Text('fiam_custom_display')),
        body: Center(
          child: FilledButton(
            onPressed: () =>
                FiamCustomDisplay.instance.triggerEvent('example_trigger'),
            child: const Text('Trigger example_trigger'),
          ),
        ),
      ),
    );
  }
}

class _Sheet extends StatelessWidget {
  const _Sheet({required this.message, required this.controller});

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
