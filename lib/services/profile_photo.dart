import 'dart:convert';
import 'dart:typed_data';

/// Profile-photo storage rules (v16).
///
/// Photos are stored as compressed base64 directly on the user's own
/// Firestore document (`users/{uid}.profileImageBase64`) so no paid
/// storage plan is needed. The picker downscales to ~512px / quality 70,
/// and anything still larger than [maxProfilePhotoBytes] is rejected
/// with a friendly message instead of bloating the profile document
/// (Firestore documents cap at 1 MiB; 150 KB of image is ~200k base64
/// characters, comfortably inside that and inside the rules limit).
const int maxProfilePhotoBytes = 150 * 1024;

/// Upper bound for the stored base64 string. Mirrored in
/// `firestore.rules` (`profileImageBase64.size() < 210000`).
const int maxProfilePhotoBase64Chars = 210000;

const String profilePhotoTooLargeMessage =
    'This photo is too large. Please choose a smaller photo and try again.';

bool isProfilePhotoWithinCap(Uint8List? bytes) =>
    bytes != null && bytes.isNotEmpty && bytes.length <= maxProfilePhotoBytes;

/// Encodes [bytes] for Firestore, or returns null when the photo is
/// empty or over the size cap (callers show
/// [profilePhotoTooLargeMessage] in that case).
String? encodeProfilePhoto(Uint8List? bytes) {
  if (!isProfilePhotoWithinCap(bytes)) return null;
  final encoded = base64Encode(bytes!);
  if (encoded.length >= maxProfilePhotoBase64Chars) return null;
  return encoded;
}

/// Decodes a stored base64 photo. Returns null for missing, corrupt or
/// oversized values so the avatar falls back gracefully instead of
/// crashing or showing a broken image.
Uint8List? decodeProfilePhoto(String? encoded) {
  if (encoded == null || encoded.trim().isEmpty) return null;
  if (encoded.length >= maxProfilePhotoBase64Chars) return null;
  try {
    final bytes = base64Decode(encoded.trim());
    if (!isProfilePhotoWithinCap(bytes)) return null;
    return bytes;
  } catch (_) {
    return null;
  }
}

/// Where a profile avatar image comes from, in priority order.
enum AvatarSource { uploaded, socialUrl, adminAsset, initials }

/// Avatar priority (v16): the user's own uploaded photo wins, then the
/// social-provider photo URL, then — for the Admin role only — the
/// bundled Admin picture, and finally name initials. Citizen and Worker
/// avatars must never show the Admin picture.
AvatarSource resolveAvatarSource({
  Uint8List? imageBytes,
  String? imageUrl,
  required String role,
}) {
  if (imageBytes != null && imageBytes.isNotEmpty) {
    return AvatarSource.uploaded;
  }
  if (imageUrl != null && imageUrl.trim().isNotEmpty) {
    return AvatarSource.socialUrl;
  }
  if (role.trim() == 'Admin') return AvatarSource.adminAsset;
  return AvatarSource.initials;
}

/// Up to two initials for the fallback avatar, e.g. "Muhammad Siddique"
/// -> "MS", "Citizen" -> "C", "" -> "?".
String initialsForName(String name) {
  final parts = name
      .trim()
      .split(RegExp(r'\s+'))
      .where((part) => part.isNotEmpty)
      .toList();
  if (parts.isEmpty) return '?';
  if (parts.length == 1) return parts.first[0].toUpperCase();
  return (parts.first[0] + parts.last[0]).toUpperCase();
}
