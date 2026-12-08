# fiam_custom_display

Draw Firebase In-App Messaging campaigns with your own Flutter widgets on Android and iOS.

[![pub package](https://img.shields.io/pub/v/fiam_custom_display.svg)](https://pub.dev/packages/fiam_custom_display)
[![CI](https://github.com/kuyazee/fiam_custom_display/actions/workflows/ci.yml/badge.svg)](https://github.com/kuyazee/fiam_custom_display/actions/workflows/ci.yml)
[![Licence: MIT](https://img.shields.io/badge/licence-MIT-blue)](LICENSE)

## Why it exists

The official FlutterFire plugin `firebase_in_app_messaging` has no way to change how messages
look. Both native Firebase SDKs support a custom display component, so this plugin registers one
that hands each message to Dart. Campaign targeting, triggers, frequency limits and reports
still come from Firebase.

## Install

```sh
flutter pub add fiam_custom_display
```

## Setup

`fiam_custom_display` replaces `firebase_in_app_messaging`:

- Remove `firebase_in_app_messaging` from `pubspec.yaml`.
- On Android, make sure your app does not depend on
  `com.google.firebase:firebase-inappmessaging-display` anywhere. That SDK registers its own
  display on every activity resume and replaces this plugin's. This plugin depends only on the
  headless `firebase-inappmessaging` SDK.
- Configure Firebase with `flutterfire configure`.
- Call `Firebase.initializeApp()` before `FiamCustomDisplay.instance.initialize(...)`.
- Pass the same `GlobalKey<NavigatorState>` to `initialize(navigatorKey: ...)` and to
  `MaterialApp(navigatorKey: ...)`.

To try a campaign on a device, "Test on device" in the Firebase console needs the app's Firebase
installation ID.

## Quick start

```dart
import 'package:fiam_custom_display/fiam_custom_display.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';

final navigatorKey = GlobalKey<NavigatorState>();

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Firebase.initializeApp();
  await FiamCustomDisplay.instance.initialize(navigatorKey: navigatorKey);
  runApp(MaterialApp(navigatorKey: navigatorKey, home: const Placeholder()));
}
```

Without a builder, `FiamDefaultMessage` draws each type with Material widgets.

## Custom layouts

Pass `builder` to `initialize` with this signature:

```dart
Widget Function(
  BuildContext context,
  FiamMessage message,
  FiamMessageController controller,
)
```

How messages appear:

- Banners show at the top of the screen in an overlay and close by themselves after
  `bannerDuration` (12 seconds by default, set on `initialize`).
- Card, modal and image-only messages open as a dialog route. Pressing the back button or
  tapping outside the dialog counts as a dismiss.

The plugin reports the impression after the first frame of your widget.

Call exactly one method on `controller` (`FiamMessageController`):

- `click(kind)` with `FiamActionKind.primary`, `secondary` or `message`: opens the action URL
  (on iOS the Firebase SDK does it; on Android the plugin does).
- `dismiss([type])` with an optional `FiamDismissType` (defaults to `FiamDismissType.click`;
  others are `swipe`, `auto`, `unknown`).
- `fail(error)` with `FiamDisplayError.render`, `imageFetch`, `imageDisplay` or
  `imageUnsupported`.

Each call closes the message, and later calls do nothing. Firebase uses these for campaign
reports and to decide whether to show the message again.

`FiamActionKind` maps to each layout:

- `primary`: a card's first button, or a modal's only button
- `secondary`: a card's second button
- `message`: tap on a whole banner or image-only message

`FiamMessage` fields:

- `displayId`, `campaignId`, `campaignName`, `isTestMessage`
- `type`: `FiamMessageType.card`, `modal`, `banner`, `imageOnly` or `unsupported`
- `title`, `titleColor`, `body`, `bodyColor`, `backgroundColor` (colours are ARGB ints, use
  `Color(value)`)
- `imageUrl`, `landscapeImageUrl` (card only)
- `primaryAction`, `secondaryAction`, `messageAction`: each a `FiamAction` with `url` and
  `button` (`FiamButton` has `text`, `textColor`, `backgroundColor`)
- `data`: `Map<String, String>` of the key/value pairs set on the campaign in the Firebase
  console

## Using campaign custom data

Read `message.data` in your builder to pick a widget per campaign. Here a campaign with custom
data `layout` = `sheet` picks a different widget:

```dart
await FiamCustomDisplay.instance.initialize(
  navigatorKey: navigatorKey,
  builder: (context, message, controller) {
    if (message.data['layout'] == 'sheet') {
      return MySheet(message: message, controller: controller);
    }
    return FiamDefaultMessage(message: message, controller: controller);
  },
);
```

## Other calls

On `FiamCustomDisplay.instance`:

- `triggerEvent(String eventName)` fires a custom trigger set on a campaign
- `setMessagesSuppressed(bool)` holds messages back (for example during onboarding)
- `setAutomaticDataCollectionEnabled(bool)`
- `dispose()` stops receiving messages

## Platforms and requirements

- Android (`minSdk` 24) and iOS (15 or later; works with Swift Package Manager and CocoaPods).
- Other platforms are not supported.
- Requires Flutter 3.44 or later and Dart 3.12 or later, with `firebase_core` 4 or 5.

## Limits

- The plugin doesn't show messages that arrive before `initialize` runs.
- If `navigatorKey` has no navigator yet when a message arrives, the plugin reports a render
  error.
- On iOS the Firebase SDK cannot clear a display component, so after `dispose()` the plugin
  turns messages away (reports a display error) until `initialize` runs again.
- On iOS the Firebase SDK gives one text colour for cards, so `titleColor` and `bodyColor` are
  the same there.

## Contributing

Issues and pull requests are welcome.

Run the checks before you open a pull request:

```sh
flutter pub get && flutter analyze && flutter test
(cd example && flutter pub get && flutter test)
```

The Pigeon schema is `pigeons/messages.dart`. After changing it, run:

```sh
dart run pigeon --input pigeons/messages.dart
dart format lib
```

## Licence

MIT, copyright kuyazee.
