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
/// error.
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
  Duration _heldFor = Duration.zero;
  final Stopwatch _heldClock = Stopwatch();
  bool _showHeldScheduled = false;

  /// Starts receiving messages. Call after `Firebase.initializeApp`.
  ///
  /// On iOS, configure the default Firebase app and any named apps before
  /// calling [initialize]. Each configuration can restore Firebase's own UI.
  /// If you configure another app later in Dart, call [initialize] again
  /// with the same options as soon as that configuration finishes.
  ///
  /// To decline early messages, call `FiamCustomDisplayPlugin.prepareForFlutter()`
  /// on the main thread in Swift immediately after each native configuration.
  /// It replaces the native display with the attached Flutter display, or
  /// reports early messages as display errors until Dart attaches. Firebase
  /// can remove those messages from its cache. Skip this hook if you need
  /// another native display. It returns false without a default app.
  ///
  /// Firebase can show its own UI between each configuration and a successful
  /// hook or attachment. Plugin registration alone cannot cover that gap.
  ///
  /// [navigatorKey] must be the key given to your `MaterialApp` or `Navigator`.
  /// Leave [builder] out to use [FiamDefaultMessage]. [barrierLabel] is read
  /// by screen readers for the area behind a dialog. A message kept back by
  /// [setMessagesHeld] goes back to Firebase after [heldMessageTimeout]. A
  /// new timeout applies to messages that arrive after this call.
  Future<void> initialize({
    required GlobalKey<NavigatorState> navigatorKey,
    FiamMessageBuilder? builder,
    Duration bannerDuration = const Duration(seconds: 12),
    String barrierLabel = 'Dismiss',
    Duration heldMessageTimeout = const Duration(minutes: 10),
  }) async {
    assert(heldMessageTimeout > Duration.zero);
    _navigatorKey = navigatorKey;
    _builder = builder ?? FiamDefaultMessage.builder;
    _bannerDuration = bannerDuration;
    _barrierLabel = barrierLabel;
    _heldMessageTimeout = heldMessageTimeout;
    FiamFlutterApi.setUp(this);
    await _host.attach();
  }

  /// Stops receiving messages. A held message goes back to Firebase first,
  /// and holding is turned off.
  Future<void> dispose() async {
    _held = false;
    _dropHeld();
    FiamFlutterApi.setUp(null);
    await _host.detach();
  }

  /// Fires a custom trigger set up on a campaign in the Firebase console.
  Future<void> triggerEvent(String eventName) => _host.triggerEvent(eventName);

  /// Skips new messages while true, for example during onboarding.
  ///
  /// Suppression cannot recall a message already sent to Dart, close an open
  /// message or discard one held by [setMessagesHeld]. Turning suppression
  /// off does not replay skipped messages.
  /// To show a message later instead, use [setMessagesHeld].
  Future<void> setMessagesSuppressed(bool suppressed) =>
      _host.setMessagesSuppressed(suppressed);

  /// Keeps the next message back while true and shows it once this is set to
  /// false, for example when the user lands on the home screen.
  ///
  /// One message is kept. Firebase sends no other message while it waits on
  /// iOS, and later ones go back to Firebase as render errors on Android.
  /// Firebase counts the impression only when the message appears.
  ///
  /// Setting false shows the message after the current frame, when a
  /// navigator is ready and no other message is open. Otherwise it waits for
  /// the open message to close or for the next call with false. It is safe to
  /// call from `initState` or a navigator callback.
  ///
  /// The `heldMessageTimeout` given to [initialize] counts from when the
  /// message arrived until its route is opened. When it runs out first, held
  /// or waiting after a release, the message goes back to Firebase as a
  /// render error. A release made before any navigator is mounted shows
  /// nothing; call this with false again once one is.
  void setMessagesHeld(bool held) {
    _held = held;
    if (!held && _heldMessage != null) _scheduleShowHeld();
  }

  Future<void> setAutomaticDataCollectionEnabled(bool enabled) =>
      _host.setAutomaticDataCollectionEnabled(enabled);

  @override
  void displayMessage(FiamMessage message) {
    if (_heldMessage != null && _heldClock.elapsed >= _heldFor) _dropHeld();
    if (_held && _heldMessage == null) {
      _heldMessage = message;
      _heldFor = _heldMessageTimeout;
      _heldClock
        ..reset()
        ..start();
      _heldTimer = Timer(_heldFor, _dropHeld);
      return;
    }
    if (_held || _heldMessage != null || !_show(message)) {
      // A released message that is still waiting goes first.
      if (!_held && _heldMessage != null) _scheduleShowHeld();
      _host.displayErrorEncountered(message.displayId, FiamDisplayError.render);
    }
  }

  /// Draws [message] and returns true, or returns false when there is no
  /// navigator or another message is open. A route the navigator refuses is
  /// reported as a render error and also returns true.
  bool _show(FiamMessage message) {
    final navigator = _navigatorKey?.currentState;
    final busy = _current != null && !_current!.isDone;
    if (navigator == null || busy) return false;
    final previous = _current;
    try {
      if (message.type == FiamMessageType.banner) {
        _showBanner(navigator, message);
      } else {
        _showDialog(navigator, message);
      }
    } catch (error, stack) {
      // The expected case is a debug assertion from a navigator that is
      // mid-push, which fires before the route is added. Report the message
      // once and keep later messages working. Returning true stops callers
      // from holding it again or reporting it a second time.
      _current = previous;
      _host.displayErrorEncountered(message.displayId, FiamDisplayError.render);
      FlutterError.reportError(FlutterErrorDetails(
        exception: error,
        stack: stack,
        library: 'fiam_custom_display',
      ));
    }
    return true;
  }

  /// Shows the held message after the current frame, when the navigator is
  /// not in the middle of a push or pop.
  void _scheduleShowHeld() {
    if (_showHeldScheduled) return;
    _showHeldScheduled = true;
    WidgetsBinding.instance
      ..addPostFrameCallback((_) {
        _showHeldScheduled = false;
        _showHeld();
      })
      ..scheduleFrame();
  }

  void _showHeld() {
    final message = _heldMessage;
    if (_held || message == null) return;
    if (_heldClock.elapsed >= _heldFor) {
      _dropHeld();
      return;
    }
    // Out of the slot while the route opens, so a dispose from a navigator
    // callback cannot report it as unshown.
    _heldMessage = null;
    final timer = _heldTimer;
    _heldTimer = null;
    if (_show(message)) {
      timer?.cancel();
      // A navigator callback can hold a new message while this one opens.
      if (_heldMessage == null) _heldClock.stop();
    } else {
      _heldMessage = message;
      _heldTimer = timer;
    }
  }

  /// Hands the held message back to Firebase without showing it.
  void _dropHeld() {
    final message = _heldMessage;
    _heldMessage = null;
    _heldTimer?.cancel();
    _heldTimer = null;
    _heldClock.stop();
    if (message != null) {
      _host.displayErrorEncountered(message.displayId, FiamDisplayError.render);
    }
  }

  /// Shows the held message after the open one closes.
  void _closed() {
    if (_heldMessage != null) _scheduleShowHeld();
  }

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
