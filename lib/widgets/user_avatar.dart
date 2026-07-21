import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/cupertino.dart';

/// Circular profile avatar with optional accent-coloured ring.
///
/// Falls back to a generic person glyph when the user has no photo or the
/// image fails to load. The [ring] parameter adds a 2 px coloured border
/// useful for highlighting active/selected states.
class UserAvatar extends StatelessWidget {
  const UserAvatar({
    super.key,
    required this.url,
    this.size = 36,
    this.fallbackIcon = CupertinoIcons.person_crop_circle_fill,
    this.ring = false,
    this.ringColor,
  });

  final String? url;
  final double size;
  final IconData fallbackIcon;

  /// When true, draws a 2 px ring around the avatar using [ringColor]
  /// (defaults to the theme primary colour).
  final bool ring;
  final Color? ringColor;

  @override
  Widget build(BuildContext context) {
    final effectiveRingColor =
        ringColor ?? CupertinoTheme.of(context).primaryColor;

    Widget avatar = _buildImage(context);

    if (ring) {
      avatar = Container(
        width: size + 4,
        height: size + 4,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          border: Border.all(color: effectiveRingColor, width: 2),
        ),
        child: Padding(
          padding: const EdgeInsets.all(2),
          child: avatar,
        ),
      );
    }

    return avatar;
  }

  Widget _buildImage(BuildContext context) {
    final placeholder = Icon(
      fallbackIcon,
      size: size,
      color: CupertinoColors.systemGrey2.resolveFrom(context),
    );

    if (url == null || url!.isEmpty) return placeholder;

    return ClipOval(
      child: SizedBox(
        width: size,
        height: size,
        child: CachedNetworkImage(
          imageUrl: url!,
          fit: BoxFit.cover,
          placeholder: (_, __) => placeholder,
          errorWidget: (_, __, ___) => placeholder,
        ),
      ),
    );
  }
}
