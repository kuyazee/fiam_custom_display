import 'dart:async';

import 'package:flutter/widgets.dart';

import 'controller.dart';
import 'default_message.dart';
import 'messages.g.dart';

/// Builds the widget for one message. Report the outcome through [controller].
typedef FiamMessageBuilder = Widget Function(
  BuildContext context,
  FiamMessage message,
  FiamMessageController controller,
);

/// Replaces the native Firebase In-App Messaging UI with Flutter widgets.
///
/// Banners show at the top of the screen in an overlay and close by themselves
/// after [bannerDuration]. Every other type opens as a dialog route.
///
/// Only one message is on screen at a time. A message that arrives while
/// another is showing is not drawn: it goes back to Firebase as a render
/// error. Firebase treats that message as used.
///
/// Call [setMessagesHeld] to keep a message back while the user is busy and
/// show it later, for example when they return to the home screen.
///
/// Only `package:flutter/widgets.dart` is used, so it works under a
/// `MaterialApp` from either `package:flutter/material.dart` or
/// `package:material_ui`, a `CupertinoApp`, or a plain `WidgetsApp`.
class FiamCustomDisplay implements FiamFlutterApi {
  FiamCustomDisplay._();

  static final FiamCustomDisplay instance = FiamCustomDisplay._();

  final FiamHostApi _host = FiamHostApi();
  GlobalKey<NavigatorState>? _navigatorKey;
  FiamMessageBuilder _builder = FiamDefaultMessage.builder;
  Duration _bannerDuration = const Duration(seconds: 12);
  String _barrierLabel = 'Dismiss';
  FiamMessageController? _current;
  Duration _heldMessageTimeout = const Duration(minutes: 10);
  bool _held = false;
  FiamMessage? _heldMessage;
  Timer? _heldTimer;

  /// Starts receiving messages. Call after `Firebase.initializeApp`.
  ///
  /// [navigatorKey] must be the key given to your `MaterialApp` or `Navigator`.
  /// Leave [builder] out to use [FiamDefaultMessage]. [barrierLabel] is read
  /// by screen readers for the area behind a dialog. A message kept back by
  /// [setMessagesHeld] goes back to Firebase after [heldMessageTimeout].
  Future<void> initialize({
    required GlobalKey<NavigatorState> navigatorKey,
    FiamMessageBuilder? builder,
    Duration bannerDuration = const Duration(seconds: 12),
    String barrierLabel = 'Dismiss',
    Duration heldMessageTimeout = const Duration(minutes: 10),
  }) async {
    _navigatorKey = navigatorKey;
    _builder = builder ?? FiamDefaultMessage.builder;
    _bannerDuration = bannerDuration;
    _barrierLabel = barrierLabel;
    _heldMessageTimeout = heldMessageTimeout;
    FiamFlutterApi.setUp(this);
    await _host.attach();
  }

  /// Stops receiving messages. A held message goes back to Firebase first.
  Future<void> dispose() async {
    _held = false;
    _dropHeld();
    FiamFlutterApi.setUp(null);
    await _host.detach();
  }

  /// Fires a custom trigger set up on a campaign in the Firebase console.
  Future<void> triggerEvent(String eventName) => _host.triggerEvent(eventName);

  /// Holds messages back while true, for example during onboarding.
  ///
  /// Firebase skips a message that triggers while suppressed. To show it later
  /// instead, use [setMessagesHeld].
  Future<void> setMessagesSuppressed(bool suppressed) =>
      _host.setMessagesSuppressed(suppressed);

  /// Keeps the next message back while true and shows it once this is set to
  /// false, for example when the user lands on the home screen.
  ///
  /// One message is kept. Firebase sends no other message while it waits on
  /// iOS, and later ones go back to Firebase as render errors on Android.
  /// Firebase counts the impression only when the message appears. After the
  /// `heldMessageTimeout` given to [initialize], the message goes back to
  /// Firebase as a render error and is not shown.
  ///
  /// Setting false shows the message when a navigator is ready and no other
  /// message is open. Otherwise it waits for the open message to close or for
  /// the next call with false.
  void setMessagesHeld(bool held) {
    _held = held;
    if (!held) _showHeld();
  }

  Future<void> setAutomaticDataCollectionEnabled(bool enabled) =>
      _host.setAutomaticDataCollectionEnabled(enabled);

  @override
  void displayMessage(FiamMessage message) {
    if (_held && _heldMessage == null) {
      _heldMessage = message;
      _heldTimer = Timer(_heldMessageTimeout, _dropHeld);
      return;
    }
    if (_held || !_show(message)) {
      _host.displayErrorEncountered(message.displayId, FiamDisplayError.render);
    }
  }

  /// Draws [message] and returns true, or returns false when there is no
  /// navigator or another message is open.
  bool _show(FiamMessage message) {
    final navigator = _navigatorKey?.currentState;
    final busy = _current != null && !_current!.isDone;
    if (navigator == null || busy) return false;
    if (message.type == FiamMessageType.banner) {
      _showBanner(navigator, message);
    } else {
      _showDialog(navigator, message);
    }
    return true;
  }

  void _showHeld() {
    final message = _heldMessage;
    if (_held || message == null || !_show(message)) return;
    _heldMessage = null;
    _heldTimer?.cancel();
  }

  /// Hands the held message back to Firebase without showing it.
  void _dropHeld() {
    final message = _heldMessage;
    _heldMessage = null;
    _heldTimer?.cancel();
    if (message != null) {
      _host.displayErrorEncountered(message.displayId, FiamDisplayError.render);
    }
  }

  /// Shows the held message after the open one closes.
  void _closed() => scheduleMicrotask(_showHeld);

  void _showBanner(NavigatorState navigator, FiamMessage message) {
    late final OverlayEntry entry;
    Timer? timer;
    final controller = FiamMessageController(message, _host, () {
      timer?.cancel();
      entry.remove();
      _closed();
    });
    _current = controller;
    entry = OverlayEntry(
      builder: (context) => _Impression(
        controller: controller,
        child: _builder(context, message, controller),
      ),
    );
    navigator.overlay!.insert(entry);
    timer = Timer(
      _bannerDuration,
      () => controller.dismiss(FiamDismissType.auto),
    );
  }

  void _showDialog(NavigatorState navigator, FiamMessage message) {
    var open = true;
    final controller = FiamMessageController(message, _host, () {
      if (open) navigator.pop();
      _closed();
    });
    _current = controller;
    showGeneralDialog<void>(
      context: navigator.context,
      barrierDismissible: true,
      barrierLabel: _barrierLabel,
      barrierColor: const Color(0x8A000000),
      transitionBuilder: (context, animation, secondary, child) =>
          FadeTransition(opacity: animation, child: child),
      pageBuilder: (context, animation, secondary) => _Impression(
        controller: controller,
        child: _builder(context, message, controller),
      ),
    ).whenComplete(() {
      open = false;
      // Closed by the barrier or the back button.
      controller.dismiss(FiamDismissType.click);
    });
  }
}

/// Reports the impression once the message has been drawn.
class _Impression extends StatefulWidget {
  const _Impression({required this.controller, required this.child});

  final FiamMessageController controller;
  final Widget child;

  @override
  State<_Impression> createState() => _ImpressionState();
}

class _ImpressionState extends State<_Impression> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback(
      (_) => widget.controller.impression(),
    );
  }

  @override
  Widget build(BuildContext context) => widget.child;
}
