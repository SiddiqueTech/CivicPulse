import 'dart:typed_data';

import 'package:flutter/material.dart';

import '../../services/firestore_service.dart';
import '../../services/profile_photo.dart';
import '../../services/user_profile_store.dart';
import '../../theme/app_palette.dart';
import '../../widgets/profile_avatar.dart';
import '../../widgets/profile_photo_picker.dart';
import '../../widgets/theme_toggle_button.dart';
import '../shared/dashboard_return.dart';

/// Lets the citizen edit their profile photo, display name, email and
/// phone number. Changes persist to Firestore (`users/{uid}`) and are
/// reflected immediately everywhere via [UserProfileStore].
class EditProfileScreen extends StatefulWidget {
  const EditProfileScreen({super.key});

  @override
  State<EditProfileScreen> createState() => _EditProfileScreenState();
}

class _EditProfileScreenState extends State<EditProfileScreen> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _nameController;
  late final TextEditingController _emailController;
  late final TextEditingController _phoneController;

  /// Photo state being edited: [_photoBytes] is the preview, and
  /// [_photoChanged] / [_photoRemoved] decide what Save writes.
  Uint8List? _photoBytes;
  bool _photoChanged = false;
  bool _photoRemoved = false;
  bool _isSaving = false;

  @override
  void initState() {
    super.initState();
    final profile = UserProfileStore.instance.profile;
    _nameController = TextEditingController(text: profile.name);
    _emailController = TextEditingController(text: profile.email);
    _phoneController = TextEditingController(text: profile.phone);
    _photoBytes = profile.imageBytes;
  }

  @override
  void dispose() {
    _nameController.dispose();
    _emailController.dispose();
    _phoneController.dispose();
    super.dispose();
  }

  Future<void> _pickPhoto() async {
    final result = await showProfilePhotoOptions(
      context,
      hasPhoto: _photoBytes != null,
    );
    if (result == null || !mounted) return;
    setState(() {
      _photoChanged = true;
      _photoRemoved = result.removed;
      _photoBytes = result.removed ? null : result.bytes;
    });
  }

  Future<void> _save() async {
    if (_isSaving || !_formKey.currentState!.validate()) return;
    final profile = UserProfileStore.instance.profile;
    final uid = profile.uid;
    final name = _nameController.text.trim();
    final email = _emailController.text.trim();
    final phone = _phoneController.text.trim();

    setState(() => _isSaving = true);
    try {
      if (uid != null && uid.isNotEmpty) {
        await FirestoreService.instance.updateUserProfile(
          uid: uid,
          name: name,
          email: email,
          phone: phone,
          profileImageBase64: _photoChanged && !_photoRemoved
              ? encodeProfilePhoto(_photoBytes)
              : null,
          clearProfileImage: _photoChanged && _photoRemoved,
        );
      }
      UserProfileStore.instance.updateProfile(
        name: name,
        email: email,
        phone: phone,
        imageBytes: _photoChanged ? _photoBytes : null,
        clearImage: _photoChanged && _photoRemoved,
      );
      if (mounted) {
        returnToDashboard(context, message: 'Profile updated.');
      }
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'Could not save profile. '
            '${FirestoreService.friendlyError(error)}',
          ),
        ),
      );
    } finally {
      if (mounted) setState(() => _isSaving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final profile = UserProfileStore.instance.profile;
    return Scaffold(
      appBar: AppBar(
        title: const Text('Edit Profile'),
        actions: const [ThemeToggleButton()],
      ),
      body: SafeArea(
        child: Form(
          key: _formKey,
          child: ListView(
            padding: const EdgeInsets.all(20),
            children: [
              Center(
                child: Column(
                  children: [
                    GestureDetector(
                      onTap: _isSaving ? null : _pickPhoto,
                      child: ProfileAvatar(
                        name: _nameController.text.trim().isEmpty
                            ? profile.name
                            : _nameController.text.trim(),
                        role: profile.role,
                        imageBytes: _photoBytes,
                        // Removing the uploaded photo falls back to the
                        // social photo / initials in the preview too.
                        imageUrl: profile.profileImageUrl,
                        radius: 44,
                        backgroundColor: context.palette.primaryContainer,
                      ),
                    ),
                    TextButton.icon(
                      onPressed: _isSaving ? null : _pickPhoto,
                      icon: const Icon(Icons.camera_alt_outlined, size: 18),
                      label: Text(
                        _photoBytes == null
                            ? 'Add profile photo'
                            : 'Change profile photo',
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _nameController,
                decoration: const InputDecoration(
                  labelText: 'Full name',
                  prefixIcon: Icon(Icons.person_outline),
                ),
                validator: (v) =>
                    v == null || v.trim().isEmpty ? 'Enter your name' : null,
              ),
              const SizedBox(height: 16),
              TextFormField(
                controller: _emailController,
                keyboardType: TextInputType.emailAddress,
                decoration: const InputDecoration(
                  labelText: 'Email address',
                  prefixIcon: Icon(Icons.email_outlined),
                ),
                validator: (v) {
                  if (v == null || v.trim().isEmpty) {
                    return 'Enter your email';
                  }
                  if (!v.contains('@') || !v.contains('.')) {
                    return 'Enter a valid email address';
                  }
                  return null;
                },
              ),
              const SizedBox(height: 16),
              TextFormField(
                controller: _phoneController,
                keyboardType: TextInputType.phone,
                decoration: const InputDecoration(
                  labelText: 'Phone number',
                  prefixIcon: Icon(Icons.phone_outlined),
                ),
                validator: (v) => v == null || v.trim().length < 10
                    ? 'Enter a valid phone number'
                    : null,
              ),
              const SizedBox(height: 24),
              SizedBox(
                height: 54,
                width: double.infinity,
                child: ElevatedButton(
                  onPressed: _isSaving ? null : _save,
                  child: Text(_isSaving ? 'Saving...' : 'Save Changes'),
                ),
              ),
              const SizedBox(height: 12),
              TextButton(
                onPressed: _isSaving ? null : () => Navigator.pop(context),
                child: const Text('Cancel'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
