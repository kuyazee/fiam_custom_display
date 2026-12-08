import 'package:pigeon/pigeon.dart';

@ConfigurePigeon(
  PigeonOptions(
    dartOut: 'lib/src/messages.g.dart',
    kotlinOut:
        'android/src/main/kotlin/com/kuyazee/fiam_custom_display/Messages.g.kt',
    kotlinOptions: KotlinOptions(package: 'com.kuyazee.fiam_custom_display'),
    swiftOut:
        'ios/fiam_custom_display/Sources/fiam_custom_display/Messages.g.swift',
    dartPackageName: 'fiam_custom_display',
  ),
)
/// The four layouts a campaign can pick in the Firebase console.
enum FiamMessageType { card, modal, banner, imageOnly, unsupported }

/// Which action of a message the user tapped.
enum FiamActionKind { primary, secondary, message }

/// How a message went away. Firebase counts these differently in reports.
enum FiamDismissType { swipe, click, auto, unknown }

/// Why a message could not be shown.
enum FiamDisplayError { render, imageFetch, imageDisplay, imageUnsupported }

class FiamButton {
  String? text;

  /// ARGB colour, as `Color(value)` takes it.
  int? textColor;
  int? backgroundColor;
}

class FiamAction {
  String? url;
  FiamButton? button;
}

class FiamMessage {
  /// Local id for this display. Pass it back in every callback.
  late String displayId;
  late String campaignId;
  late String campaignName;
  late bool isTestMessage;
  late FiamMessageType type;
  String? title;
  int? titleColor;
  String? body;
  int? bodyColor;
  int? backgroundColor;
  String? imageUrl;
  String? landscapeImageUrl;

  /// Card: first button. Modal: its only button.
  FiamAction? primaryAction;

  /// Card only.
  FiamAction? secondaryAction;

  /// Banner and image-only: tap on the whole message.
  FiamAction? messageAction;

  /// Key/value pairs set on the campaign in the Firebase console.
  late Map<String, String> data;
}

@HostApi()
abstract class FiamHostApi {
  /// Registers the Flutter display component with the native SDK.
  void attach();
  void detach();
  void triggerEvent(String eventName);
  void setMessagesSuppressed(bool suppressed);
  void setAutomaticDataCollectionEnabled(bool enabled);
  void impressionDetected(String displayId);
  void messageClicked(String displayId, FiamActionKind action);
  void messageDismissed(String displayId, FiamDismissType dismissType);
  void displayErrorEncountered(String displayId, FiamDisplayError error);
}

@FlutterApi()
abstract class FiamFlutterApi {
  void displayMessage(FiamMessage message);
}
