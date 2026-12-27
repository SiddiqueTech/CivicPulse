import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';

import '../services/firestore_service.dart';
import '../services/profile_photo.dart';
import '../services/user_profile_store.dart';
import '../theme/app_palette.dart';

/// Result of the profile-photo options sheet. A null result (from
/// [showProfilePhotoOptions]) means the user cancelled; [removed] means
/// they chose "Remove Photo"; otherwise [bytes] holds the new photo.
class ProfilePhotoPickResult {
  const ProfilePhotoPickResult.picked(this.bytes) : removed = false;
  const ProfilePhotoPickResult.removed() : bytes = null, removed = true;

  final Uint8List? bytes;
  final bool removed;
}

/// Shows Gallery / Camera / Remove options and returns the chosen photo.
///
/// The picker downscales to 512x512 at quality 70 so the stored base64
/// stays small; anything still over [maxProfilePhotoBytes] is rejected
/// here with a friendly message and nothing is saved. Permission and
/// picker errors are also reported plainly instead of crashing.
Future<ProfilePhotoPickResult?> showProfilePhotoOptions(
  BuildContext context, {
  required bool hasPhoto,
}) async {
  final choice = await showModalBottomSheet<String>(
    context: context,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(16)),
    ),
    builder: (sheetContext) {
      final colors = sheetContext.palette;
      return SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              ListTile(
                leading: Icon(
                  Icons.photo_library_outlined,
                  color: colors.primary,
                ),
                title: const Text('Pick from Gallery'),
                onTap: () => Navigator.pop(sheetContext, 'gallery'),
              ),
              ListTile(
                leading: Icon(Icons.camera_alt_outlined, color: colors.primary),
                title: const Text('Take from Camera'),
                onTap: () => Navigator.pop(sheetContext, 'camera'),
              ),
              if (hasPhoto)
                ListTile(
                  leading: Icon(Icons.delete_outline, color: colors.error),
                  title: const Text('Remove Photo'),
                  onTap: () => Navigator.pop(sheetContext, 'remove'),
                ),
            ],
          ),
        ),
      );
    },
  );

  if (choice == null || !context.mounted) return null;
  if (choice == 'remove') return const ProfilePhotoPickResult.removed();

  try {
    final image = await ImagePicker().pickImage(
      source: choice == 'camera' ? ImageSource.camera : ImageSource.gallery,
      maxWidth: 512,
      maxHeight: 512,
      imageQuality: 70,
    );
    if (image == null) return null;
    final bytes = await image.readAsBytes();
    if (!context.mounted) return null;
    if (!isProfilePhotoWithinCap(bytes)) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text(profilePhotoTooLargeMessage)),
      );
      return null;
    }
    return ProfilePhotoPickResult.picked(bytes);
  } catch (_) {
    if (!context.mounted) return null;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          choice == 'camera'
              ? 'Could not open the camera. Please allow camera permission '
                    'in Settings and try again.'
              : 'Could not open your photos. Please allow photo permission '
                    'in Settings and try again.',
        ),
      ),
    );
    return null;
  }
}

/// Change/remove the signed-in user's profile photo and persist it to
/// Firestore (`users/{uid}.profileImageBase64`) so it survives restarts
/// and shows on every device. Used by the Citizen, Worker and Admin
/// profile screens; the local store updates only after the save works.
Future<void> changeOwnProfilePhoto(BuildContext context) async {
  final profile = UserProfileStore.instance.profile;
  final result = await showProfilePhotoOptions(
    context,
    hasPhoto: profile.imageBytes != null,
  );
  if (result == null || !context.mounted) return;

  final uid = profile.uid;
  if (uid == null || uid.isEmpty) {
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('Please log in again to change your profile photo.'),
      ),
    );
    return;
  }

  try {
    await FirestoreService.instance.updateProfilePhoto(
      uid,
      result.removed ? null : result.bytes,
    );
    UserProfileStore.instance.updateProfile(
      imageBytes: result.bytes,
      clearImage: result.removed,
    );
    if (!context.mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          result.removed ? 'Profile photo removed.' : 'Profile photo updated.',
        ),
      ),
    );
  } catch (error) {
    if (!context.mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          'Could not save your photo. ${FirestoreService.friendlyError(error)}',
        ),
      ),
    );
  }
}
