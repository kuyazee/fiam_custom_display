import 'dart:async';

import 'package:flutter/widgets.dart';

import 'controller.dart';
import 'default_message.dart';
import 'messages.g.dart';

/// Builds the widget for one message. Report the outcome through [controller].
typedef FiamMessageBuilder =
    Widget Function(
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
/// error, so Firebase can offer it again later.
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

  /// Starts receiving messages. Call after `Firebase.initializeApp`.
  ///
  /// [navigatorKey] must be the key given to your `MaterialApp` or `Navigator`.
  /// Leave [builder] out to use [FiamDefaultMessage]. [barrierLabel] is read
  /// by screen readers for the area behind a dialog.
  Future<void> initialize({
    required GlobalKey<NavigatorState> navigatorKey,
    FiamMessageBuilder? builder,
    Duration bannerDuration = const Duration(seconds: 12),
    String barrierLabel = 'Dismiss',
  }) async {
    _navigatorKey = navigatorKey;
    _builder = builder ?? FiamDefaultMessage.builder;
    _bannerDuration = bannerDuration;
    _barrierLabel = barrierLabel;
    FiamFlutterApi.setUp(this);
    await _host.attach();
  }

  /// Stops receiving messages.
  Future<void> dispose() async {
    FiamFlutterApi.setUp(null);
    await _host.detach();
  }

  /// Fires a custom trigger set up on a campaign in the Firebase console.
  Future<void> triggerEvent(String eventName) => _host.triggerEvent(eventName);

  /// Holds messages back while true, for example during onboarding.
  Future<void> setMessagesSuppressed(bool suppressed) =>
      _host.setMessagesSuppressed(suppressed);

  Future<void> setAutomaticDataCollectionEnabled(bool enabled) =>
      _host.setAutomaticDataCollectionEnabled(enabled);

  @override
  void displayMessage(FiamMessage message) {
    final navigator = _navigatorKey?.currentState;
    final busy = _current != null && !_current!.isDone;
    if (navigator == null || busy) {
      _host.displayErrorEncountered(message.displayId, FiamDisplayError.render);
      return;
    }
    if (message.type == FiamMessageType.banner) {
      _showBanner(navigator, message);
    } else {
      _showDialog(navigator, message);
    }
  }

  void _showBanner(NavigatorState navigator, FiamMessage message) {
    late final OverlayEntry entry;
    Timer? timer;
    final controller = FiamMessageController(message, _host, () {
      timer?.cancel();
      entry.remove();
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
