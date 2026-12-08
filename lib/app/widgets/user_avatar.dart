import 'dart:typed_data';

import 'package:flutter/material.dart';

import 'user_avatar_image_stub.dart'
    if (dart.library.io) 'user_avatar_image_io.dart'
    as platform;

/// Shared circular identity visual for members and local staff accounts.
/// A stable person-in-circle icon fills the same footprint when no photo exists
/// or a local image is unavailable.
class UserAvatar extends StatelessWidget {
  const UserAvatar({
    super.key,
    this.photoPath,
    this.imageBytes,
    this.size = 40,
    this.backgroundColor,
    this.iconColor,
  });

  final String? photoPath;
  final Uint8List? imageBytes;
  final double size;
  final Color? backgroundColor;
  final Color? iconColor;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final fallback = Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: backgroundColor ?? colors.surfaceContainerHighest,
      ),
      alignment: Alignment.center,
      child: Icon(
        Icons.account_circle_rounded,
        size: size * .86,
        color: iconColor ?? colors.onSurfaceVariant,
      ),
    );
    final path = photoPath?.trim();
    if (imageBytes != null) {
      return ClipOval(
        child: Image.memory(
          imageBytes!,
          width: size,
          height: size,
          fit: BoxFit.cover,
          errorBuilder: (_, _, _) => fallback,
        ),
      );
    }
    if (path == null || path.isEmpty) return fallback;
    return ClipOval(
      child: SizedBox(
        width: size,
        height: size,
        child: platform.localAvatarImage(path, size, fallback),
      ),
    );
  }
}
