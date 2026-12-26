import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

import '../../models/local_issue_report.dart';
import '../../services/firestore_service.dart';
import '../../services/user_profile_store.dart';
import '../../widgets/theme_toggle_button.dart';

/// Worker submits completed work verification evidence (note & local photos).
class SubmitWorkVerificationScreen extends StatefulWidget {
  final LocalIssueReport report;

  const SubmitWorkVerificationScreen({super.key, required this.report});

  @override
  State<SubmitWorkVerificationScreen> createState() =>
      _SubmitWorkVerificationScreenState();
}

class _SubmitWorkVerificationScreenState
    extends State<SubmitWorkVerificationScreen> {
  final _noteController = TextEditingController();
  final ImagePicker _picker = ImagePicker();

  Uint8List? _beforePhoto;
  Uint8List? _afterPhoto;

  bool _submitting = false;

  @override
  void dispose() {
    _noteController.dispose();
    super.dispose();
  }

  Future<void> _pickPhoto(bool isBefore) async {
    try {
      final XFile? image = await showModalBottomSheet<XFile?>(
        context: context,
        builder: (context) => SafeArea(
          child: Wrap(
            children: [
              ListTile(
                leading: const Icon(Icons.photo_library),
                title: const Text('Pick from Gallery'),
                onTap: () async {
                  final img = await _picker.pickImage(
                    source: ImageSource.gallery,
                    maxWidth: 1280,
                    maxHeight: 1280,
                    imageQuality: 70,
                  );
                  if (mounted) Navigator.pop(context, img);
                },
              ),
              ListTile(
                leading: const Icon(Icons.camera_alt),
                title: const Text('Take Photo with Camera'),
                onTap: () async {
                  final img = await _picker.pickImage(
                    source: ImageSource.camera,
                    maxWidth: 1280,
                    maxHeight: 1280,
                    imageQuality: 70,
                  );
                  if (mounted) Navigator.pop(context, img);
                },
              ),
            ],
          ),
        ),
      );

      if (image == null) return;

      final bytes = await image.readAsBytes();

      if (!mounted) return;

      setState(() {
        if (isBefore) {
          _beforePhoto = bytes;
        } else {
          _afterPhoto = bytes;
        }
      });
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text('Could not select image: $e')));
    }
  }

  @override
  Widget build(BuildContext context) {
    final profile = UserProfileStore.instance.profile;
    final currentUid = FirebaseAuth.instance.currentUser?.uid;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Submit Work Verification'),
        actions: const [ThemeToggleButton()],
      ),
      // Live report document: if the work was already submitted (or the
      // task moved on), the submit form disappears instead of asking for
      // the same evidence again from a stale screen.
      body: StreamBuilder<DocumentSnapshot>(
        stream: FirestoreService.instance.getReportStream(widget.report.id),
        builder: (context, snapshot) {
          var liveReport = widget.report;
          if (snapshot.hasData && snapshot.data!.exists) {
            final raw = snapshot.data!.data();
            liveReport = LocalIssueReport.fromMap(
              snapshot.data!.id,
              raw is Map<String, dynamic> ? raw : <String, dynamic>{},
            );
          }
          final currentStatus = liveReport.status;
          final isAssignedWorker =
              profile.isWorker &&
              (liveReport.assignedTo == currentUid ||
                  liveReport.assignedTo == profile.name ||
                  liveReport.assignedWorkerName == profile.name);
          final canSubmit =
              isAssignedWorker &&
              FirestoreService.canSubmitForVerification(currentStatus);
          return SingleChildScrollView(
            padding: const EdgeInsets.all(20),
            child: Card(
              child: Padding(
                padding: const EdgeInsets.all(20),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Report: ${widget.report.id}',
                      style: Theme.of(context).textTheme.titleLarge,
                    ),
                    const SizedBox(height: 8),
                    Text(
                      widget.report.description,
                      style: Theme.of(context).textTheme.bodyMedium,
                    ),
                    const SizedBox(height: 8),
                    Text(
                      'Current Status: $currentStatus',
                      style: TextStyle(
                        color: currentStatus == 'Submitted for verification'
                            ? Colors.orange
                            : Colors.grey,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      'Assigned to: ${liveReport.assignedWorkerName ?? 'Unassigned'}',
                      style: TextStyle(color: Colors.grey[600]),
                    ),
                    const Divider(height: 32),

                    if (canSubmit) ...[
                      const Text(
                        'Completion Evidence',
                        style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w800,
                          color: Colors.teal,
                        ),
                      ),
                      const SizedBox(height: 8),
                      TextField(
                        controller: _noteController,
                        maxLines: 3,
                        decoration: const InputDecoration(
                          hintText: 'Enter completion note',
                          border: OutlineInputBorder(),
                          labelText: 'Completion Note',
                        ),
                      ),
                      const SizedBox(height: 12),
                      const Text(
                        'Add before/after photos with your completion note for admin review.',
                        style: TextStyle(
                          fontSize: 12,
                          color: Colors.grey,
                          fontStyle: FontStyle.italic,
                        ),
                      ),
                      const SizedBox(height: 8),
                      _buildPhotoOption(
                        context,
                        'Add Before Photo',
                        Icons.photo_outlined,
                        _beforePhoto != null,
                        () => _pickPhoto(true),
                        _beforePhoto == null
                            ? 'No before photo added'
                            : 'Before photo added',
                      ),
                      const SizedBox(height: 8),
                      _buildPhotoOption(
                        context,
                        'Add After Photo',
                        Icons.photo_library,
                        _afterPhoto != null,
                        () => _pickPhoto(false),
                        _afterPhoto == null
                            ? 'No after photo added'
                            : 'After photo added',
                      ),
                      const SizedBox(height: 20),

                      // Submit button.
                      SizedBox(
                        width: double.infinity,
                        height: 54,
                        child: ElevatedButton.icon(
                          onPressed: _submitting
                              ? null
                              : () => _submitVerification(context),
                          icon: _submitting
                              ? const CircularProgressIndicator(
                                  color: Colors.white,
                                  strokeWidth: 2,
                                )
                              : const Icon(Icons.send),
                          label: _submitting
                              ? const Text('Submitting...')
                              : const Text('Submit for Verification'),
                          style: ElevatedButton.styleFrom(
                            backgroundColor: Colors.teal,
                            padding: const EdgeInsets.symmetric(vertical: 16),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(8),
                            ),
                          ),
                        ),
                      ),
                    ] else ...[
                      Text(
                        isAssignedWorker
                            ? 'This task cannot be submitted from '
                                  '"$currentStatus" status. Accept the task first, '
                                  'then submit the completed work.'
                            : 'You are not authorized to submit verification '
                                  'for this report.',
                        style: const TextStyle(
                          color: Colors.red,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        isAssignedWorker
                            ? 'If you already submitted it, admin verification '
                                  'is pending.'
                            : 'This report is not assigned to you.',
                        style: TextStyle(color: Colors.grey[600]),
                      ),
                    ],
                  ],
                ),
              ),
            ),
          );
        },
      ),
    );
  }

  Widget _buildPhotoOption(
    BuildContext context,
    String label,
    IconData icon,
    bool hasPhoto,
    VoidCallback onTap,
    String emptyMessage,
  ) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Container(
        decoration: BoxDecoration(
          border: Border.all(
            color: hasPhoto ? Colors.green : Colors.grey,
            width: 1,
          ),
          borderRadius: BorderRadius.circular(8),
        ),
        child: Material(
          color: Colors.transparent,
          child: InkWell(
            borderRadius: BorderRadius.circular(8),
            onTap: onTap,
            child: Container(
              padding: const EdgeInsets.all(16),
              child: Row(
                children: [
                  Icon(icon, color: hasPhoto ? Colors.green : Colors.grey),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      hasPhoto ? '$label (Added)' : label,
                      style: TextStyle(
                        fontWeight: FontWeight.w600,
                        color: hasPhoto ? Colors.green : Colors.grey,
                      ),
                    ),
                  ),
                  if (hasPhoto)
                    const Icon(Icons.check_circle, color: Colors.green)
                  else
                    const Icon(Icons.add_a_photo_outlined, color: Colors.grey),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Future<void> _submitVerification(BuildContext context) async {
    if (_submitting) return;
    setState(() => _submitting = true);
    final profile = UserProfileStore.instance.profile;
    final currentUid = FirebaseAuth.instance.currentUser?.uid ?? '';
    final note = _noteController.text.trim();
    try {
      await FirestoreService.instance.updateReportStatus(
        reportId: widget.report.id,
        newStatus: 'Submitted for verification',
        changedByUid: currentUid,
        changedByName: profile.name,
        note: note.isNotEmpty ? note : 'Work submitted for verification',
      );
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Work submitted for admin verification.')),
      );
      Navigator.pop(context);
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(FirestoreService.friendlyError(error))),
      );
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }
}
