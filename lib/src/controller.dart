import 'messages.g.dart';

/// Reports what the user did with one message back to Firebase.
///
/// Call exactly one of [click], [dismiss] or [fail]. Later calls do nothing.
/// Firebase uses these for campaign reports and to decide whether to show the
/// message again.
class FiamMessageController {
  FiamMessageController(this.message, this._host, this._close);

  final FiamMessage message;
  final FiamHostApi _host;
  final void Function() _close;
  bool _impressed = false;
  bool _done = false;

  /// Whether the message has been clicked, dismissed or failed.
  bool get isDone => _done;

  /// Counts the message as seen. The plugin calls this after the first frame.
  void impression() {
    if (_impressed || _done) return;
    _impressed = true;
    _host.impressionDetected(message.displayId);
  }

  /// The user tapped an action. Firebase follows the action URL, if any.
  void click(FiamActionKind action) {
    if (!_finish()) return;
    _host.messageClicked(message.displayId, action);
  }

  /// The user closed the message, or it timed out.
  void dismiss([FiamDismissType type = FiamDismissType.click]) {
    if (!_finish()) return;
    _host.messageDismissed(message.displayId, type);
  }

  /// The message could not be drawn, for example because its image failed.
  void fail(FiamDisplayError error) {
    if (!_finish()) return;
    _host.displayErrorEncountered(message.displayId, error);
  }

  bool _finish() {
    if (_done) return false;
    _done = true;
    _close();
    return true;
  }
}
