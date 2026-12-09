## 0.1.0

- Registers a Flutter display component with the headless Firebase In-App Messaging SDK on Android and iOS.
- Sends card, modal, banner and image-only messages to Dart with their text, colours, images, actions and custom data.
- Reports impressions, clicks, dismisses and display errors back to Firebase.
- Shows one message at a time. A message that arrives while another is on screen goes back to Firebase as a render error.
- Adds `FiamDefaultMessage`, a Material layout for each message type.
- Adds `triggerEvent`, `setMessagesSuppressed` and `setAutomaticDataCollectionEnabled`.
