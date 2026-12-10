## Unreleased

- Adds `setMessagesHeld`, which keeps one message back and shows it when released, for example when the user returns to the home screen. A held message goes back to Firebase after `heldMessageTimeout` (10 minutes by default).

## 0.1.1

- Corrects the README's description of the official `firebase_in_app_messaging` plugin.

## 0.1.0

- Registers a Flutter display component with the headless Firebase In-App Messaging SDK on Android and iOS.
- Sends card, modal, banner and image-only messages to Dart with their text, colours, images, actions and custom data.
- Reports impressions, clicks, dismisses and display errors back to Firebase.
- Shows one message at a time. A message that arrives while another is on screen goes back to Firebase as a render error.
- Adds `FiamDefaultMessage`, a default layout for each message type built from `package:flutter/widgets.dart`.
- Adds `triggerEvent`, `setMessagesSuppressed` and `setAutomaticDataCollectionEnabled`.
