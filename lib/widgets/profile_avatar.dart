import 'dart:typed_data';

import 'package:flutter/material.dart';

import '../services/profile_photo.dart';
import '../services/user_profile_store.dart';

/// Bundled Admin profile picture (Muhammad's photo). Shown ONLY for the
/// Admin role when no uploaded/social photo exists — Citizen and Worker
/// avatars fall back to initials instead (see [resolveAvatarSource]).
const String adminProfileAsset = 'assets/images/admin_profile.jpg';

/// Shared profile avatar used by the drawer, all three dashboards and
/// every profile screen so the picture is identical everywhere.
///
/// Priority: uploaded photo bytes > social photo URL > Admin asset
/// (Admin role only) > name initials. A broken/expired social URL also
/// falls back to the initials behind it instead of a broken image.
class ProfileAvatar extends StatelessWidget {
  const ProfileAvatar({
    super.key,
    required this.name,
    required this.role,
    this.imageBytes,
    this.imageUrl,
    this.radius = 30,
    this.backgroundColor,
    this.foregroundColor,
  });

  /// Convenience constructor for the signed-in user's own profile.
  factory ProfileAvatar.fromProfile(
    UserProfile profile, {
    Key? key,
    double radius = 30,
    Color? backgroundColor,
    Color? foregroundColor,
  }) {
    return ProfileAvatar(
      key: key,
      name: profile.name,
      role: profile.role,
      imageBytes: profile.imageBytes,
      imageUrl: profile.profileImageUrl,
      radius: radius,
      backgroundColor: backgroundColor,
      foregroundColor: foregroundColor,
    );
  }

  final String name;

  /// Actual account role: Citizen, Worker or Admin.
  final String role;
  final Uint8List? imageBytes;
  final String? imageUrl;
  final double radius;
  final Color? backgroundColor;
  final Color? foregroundColor;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final source = resolveAvatarSource(
      imageBytes: imageBytes,
      imageUrl: imageUrl,
      role: role,
    );
    final diameter = radius * 2;

    Widget? image;
    switch (source) {
      case AvatarSource.uploaded:
        image = Image.memory(
          imageBytes!,
          width: diameter,
          height: diameter,
          fit: BoxFit.cover,
          errorBuilder: (_, _, _) => const SizedBox.shrink(),
        );
      case AvatarSource.socialUrl:
        image = Image.network(
          imageUrl!.trim(),
          width: diameter,
          height: diameter,
          fit: BoxFit.cover,
          errorBuilder: (_, _, _) => const SizedBox.shrink(),
        );
      case AvatarSource.adminAsset:
        image = Image.asset(
          adminProfileAsset,
          width: diameter,
          height: diameter,
          fit: BoxFit.cover,
          errorBuilder: (_, _, _) => const SizedBox.shrink(),
        );
      case AvatarSource.initials:
        image = null;
    }

    return Semantics(
      image: true,
      label: '$name profile photo',
      child: SizedBox(
        width: diameter,
        height: diameter,
        child: ClipOval(
          child: Stack(
            fit: StackFit.expand,
            children: [
              ColoredBox(
                color: backgroundColor ?? scheme.primaryContainer,
                child: Center(
                  child: Text(
                    initialsForName(name),
                    maxLines: 1,
                    style: TextStyle(
                      fontSize: radius * 0.72,
                      fontWeight: FontWeight.w800,
                      color: foregroundColor ?? scheme.onPrimaryContainer,
                    ),
                  ),
                ),
              ),
              ?image,
            ],
          ),
        ),
      ),
    );
  }
}
