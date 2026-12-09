import 'package:flutter/material.dart';

import '../theme/app_theme.dart';

/// Artwork sized for its visible card, with stable layout while loading or offline.
class AppImage extends StatelessWidget {
  final String url;
  final double width;
  final double height;
  final BoxFit fit;
  final double radius;

  const AppImage({
    super.key,
    required this.url,
    this.width = double.infinity,
    this.height = double.infinity,
    this.fit = BoxFit.cover,
    this.radius = 0,
  });

  @override
  Widget build(BuildContext context) => SizedBox(
        width: width.isFinite ? width : null,
        height: height.isFinite ? height : null,
        child: ClipRRect(
          borderRadius: BorderRadius.circular(radius),
          child: LayoutBuilder(builder: (context, constraints) {
            final placeholder = ColoredBox(
              color: context.appSurfaceVariant,
              child: Center(
                child: Icon(Icons.image_outlined,
                    size: 26,
                    color: context.appOnSurfaceVariant.withValues(alpha: .38)),
              ),
            );
            if (url.isEmpty) return placeholder;
            final logicalWidth = constraints.hasBoundedWidth
                ? constraints.maxWidth
                : (width.isFinite ? width : 256);
            final decodeWidth =
                (logicalWidth * MediaQuery.devicePixelRatioOf(context))
                    .ceil()
                    .clamp(1, 2048)
                    .toInt();
            return Image.network(
              url,
              width: double.infinity,
              height: double.infinity,
              fit: fit,
              cacheWidth: decodeWidth,
              filterQuality: FilterQuality.medium,
              gaplessPlayback: true,
              excludeFromSemantics: true,
              frameBuilder: (context, child, frame, synchronous) {
                if (synchronous) return child;
                return Stack(fit: StackFit.expand, children: [
                  placeholder,
                  AnimatedOpacity(
                    opacity: frame == null ? 0 : 1,
                    duration: AppMotion.duration(context, 160),
                    curve: Curves.easeOut,
                    child: child,
                  ),
                ]);
              },
              errorBuilder: (context, error, stackTrace) => placeholder,
            );
          }),
        ),
      );
}
