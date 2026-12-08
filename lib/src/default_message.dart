import 'package:flutter/material.dart';

import 'controller.dart';
import 'messages.g.dart';

/// A Material layout for each message type. Use it as is, or as a starting
/// point for your own [FiamMessageBuilder].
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
  ) => FiamDefaultMessage(message: message, controller: controller);

  @override
  Widget build(BuildContext context) {
    return switch (message.type) {
      FiamMessageType.banner => _banner(context),
      FiamMessageType.imageOnly => _imageOnly(),
      _ => _dialog(context),
    };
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

  Widget _banner(BuildContext context) {
    final theme = Theme.of(context);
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
            child: Material(
              color:
                  _color(message.backgroundColor) ?? theme.colorScheme.surface,
              elevation: 6,
              borderRadius: BorderRadius.circular(16),
              clipBehavior: Clip.antiAlias,
              child: InkWell(
                onTap: () => controller.click(FiamActionKind.message),
                child: Padding(
                  padding: const EdgeInsets.all(12),
                  child: Row(
                    children: [
                      if (imageUrl != null) ...[
                        SizedBox.square(dimension: 48, child: _image(imageUrl)),
                        const SizedBox(width: 12),
                      ],
                      Expanded(child: _texts(theme)),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _imageOnly() {
    return Dialog(
      clipBehavior: Clip.antiAlias,
      child: Stack(
        children: [
          GestureDetector(
            onTap: () => controller.click(FiamActionKind.message),
            child: _image(message.imageUrl ?? '', fit: BoxFit.contain),
          ),
          Positioned(top: 4, right: 4, child: _closeButton()),
        ],
      ),
    );
  }

  Widget _dialog(BuildContext context) {
    final theme = Theme.of(context);
    final landscape =
        MediaQuery.orientationOf(context) == Orientation.landscape;
    final imageUrl =
        (landscape ? message.landscapeImageUrl : null) ?? message.imageUrl;
    final primary = message.primaryAction;
    final secondary = message.secondaryAction;
    return Dialog(
      backgroundColor: _color(message.backgroundColor),
      clipBehavior: Clip.antiAlias,
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Stack(
              children: [
                if (imageUrl != null)
                  _image(imageUrl)
                else
                  const SizedBox(height: 48),
                Positioned(top: 4, right: 4, child: _closeButton()),
              ],
            ),
            Padding(padding: const EdgeInsets.all(20), child: _texts(theme)),
            if (primary?.button != null || secondary?.button != null)
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
                child: Wrap(
                  alignment: WrapAlignment.end,
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    if (secondary?.button case final button?)
                      TextButton(
                        style: TextButton.styleFrom(
                          foregroundColor: _color(button.textColor),
                        ),
                        onPressed: () =>
                            controller.click(FiamActionKind.secondary),
                        child: Text(button.text ?? ''),
                      ),
                    if (primary?.button case final button?)
                      FilledButton(
                        style: FilledButton.styleFrom(
                          foregroundColor: _color(button.textColor),
                          backgroundColor: _color(button.backgroundColor),
                        ),
                        onPressed: () =>
                            controller.click(FiamActionKind.primary),
                        child: Text(button.text ?? ''),
                      ),
                  ],
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget _texts(ThemeData theme) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (message.title case final title?)
          Text(
            title,
            style: theme.textTheme.titleMedium?.copyWith(
              color: _color(message.titleColor),
            ),
          ),
        if (message.body case final body?) ...[
          const SizedBox(height: 4),
          Text(
            body,
            style: theme.textTheme.bodyMedium?.copyWith(
              color: _color(message.bodyColor),
            ),
          ),
        ],
      ],
    );
  }

  Widget _closeButton() => IconButton.filledTonal(
    tooltip: 'Close',
    onPressed: () => controller.dismiss(FiamDismissType.click),
    icon: const Icon(Icons.close),
  );
}
