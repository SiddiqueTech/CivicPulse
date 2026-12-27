import 'dart:typed_data';

import 'package:flutter/material.dart';

import 'profile_avatar.dart';

/// Shared drawer header used by the citizen, admin and worker sidebars so
/// all three look identical: deep-navy -> royal -> sky gradient (fixed in
/// both modes so the white text stays readable), avatar, name/email and a
/// small role pill. Presentation only.
class CivicDrawerHeader extends StatelessWidget {
  const CivicDrawerHeader({
    super.key,
    required this.name,
    required this.email,
    required this.role,
    this.subtitle,
    this.imageBytes,
    this.imageUrl,
    this.avatarRole,
    this.onTap,
  });

  final String name;
  final String email;

  /// Display label, e.g. 'Administrator · CivicPulse'.
  final String role;
  final String? subtitle;
  final Uint8List? imageBytes;
  final String? imageUrl;

  /// Actual account role (Citizen/Worker/Admin) for avatar fallback:
  /// only Admin may show the bundled Admin picture. Inferred from
  /// [role] when not given.
  final String? avatarRole;
  final VoidCallback? onTap;

  String get _effectiveAvatarRole {
    if (avatarRole != null && avatarRole!.isNotEmpty) return avatarRole!;
    final label = role.toLowerCase();
    if (label.startsWith('admin')) return 'Admin';
    if (label.startsWith('worker')) return 'Worker';
    return 'Citizen';
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;

    final header = Container(
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(18, 20, 18, 18),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [Color(0xFF0A2A6B), Color(0xFF0B4FD6), Color(0xFF0284C7)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            padding: const EdgeInsets.all(2.5),
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              border: Border.all(
                color: Colors.white.withValues(alpha: 0.85),
                width: 2,
              ),
            ),
            child: ProfileAvatar(
              name: name,
              role: _effectiveAvatarRole,
              imageBytes: imageBytes,
              imageUrl: imageUrl,
              radius: 30,
              backgroundColor: scheme.primaryContainer,
            ),
          ),
          const SizedBox(height: 12),
          Text(
            name,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              fontSize: 17,
              fontWeight: FontWeight.w800,
              color: Colors.white,
            ),
          ),
          const SizedBox(height: 3),
          Text(
            email,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: 12.5,
              color: Colors.white.withValues(alpha: 0.85),
            ),
          ),
          if (subtitle != null && subtitle!.isNotEmpty) ...[
            const SizedBox(height: 2),
            Text(
              subtitle!,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 12.5,
                color: Colors.white.withValues(alpha: 0.85),
              ),
            ),
          ],
          const SizedBox(height: 10),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: 0.22),
              borderRadius: BorderRadius.circular(999),
            ),
            child: Text(
              role,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                fontSize: 11.5,
                fontWeight: FontWeight.w700,
                color: Colors.white,
              ),
            ),
          ),
        ],
      ),
    );

    if (onTap == null) return header;
    return InkWell(onTap: onTap, child: header);
  }
}

/// Small section label used inside drawers instead of divider lines.
class CivicDrawerSectionLabel extends StatelessWidget {
  const CivicDrawerSectionLabel(this.text, {super.key});

  final String text;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 16, 20, 6),
      child: Text(
        text.toUpperCase(),
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: TextStyle(
          fontSize: 11,
          fontWeight: FontWeight.w800,
          letterSpacing: 1.1,
          color: scheme.onSurfaceVariant,
        ),
      ),
    );
  }
}

/// One menu row inside a drawer: tinted icon circle, label, optional
/// selected highlight. No divider lines anywhere.
class CivicDrawerTile extends StatelessWidget {
  const CivicDrawerTile({
    super.key,
    required this.icon,
    required this.label,
    required this.onTap,
    this.color,
    this.selected = false,
  });

  final IconData icon;
  final String label;
  final VoidCallback onTap;
  final Color? color;
  final bool selected;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final tileColor = color ?? scheme.primary;

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 2),
      child: Material(
        color: selected
            ? scheme.primary.withValues(alpha: 0.12)
            : Colors.transparent,
        borderRadius: BorderRadius.circular(16),
        child: InkWell(
          borderRadius: BorderRadius.circular(16),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 9),
            child: Row(
              children: [
                Container(
                  width: 38,
                  height: 38,
                  decoration: BoxDecoration(
                    color: tileColor.withValues(alpha: 0.13),
                    shape: BoxShape.circle,
                  ),
                  child: Icon(icon, color: tileColor, size: 20),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontWeight: selected ? FontWeight.w800 : FontWeight.w600,
                      color: selected ? scheme.primary : scheme.onSurface,
                    ),
                  ),
                ),
                Icon(
                  Icons.chevron_right,
                  size: 18,
                  color: scheme.onSurfaceVariant,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
