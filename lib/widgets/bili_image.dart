import 'package:flutter/material.dart';

import '../models/bili_models.dart';
import '../services/bili_api.dart';
import '../theme/app_theme.dart';

/// Displays remote Bilibili images with required Referer/UA headers and smooth loading fallback.
class BiliImage extends StatelessWidget {
  const BiliImage({
    super.key,
    required this.url,
    this.fit = BoxFit.cover,
    this.borderRadius,
    this.width,
    this.height,
    this.placeholderIcon = Icons.play_circle_outline_rounded,
  });

  final String url;
  final BoxFit fit;
  final BorderRadius? borderRadius;
  final double? width;
  final double? height;
  final IconData placeholderIcon;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final resolved = normalizeBiliUrl(url);

    Widget content;
    if (resolved.isEmpty) {
      content = _PlaceholderBox(palette: p, icon: placeholderIcon);
    } else {
      content = Image.network(
        resolved,
        width: width,
        height: height,
        fit: fit,
        headers: const {
          'Referer': kBiliReferer,
          'User-Agent': kBiliUserAgent,
        },
        frameBuilder: (context, child, frame, wasSynchronouslyLoaded) {
          if (wasSynchronouslyLoaded) return child;
          return AnimatedOpacity(
            opacity: frame == null ? 0.0 : 1.0,
            duration: const Duration(milliseconds: 220),
            curve: Curves.easeOut,
            child: child,
          );
        },
        loadingBuilder: (context, child, progress) {
          if (progress == null) return child;
          return Stack(
            fit: StackFit.expand,
            children: [
              _PlaceholderBox(palette: p, icon: placeholderIcon),
              child,
            ],
          );
        },
        errorBuilder: (context, error, stackTrace) =>
            _PlaceholderBox(palette: p, icon: placeholderIcon),
      );
    }

    if (borderRadius != null) {
      return ClipRRect(
        borderRadius: borderRadius!,
        child: SizedBox(width: width, height: height, child: content),
      );
    }
    return SizedBox(width: width, height: height, child: content);
  }
}

class _PlaceholderBox extends StatelessWidget {
  const _PlaceholderBox({required this.palette, required this.icon});

  final AppPalette palette;
  final IconData icon;

  @override
  Widget build(BuildContext context) {
    return Container(
      color: palette.surfaceElevated,
      alignment: Alignment.center,
      child: Icon(
        icon,
        size: 24,
        color: palette.textMuted.withValues(alpha: 0.45),
      ),
    );
  }
}
