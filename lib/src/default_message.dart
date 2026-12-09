import 'package:flutter/widgets.dart';

import 'controller.dart';
import 'messages.g.dart';

/// A plain layout for each message type, drawn in the campaign's own colours.
///
/// It uses only `package:flutter/widgets.dart`, so it looks the same under any
/// app widget. Use it as is, or as a starting point for your own
/// [FiamMessageBuilder].
class FiamDefaultMessage extends StatelessWidget {
  const FiamDefaultMessage({
    super.key,
    required this.message,
    required this.controller,
  });

  final FiamMessage message;
  final FiamMessageController controller;

  static Widget builder(
    BuildContext context,
    FiamMessage message,
    FiamMessageController controller,
  ) =>
      FiamDefaultMessage(message: message, controller: controller);

  static const _white = Color(0xFFFFFFFF);
  static const _ink = Color(0xFF1C1B1F);
  static const _accent = Color(0xFF3D5AFE);

  Color get _background => _color(message.backgroundColor) ?? _white;
  Color get _titleColor => _color(message.titleColor) ?? _ink;
  Color get _bodyColor => _color(message.bodyColor) ?? _titleColor;

  @override
  Widget build(BuildContext context) {
    final child = switch (message.type) {
      FiamMessageType.banner => _banner(),
      FiamMessageType.imageOnly => _imageOnly(context),
      _ => _dialog(context),
    };
    // Dialog routes and overlays have no text style above them.
    return DefaultTextStyle(
      style: const TextStyle(fontSize: 15, height: 1.35, color: _ink),
      child: child,
    );
  }

  Color? _color(int? argb) => argb == null ? null : Color(argb);

  Widget _image(String url, {BoxFit fit = BoxFit.cover}) => Image.network(
        url,
        fit: fit,
        errorBuilder: (context, error, stack) {
          WidgetsBinding.instance.addPostFrameCallback(
            (_) => controller.fail(FiamDisplayError.imageFetch),
          );
          return const SizedBox.shrink();
        },
      );

  BoxDecoration _card(double radius) => BoxDecoration(
        color: _background,
        borderRadius: BorderRadius.circular(radius),
        boxShadow: const [
          BoxShadow(
              color: Color(0x33000000), blurRadius: 24, offset: Offset(0, 8)),
        ],
      );

  Widget _centered(BuildContext context, Widget child) {
    final width = MediaQuery.sizeOf(context).width;
    return SafeArea(
      child: Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: ConstrainedBox(
            constraints: BoxConstraints(maxWidth: width < 600 ? width : 420),
            child: child,
          ),
        ),
      ),
    );
  }

  Widget _banner() {
    final imageUrl = message.imageUrl;
    return SafeArea(
      child: Align(
        alignment: Alignment.topCenter,
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Dismissible(
            key: ValueKey(message.displayId),
            direction: DismissDirection.up,
            onDismissed: (_) => controller.dismiss(FiamDismissType.swipe),
            child: GestureDetector(
              onTap: () => controller.click(FiamActionKind.message),
              child: Container(
                padding: const EdgeInsets.all(12),
                decoration: _card(16),
                child: Row(
                  children: [
                    if (imageUrl != null) ...[
                      ClipRRect(
                        borderRadius: BorderRadius.circular(8),
                        child: SizedBox.square(
                          dimension: 48,
                          child: _image(imageUrl),
                        ),
                      ),
                      const SizedBox(width: 12),
                    ],
                    Expanded(child: _texts()),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _imageOnly(BuildContext context) {
    return _centered(
      context,
      ClipRRect(
        borderRadius: BorderRadius.circular(16),
        child: Stack(
          children: [
            GestureDetector(
              onTap: () => controller.click(FiamActionKind.message),
              child: _image(message.imageUrl ?? '', fit: BoxFit.contain),
            ),
            Positioned(top: 8, right: 8, child: _closeButton()),
          ],
        ),
      ),
    );
  }

  Widget _dialog(BuildContext context) {
    final landscape =
        MediaQuery.orientationOf(context) == Orientation.landscape;
    final imageUrl =
        (landscape ? message.landscapeImageUrl : null) ?? message.imageUrl;
    final primary = message.primaryAction?.button;
    final secondary = message.secondaryAction?.button;
    return _centered(
      context,
      Container(
        clipBehavior: Clip.antiAlias,
        decoration: _card(24),
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Stack(
                children: [
                  if (imageUrl != null)
                    AspectRatio(aspectRatio: 16 / 10, child: _image(imageUrl))
                  else
                    const SizedBox(height: 48),
                  Positioned(top: 8, right: 8, child: _closeButton()),
                ],
              ),
              Padding(padding: const EdgeInsets.all(20), child: _texts()),
              if (primary != null || secondary != null)
                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
                  child: Wrap(
                    alignment: WrapAlignment.end,
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      if (secondary != null)
                        _button(
                          secondary,
                          FiamActionKind.secondary,
                          filled: false,
                        ),
                      if (primary != null)
                        _button(primary, FiamActionKind.primary, filled: true),
                    ],
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _button(
    FiamButton button,
    FiamActionKind kind, {
    required bool filled,
  }) {
    final background =
        filled ? _color(button.backgroundColor) ?? _accent : null;
    final foreground = _color(button.textColor) ?? (filled ? _white : _accent);
    return Semantics(
      button: true,
      child: GestureDetector(
        onTap: () => controller.click(kind),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
          decoration: BoxDecoration(
            color: background,
            borderRadius: BorderRadius.circular(999),
          ),
          child: Text(
            button.text ?? '',
            style: TextStyle(color: foreground, fontWeight: FontWeight.w600),
          ),
        ),
      ),
    );
  }

  Widget _texts() {
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (message.title case final title?)
          Text(
            title,
            style: TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.w600,
              color: _titleColor,
            ),
          ),
        if (message.body case final body?) ...[
          const SizedBox(height: 4),
          Text(body, style: TextStyle(color: _bodyColor)),
        ],
      ],
    );
  }

  Widget _closeButton() => Semantics(
        button: true,
        label: 'Close',
        child: GestureDetector(
          onTap: () => controller.dismiss(FiamDismissType.click),
          child: Container(
            width: 32,
            height: 32,
            alignment: Alignment.center,
            decoration: const BoxDecoration(
              color: Color(0x99000000),
              shape: BoxShape.circle,
            ),
            child:
                const Text('✕', style: TextStyle(color: _white, fontSize: 14)),
          ),
        ),
      );
}
