# fiam_custom_display

Draw Firebase In-App Messaging campaigns with your own Flutter widgets on Android and iOS.

[![pub package](https://img.shields.io/pub/v/fiam_custom_display.svg)](https://pub.dev/packages/fiam_custom_display) [![CI](https://github.com/kuyazee/fiam_custom_display/actions/workflows/ci.yml/badge.svg)](https://github.com/kuyazee/fiam_custom_display/actions/workflows/ci.yml) [![Licence: MIT](https://img.shields.io/badge/licence-MIT-blue)](LICENSE)

With the official FlutterFire plugin `firebase_in_app_messaging`, you can't customize messages directly with Flutter code. Both native Firebase SDKs allow a custom display component, so this plugin registers one and hands each message to Dart.

## Examples from Crit Alarm

[Crit Alarm](https://critalarm.app) is an alarm app for developers: alerts from CI, servers and scripts ring the phone until acknowledged. It uses `fiam_custom_display` for its in-app messages.

### New release

<p align="center"><img src="screenshots/crit-1-release.png" alt="Crit Alarm new release card" width="220"></p>

```yaml
type: card
title: Crit Alarm in 15 languages
body: >-
  Switch your app language in
  Settings. Same yellow face, fewer
  things lost in translation.
primary button: Choose language
secondary button: Not now
custom data:
  layout: whats_new
  # Drawn in Flutter, no image URL
  art: languages
```

### Upgrade offer

A free user sees this after acknowledging a third real alarm, and the button opens the in-app plan screen.

<p align="center"><img src="screenshots/crit-2-upgrade.png" alt="Crit Alarm upgrade offer modal" width="220"></p>

```yaml
type: modal
title: More room for critical topics
body: >-
  Your phone has been busy. Cloud
  raises the caps on critical topics
  and daily priority pushes.
button: See Cloud
custom data:
  art: cloud
```

### Feature tip

After two weeks with no test alert, this banner appears at the top and closes by itself.

<p align="center"><img src="screenshots/crit-3-check.png" alt="Crit Alarm feature tip banner" width="220"></p>

```yaml
type: banner
title: Will this phone actually ring?
body: >-
  Settings drift when things are
  quiet. Check what could silence
  your alerts while nothing is on
  fire.
custom data:
  art: watching
```

### One-question survey

A week after the first topic, this card asks where alerts start. Tap an answer to see a thank-you before it closes.

<p align="center"><img src="screenshots/crit-4-survey.png" alt="Crit Alarm one-question survey card" width="220"></p>

```yaml
type: card
title: >-
  Where do most of your alerts start?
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

### Seasonal campaign

Shown once in December.

<p align="center"><img src="screenshots/crit-5-season.png" alt="Crit Alarm seasonal December message" width="220"></p>

```yaml
type: image only
custom data:
  art: december
  headline: On-call this December?
  cue: Set a fire drill
```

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

## Showing a message later

Firebase shows a campaign the moment it triggers, even if the user is in the middle of something. Hold messages while they're busy, then let them through when they reach a calm screen like home:

```dart
// Leaving home
FiamCustomDisplay.instance.setMessagesHeld(true);

// Back on home
FiamCustomDisplay.instance.setMessagesHeld(false);
```

- One message is kept. Others that arrive in the meantime go back to Firebase unshown.
- Firebase counts the view only when the message appears.
- A held message is dropped 10 minutes after it arrived, including one still waiting after a release. Change that with `heldMessageTimeout` on `initialize`.
- Releasing is safe from `initState`. The message shows after the current frame, once your navigator is mounted and no other message is open. If you release before the navigator exists, release again once it does.
- `setMessagesSuppressed` works differently: on iOS, Firebase skips messages while suppressed, and they don't come back later. On Android it has no effect.

## Other calls

On `FiamCustomDisplay.instance`: `triggerEvent(eventName)`, `setMessagesSuppressed(bool)` (for example during onboarding), `setAutomaticDataCollectionEnabled(bool)` and `dispose()`.

## Platforms and requirements

- Android (`minSdk` 24, Kotlin 2.0 or later, as Firebase's Android libraries need) and iOS (15 or later; works with Swift Package Manager and CocoaPods). Other platforms are not supported.
- Requires Flutter 3.24 or later and Dart 3.5 or later, with `firebase_core` 4 or 5.
- Imports `package:flutter/widgets.dart` only, so it works with `package:flutter/material.dart` and Flutter 3.50 apps that moved to `package:material_ui`.

## Firebase versions and feature support

- FlutterFire `firebase_core` 4.0.0 to 5.x (checked up to 5.2.0). Your app's own Firebase versions win.
- Android: `firebase-inappmessaging` 22.0.0 to 23.0.0 (Firebase BoM 34.0.0 to 35.2.0).
- iOS: `FirebaseInAppMessaging` 12.0.0 up to, not including, 14.0.0. CocoaPods takes the version `firebase_core` pins.

| Feature | Firebase built-in display | fiam_custom_display | Notes |
| --- | --- | --- | --- |
| Modal, card, banner and image-only messages | ✅ | ✅ | |
| Title, body, images, buttons, action URLs, campaign colours | ✅ | ✅ | iOS gives one text colour for title and body |
| Card landscape image | ✅ | ✅ | |
| Campaign custom data (key/value) | ✅ | ✅ | |
| Draw messages with Flutter widgets | ❌ | ✅ | |
| App launch, foreground and Analytics event triggers | ✅ | ✅ | Analytics triggers need `firebase_analytics`, same as the official plugin |
| `triggerEvent` | ✅ | ✅ | |
| Test-device messages | ✅ | ✅ | Your builder gets `isTestMessage` |
| Impression, click, dismiss and error reports | ✅ | ✅ | Impressions count on the first frame. The built-in display waits 5 s on Android, 3 s on iOS |
| Conversion tracking and frequency limits | ✅ | ✅ | Handled by the Firebase SDK |
| Data collection switch | ✅ | ✅ | |
| Suppress messages | ✅ | ⚠️ | iOS only. No effect on Android |
| Open action URLs and deep links | ✅ | ⚠️ | Android opens links with a plain intent, without Custom Tabs |
| Image loaded before the message shows | ✅ | ⚠️ | iOS only. On Android a failed image closes the message after it opens |
| Impression, click and dismiss listeners for app code | ✅ | ❌ | Native SDK APIs only |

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
