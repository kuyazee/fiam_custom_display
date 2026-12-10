# Feature parity with the official Firebase In-App Messaging stack

This page compares `fiam_custom_display` 0.1.1 (commit `f978e10` on `main`) with the
official stack:

- Android: `com.google.firebase:firebase-inappmessaging` (headless) plus
  `firebase-inappmessaging-display` (built-in UI).
- iOS: `FirebaseInAppMessaging`, which ships its built-in UI in the same module.
- Flutter: `firebase_in_app_messaging` (FlutterFire).

Each answer below comes from the package source (`lib/`,
`android/src/main/kotlin/`, `ios/fiam_custom_display/`) and from the upstream code
listed under [Sources](#sources).

## Versions

| | Floor | Newest checked |
|---|---|---|
| `firebase_core` (pubspec range `>=4.0.0 <6.0.0`) | 4.0.0 | 5.2.0 |
| Android Firebase BoM | 34.0.0 (pinned in `android/build.gradle`, the BoM of `firebase_core` 4.0.0) | 35.2.0 (`firebase_core` 5.2.0) |
| Android `firebase-inappmessaging` | 22.0.0 (BoM 34.0.0) | 23.0.0 (BoM 35.2.0) |
| iOS `FirebaseInAppMessaging`, Swift Package Manager | 12.0.0 (`Package.swift` range `12.0.0..<14.0.0`) | 13.2.0 (`firebase_core` 5.2.0, resolved in `example/`) |
| iOS `FirebaseInAppMessaging`, CocoaPods | unversioned in the podspec, so it follows `firebase_core` | 12.19.3 (`firebase_core` 5.2.0 CocoaPods pin) |

`firebase_core` 4.0.0 pins Firebase iOS 12.0.0 and BoM 34.0.0. `firebase_core` 5.2.0
pins BoM 35.2.0, Firebase iOS 13.2.0 for Swift Package Manager and 12.19.3 for
CocoaPods. The app's own Firebase versions win over the plugin's floor on both
platforms.

The iOS headers and built-in UI were read at firebase-ios-sdk 12.18.0. The Android
API was read from the `firebase-inappmessaging` 23.0.0 AAR and the
`firebase-inappmessaging-display` source on `main`.

## Feature table

Yes, partly or no for this package. "Official" means the native SDK with its built-in
display, which is what `firebase_in_app_messaging` draws by default.

| Feature | Official | This package | Evidence and notes |
|---|---|---|---|
| Modal, card, banner and image-only messages | Yes | Yes | `toPigeon` maps all four types on both platforms. Unknown future types arrive as `FiamMessageType.unsupported`. |
| Title and body text | Yes | Yes | Mapped from `Text.getText()` (Android) and `title`/`bodyText`/`body` (iOS). |
| Portrait image | Yes | Yes | URL only. See [gaps](#gaps-worth-fixing). |
| Card landscape image | Yes | Yes | `landscapeImageUrl`. `FiamDefaultMessage` uses it in landscape and falls back to the portrait image. |
| Title, body and background colours | Yes | Yes | Android parses each hex colour. The iOS SDK exposes one `textColor` per message, so `titleColor == bodyColor` there. The built-in iOS UI has the same limit. |
| Buttons (text, text colour, background colour) | Yes | Yes | Card primary and secondary, modal button. |
| Action URLs | Yes | Yes | Card primary and secondary, modal, banner and image-only. |
| Campaign custom data (key/value) | Yes | Yes | `InAppMessage.getData()` on Android, `appData` on iOS (keys and values turned into strings). |
| Campaign id, name and test flag | Yes | Yes | iOS sends `messageID` as `campaignId`. |
| Draw messages with Flutter widgets | No (native templates) | Yes | The reason the package exists. |
| `app_launch`, `on_foreground` and Analytics event triggers | Yes | Yes | Handled inside the headless SDKs, which this package keeps. Analytics triggers need `firebase_analytics` in the app, as with the official stack. |
| `triggerEvent` | Yes | Yes | `FiamCustomDisplay.triggerEvent` calls the SDK directly. |
| Suppress messages | Yes | Partly | Works on iOS. On Android `setMessagesSuppressed` has no effect. See [gaps](#gaps-worth-fixing). |
| Automatic data collection switch | Yes | Yes | `setAutomaticDataCollectionEnabled(bool)`. The manifest and Info.plist flags are read by the SDKs. No getter, and no way to pass `null` to fall back to the Firebase-wide default (Android has `setAutomaticDataCollectionEnabled(Boolean)`). |
| Test-device messages (Firebase installation ID) | Yes | Yes | The SDK fetches them. `isTestMessage` reaches Dart. `FiamDefaultMessage` does not mark test messages; the built-in iOS UI flashes the close button for them. |
| Impression reports | Yes | Yes, with different timing | Reported after the first frame (`_Impression` post-frame callback). The built-in UI waits until the message has been visible for 5 seconds on Android (`IMPRESSION_THRESHOLD_MILLIS`) and 3 seconds on iOS (`kMinValidImpressionTime`). Short views count here and not in the official stack. |
| Click reports | Yes | Yes | `controller.click(kind)` calls `messageClicked` with the matching action. An action with no URL counts as a dismiss on both platforms, as in the official SDKs (the Android headless SDK does this inside `DisplayCallbacksImpl.messageClicked`). |
| Dismiss reports and types | Yes | Yes | Swipe, click, auto and unknown map to the native enums on both platforms. Tapping outside a dialog reports `click`; the built-in Android UI reports `UNKNOWN_DISMISS_TYPE` for an outside touch. |
| Display error reports | Yes | Yes | Android has four reasons and the package maps all of them. iOS has two codes (`imageDataInvalid`, `unspecifiedError`), and the three image errors all map to `imageDataInvalid`. |
| Conversion tracking | Yes | Yes | Conversions come from Analytics events after a click, which the package reports through the SDK. |
| Campaign frequency and rate limits | Yes | Yes | Enforced by the headless SDKs from the impression and dismiss reports. |
| Opening action URLs and deep links | Yes | Partly | iOS: the SDK follows the URL itself (`FIRIAMActionURLFollower`). Android: the plugin starts `Intent.ACTION_VIEW` from the application context. The built-in Android UI opens http and https links in a Custom Tab when the device supports one. |
| Banner auto-dismiss | Yes | Yes | 12 seconds by default (`bannerDuration`), the iOS built-in value. The built-in Android UI uses 20 seconds. |
| Banner swipe to dismiss | Yes | Yes | `Dismissible` in `FiamDefaultMessage`, reported as `swipe`. |
| One message at a time | Yes | Yes | A message that arrives while another is showing goes back as a render error. The built-in Android UI drops it without a report; the iOS SDK never sends a second one while the first is on screen. |
| Image fetched before the message shows | Yes | Partly | iOS: the SDK downloads the image before calling the display and reports a failure itself. Android: the headless SDK does not, so the message opens, `Image.network` loads, and a failure is reported only after the impression. The built-in Android UI waits for the image and shows nothing if it fails. |
| Messages before `initialize` | Shown | Partly | Android: no display component is registered, so the SDK drops them. iOS: the built-in UI registers itself at Firebase configure time, so a message that triggers before `initialize` is drawn by the native UI. |
| Listener callbacks for app code (impression, click, dismiss, error) | Yes (native APIs) | No | Android `addClickListener` and the other listeners, iOS `InAppMessaging.delegate`. Nothing is exposed to Dart. |
| Read the suppression and data collection state | Yes (native APIs) | No | `areMessagesSuppressed()` and `isAutomaticDataCollectionEnabled()` on Android, the matching properties on iOS. FlutterFire does not expose them either. |
| Trigger type (app open or Analytics event) | iOS only | No | iOS sends `triggerType` on every message. The package drops it. |

## FlutterFire `firebase_in_app_messaging`

Before 0.10.0, the FlutterFire plugin had three calls (`triggerEvent`,
`setMessagesSuppressed`, `setAutomaticDataCollectionEnabled`) and always drew with
the native templates. This package covers all three.

`firebase_in_app_messaging` 0.10.0 (published 2026-10-15) added:

- `setCustomDisplayEnabled(bool)` and an `onMessageDisplay` stream, so an app can draw
  messages in Flutter and report `impress`, `click` and `dismiss` itself.
- `onMessageClicked`, `onMessageImpression`, `onMessageDismissed` and
  `onMessageDisplayError` streams.

How it differs from this package, from the 0.10.2 source:

- It needs Flutter 3.44, Dart 3.12 and `firebase_core` 5.1 or later. This package works
  from Flutter 3.24, Dart 3.5 and `firebase_core` 4.0.
- It keeps `firebase-inappmessaging-display` on Android and re-registers its own
  display component on every activity resume.
- It hands over a stream. Routing, dialogs, banner overlay, timers, one-at-a-time and
  default widgets are left to the app. This package does those.
- It does not open action URLs. This package opens them on Android and the SDK opens
  them on iOS.

The README introduction says the FlutterFire plugin cannot draw messages with Flutter
code. That stopped being true in 0.10.0.

## Gaps worth fixing

Possible follow-ups, most important first. None is fixed in this change.

1. **Android suppression does nothing.** The headless SDK stores the flag in
   `setMessagesSuppressed` and only `areMessagesSuppressed()` reads it.
   `triggerInAppMessage` calls the display component without checking it (bytecode of
   `FirebaseInAppMessaging` in `firebase-inappmessaging` 23.0.0). The built-in Android
   UI checks the flag in its own display callback. Fix: in the Kotlin `show()`, skip or
   hold the message when `fiam.areMessagesSuppressed()` is true. The "hold for later"
   work on `feat/hold-messages` touches the same path.
2. **iOS shows native messages before `initialize`.** The built-in UI ships in the
   `FirebaseInAppMessaging` module and sets itself as the display component when
   Firebase configures. The README's limit "Messages arriving before `initialize`
   runs are not shown" is true only on Android. Fix options: register the Flutter
   component from native code in `register(with:)`, turning messages away until Dart
   attaches, or correct the README.
3. **Impression timing.** Impressions are reported on the first frame. The official
   UIs wait 5 seconds (Android) or 3 seconds (iOS). Reports will show more
   impressions than the native stack would. Fix: an `impressionDelay` option, or a
   default that matches the platform.
4. **Image failures on Android.** The message opens before the image loads, the
   impression goes out, then `fail(imageFetch)` follows. Fix: precache the image in
   Dart before showing the route, and report `imageFetch` without an impression.
5. **iOS downloads each image twice.** The SDK has the bytes in `imageRawData`, but
   only the URL reaches Dart. Fix: pass the bytes over Pigeon, or rely on
   `Image.network` caching and say so.
6. **Busy rejections count as render errors.** On Android the built-in UI drops a
   second message silently. Reporting a render error puts it in campaign error
   counts. The hold-for-later work may replace this.
7. **No Custom Tabs on Android.** http and https action URLs open in the default
   browser app. The built-in UI uses a Custom Tab when available.
8. **No listener API.** Apps that log their own analytics cannot see impressions,
   clicks or dismisses outside the builder. A stream on `FiamCustomDisplay` would
   cover it.
9. **No getters** for the suppression and data collection state, and no `null`
   form of `setAutomaticDataCollectionEnabled`.
10. **iOS `triggerType` dropped.** Small addition to `FiamMessage` if anyone needs it.

## Sources

- firebase-ios-sdk 12.18.0:
  `FirebaseInAppMessaging/Sources/Public/FirebaseInAppMessaging/FIRInAppMessaging.h`,
  `FIRInAppMessagingRendering.h`, `Sources/Flows/FIRIAMDisplayExecutor.m`,
  `Sources/DefaultUI/FIRIAMDefaultDisplayImpl.m`,
  `Sources/DefaultUI/FIRIAMBaseRenderingViewController.m`,
  `Sources/DefaultUI/Banner/FIRIAMBannerViewController.m`, `Package.swift`.
- firebase-android-sdk `main`:
  `firebase-inappmessaging-display/src/main/java/com/google/firebase/inappmessaging/display/FirebaseInAppMessagingDisplay.java`.
- `com.google.firebase:firebase-inappmessaging` 23.0.0 AAR (`javap` of
  `FirebaseInAppMessaging`, `internal.DisplayCallbacksImpl` and the `model` classes).
- `firebase_core` 4.0.0, 5.1.0 and 5.2.0 from pub.dev: `ios/firebase_sdk_version.rb`,
  `ios/firebase_core/Package.swift`, `android/gradle.properties`.
- `firebase_in_app_messaging` 0.10.2 from pub.dev: `lib/firebase_in_app_messaging.dart`,
  `CHANGELOG.md`, `android/build.gradle`, the Android and iOS plugin sources.
