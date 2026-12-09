# fiam_custom_display

Draw Firebase In-App Messaging campaigns with your own Flutter widgets on Android and iOS.

[![pub package](https://img.shields.io/pub/v/fiam_custom_display.svg)](https://pub.dev/packages/fiam_custom_display) [![CI](https://github.com/kuyazee/fiam_custom_display/actions/workflows/ci.yml/badge.svg)](https://github.com/kuyazee/fiam_custom_display/actions/workflows/ci.yml) [![Licence: MIT](https://img.shields.io/badge/licence-MIT-blue)](LICENSE)

The official FlutterFire plugin `firebase_in_app_messaging` has no way to change how messages look. Both native Firebase SDKs allow a custom display component, so this plugin registers one and hands each message to Dart.

## Examples from Crit Alarm

[Crit Alarm](https://critalarm.app) is an alarm app for developers: alerts from CI, servers and scripts ring the phone until acknowledged. It uses `fiam_custom_display` for its in-app messages.

### New release

Crit Alarm shows this once on the first open after updating to 1.1.0.

<table><tr><td width="60%">

```yaml
type: card
title: Crit Alarm in 15 languages
body: >-
  Switch your app language in Settings. Same
  yellow face, fewer things lost in translation.
primary button: Choose language
secondary button: Not now
custom data:
  layout: whats_new   # builder adds the version badge
  version: 1.1.0
  art: languages      # picture drawn in Flutter, no image URL
```

</td><td width="40%"><img src="https://raw.githubusercontent.com/kuyazee/fiam_custom_display/main/screenshots/crit-1-release.png" alt="Crit Alarm new release card" width="260"></td></tr></table>

### Upgrade offer

A free user sees this after acknowledging a third real alarm, and the button opens the in-app plan screen.

<table><tr><td width="60%">

```yaml
type: modal
title: More room for critical topics
body: >-
  Your phone has been busy. Cloud raises the caps
  on critical topics and daily priority pushes.
button: See Cloud
custom data:
  art: cloud
```

</td><td width="40%"><img src="https://raw.githubusercontent.com/kuyazee/fiam_custom_display/main/screenshots/crit-2-upgrade.png" alt="Crit Alarm upgrade offer modal" width="260"></td></tr></table>

### Feature tip

After two weeks with no test alert, this banner appears at the top and closes by itself.

<table><tr><td width="60%">

```yaml
type: banner
title: Will this phone actually ring?
body: >-
  Settings drift when things are quiet. Check what
  could silence your alerts while nothing is on fire.
custom data:
  art: watching
```

</td><td width="40%"><img src="https://raw.githubusercontent.com/kuyazee/fiam_custom_display/main/screenshots/crit-3-check.png" alt="Crit Alarm feature tip banner" width="260"></td></tr></table>

### One-question survey

A week after the first topic, this card asks where alerts start. Tap an answer to see a thank-you before it closes.

<table><tr><td width="60%">

```yaml
type: card
title: Where do most of your alerts start?
custom data:
  layout: survey
  question_id: alert_source
  options: ci,servers,scripts,other
  option_ci: CI
  option_servers: Servers
  option_scripts: Scripts
  option_other: Something else
  thanks: Noted. Crit thanks you.
```

</td><td width="40%"><img src="https://raw.githubusercontent.com/kuyazee/fiam_custom_display/main/screenshots/crit-4-survey.png" alt="Crit Alarm one-question survey card" width="260"></td></tr></table>

### Seasonal campaign

Shown once in December.

<table><tr><td width="60%">

```yaml
type: image only
custom data:
  art: december
  headline: On-call this December?
  cue: Set a fire drill
```

</td><td width="40%"><img src="https://raw.githubusercontent.com/kuyazee/fiam_custom_display/main/screenshots/crit-5-season.png" alt="Crit Alarm seasonal December message" width="260"></td></tr></table>

Firebase still handles targeting, triggers, frequency and reports. The app only draws. Here is Crit Alarm's builder, shortened:

```dart
await FiamCustomDisplay.instance.initialize(
  navigatorKey: navigatorKey,
  builder: (context, message, controller) {
    return switch (message.type) {
      FiamMessageType.banner => CritBanner(message, controller),
      FiamMessageType.card || FiamMessageType.modal
          when message.data['layout'] == 'survey' =>
        CritSurvey(message, controller),
      FiamMessageType.card ||
      FiamMessageType.modal => CritCard(message, controller),
      FiamMessageType.imageOnly => CritImage(message, controller),
      FiamMessageType.unsupported => FiamDefaultMessage(
          message: message,
          controller: controller,
        ),
    };
  },
);
```

Crit Alarm ignores campaign colours and uses its own design tokens, so every message matches the app in light and dark mode. Your builder can read `titleColor`, `backgroundColor` and the button colours instead.

## Install

```sh
flutter pub add fiam_custom_display
```

## Setup

- Replace `firebase_in_app_messaging` in `pubspec.yaml` with `fiam_custom_display`.
- On Android, make sure your app has no dependency on `com.google.firebase:firebase-inappmessaging-display`. That SDK registers its own display on every activity resume and replaces this plugin's. This plugin depends only on the headless `firebase-inappmessaging` SDK.
- Configure Firebase with `flutterfire configure`.
- Call `Firebase.initializeApp()` before `FiamCustomDisplay.instance.initialize(...)`.
- Pass the same `GlobalKey<NavigatorState>` to `initialize(navigatorKey: ...)` and your app widget (`MaterialApp`, `WidgetsApp` or `CupertinoApp`).
- To try a campaign on a device, "Test on device" in the Firebase console needs the app's Firebase installation ID.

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

Without a builder, `FiamDefaultMessage` draws each message type using Flutter widgets only. The `example/` folder has seven samples you can open without a campaign.

## Custom layouts

Pass `builder` (`Widget Function(BuildContext, FiamMessage, FiamMessageController)`) to `initialize`. Banners show at the top in an overlay and close after `bannerDuration` (12 seconds by default). Card, modal and image-only messages open as a dialog route, where pressing back or tapping outside counts as a dismiss. The plugin reports the impression after the first frame.

Call one method on `controller` (later calls do nothing; Firebase uses this for reports and repeat limits):
- `click(kind)` with `FiamActionKind.primary` (card first button or modal button), `secondary` (card second button) or `message` (whole banner or image-only tap). Opens the action URL (Firebase SDK on iOS, this plugin on Android).
- `dismiss([type])` with optional `FiamDismissType` (`click` default, `swipe`, `auto`, `unknown`).
- `fail(error)` with `FiamDisplayError.render`, `imageFetch`, `imageDisplay` or `imageUnsupported`.

`FiamMessage` fields:
- `displayId`, `campaignId`, `campaignName`, `isTestMessage`, `type` (`FiamMessageType.card`, `modal`, `banner`, `imageOnly`, `unsupported`), `data` (`Map<String, String>`), `imageUrl`, `landscapeImageUrl` (card only)
- `title`, `titleColor`, `body`, `bodyColor`, `backgroundColor` (ARGB ints for `Color(value)`), `primaryAction`, `secondaryAction`, `messageAction` (`FiamAction` with `url` and `button`: `FiamButton` has `text`, `textColor`, `backgroundColor`)

## Using campaign custom data

Read `message.data` in your builder to pick a widget per campaign. Here is `buildMessage` from `example/` for the survey layout:

```dart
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
```

## Other calls

On `FiamCustomDisplay.instance`: `triggerEvent(eventName)`, `setMessagesSuppressed(bool)` (for example during onboarding), `setAutomaticDataCollectionEnabled(bool)` and `dispose()`.

## Platforms and requirements

- Android (`minSdk` 24) and iOS (15 or later; works with Swift Package Manager and CocoaPods). Other platforms are not supported.
- Requires Flutter 3.44 or later and Dart 3.12 or later, with `firebase_core` 4 or 5.
- Imports `package:flutter/widgets.dart` only, so it works with `package:flutter/material.dart` and Flutter 3.50 apps that moved to `package:material_ui`.

## Limits

- Messages arriving before `initialize` runs are not shown.
- If `navigatorKey` has no navigator when a message arrives, the plugin reports a render error.
- On iOS the Firebase SDK cannot clear a display component, so after `dispose()` the plugin turns messages away (reports a display error) until `initialize` runs again.
- On iOS the Firebase SDK gives one text colour for cards, so `titleColor` and `bodyColor` are the same there.

## Contributing

Issues and pull requests are welcome. Run the checks before you open a pull request:

```sh
flutter pub get && flutter analyze && flutter test
(cd example && flutter pub get && flutter test)
```

After changing the Pigeon schema in `pigeons/messages.dart`, run:

```sh
dart run pigeon --input pigeons/messages.dart
dart format lib
```

## Licence

MIT, copyright kuyazee.
