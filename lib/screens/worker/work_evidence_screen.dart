import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:firebase_auth/firebase_auth.dart';

import '../../models/local_issue_report.dart';
import '../../services/firestore_service.dart';
import '../../services/user_profile_store.dart';
import '../../theme/app_palette.dart';
import '../../widgets/theme_toggle_button.dart';

/// Worker submits completion evidence (before/after photos) for a task.
class WorkEvidenceScreen extends StatefulWidget {
  final LocalIssueReport report;

  const WorkEvidenceScreen({super.key, required this.report});

  @override
  State<WorkEvidenceScreen> createState() => _WorkEvidenceScreenState();
}

class _WorkEvidenceScreenState extends State<WorkEvidenceScreen> {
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
    final currentStatus = widget.report.status;

    final canSubmit =
        profile.isWorker &&
        (widget.report.assignedTo == currentUid ||
            widget.report.assignedTo == profile.name ||
            widget.report.assignedWorkerName == profile.name);

    final canEvidence =
        currentStatus == 'Accepted' ||
        currentStatus == 'In progress' ||
        currentStatus == 'Assigned';

    String? errorMessage;

    if (!canEvidence) {
      errorMessage =
          'Evidence cannot be submitted from the current status: $currentStatus';
    } else if (!canSubmit) {
      errorMessage =
          'You are not authorized to submit evidence for this report.';
    }

    final List<Widget> evidenceChildren = [];

    if (canEvidence && canSubmit && errorMessage == null) {
      evidenceChildren.add(
        const Text(
          'Completion Note',
          style: TextStyle(
            fontSize: 16,
            fontWeight: FontWeight.w800,
            color: Colors.amber,
          ),
        ),
      );

      evidenceChildren.add(const SizedBox(height: 8));

      evidenceChildren.add(
        TextField(
          controller: _noteController,
          maxLines: 3,
          decoration: const InputDecoration(
            hintText: 'Enter completion note',
            border: OutlineInputBorder(),
            labelText: 'Completion Note',
          ),
        ),
      );

      evidenceChildren.add(const SizedBox(height: 12));

      evidenceChildren.add(
        const Text(
          'Completion Evidence',
          style: TextStyle(
            fontSize: 12,
            color: Colors.grey,
            fontStyle: FontStyle.italic,
          ),
        ),
      );

      evidenceChildren.add(const SizedBox(height: 8));

      evidenceChildren.add(
        _buildPhotoOptionUi(
          context,
          'Add Before Photo',
          Icons.photo_outlined,
          _beforePhoto != null,
          () => _pickPhoto(true),
        ),
      );

      evidenceChildren.add(const SizedBox(height: 8));

      evidenceChildren.add(
        _buildPhotoOptionUi(
          context,
          'Add After Photo',
          Icons.image_outlined,
          _afterPhoto != null,
          () => _pickPhoto(false),
        ),
      );

      evidenceChildren.add(const SizedBox(height: 20));

      evidenceChildren.add(
        SizedBox(
          width: double.infinity,
          height: 54,
          child: ElevatedButton.icon(
            onPressed: _submitting ? null : () => _submitEvidence(context),
            icon: _submitting
                ? const SizedBox(
                    width: 20,
                    height: 20,
                    child: CircularProgressIndicator(
                      color: Colors.white,
                      strokeWidth: 2,
                    ),
                  )
                : const Icon(Icons.save),
            label: _submitting
                ? const Text('Submitting...')
                : const Text('Submit Evidence for Verification'),
            style: ElevatedButton.styleFrom(
              backgroundColor: context.palette.primary,
              padding: const EdgeInsets.symmetric(vertical: 16),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(8),
              ),
            ),
          ),
        ),
      );
    }

    return Scaffold(
      appBar: AppBar(
        title: const Text('Submit Completion Evidence'),
        actions: const [ThemeToggleButton()],
      ),
      body: SingleChildScrollView(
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
                  'Current Status: ${widget.report.status}',
                  style: TextStyle(
                    color: currentStatus == 'Submitted for verification'
                        ? Colors.orange
                        : Colors.grey,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  'Assigned to: ${widget.report.assignedWorkerName ?? 'Unassigned'}',
                  style: const TextStyle(color: Color(0xFF9E9D24)),
                ),
                const Divider(height: 32),

                if (errorMessage != null)
                  Text(
                    errorMessage,
                    style: const TextStyle(
                      color: Colors.red,
                      fontWeight: FontWeight.w600,
                    ),
                  ),

                if (canEvidence && canSubmit && errorMessage == null)
                  ...evidenceChildren,
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildPhotoOptionUi(
    BuildContext context,
    String label,
    IconData icon,
    bool hasPhoto,
    VoidCallback onTap,
  ) {
    return Container(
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
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Row(
              children: [
                Icon(icon, color: hasPhoto ? Colors.green : Colors.grey),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    hasPhoto ? '$label (Photo added)' : label,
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
    );
  }

  Future<void> _submitEvidence(BuildContext context) async {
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
        note: note.isNotEmpty
            ? note
            : 'Completion evidence submitted by worker',
      );
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Completion evidence recorded and submitted for verification.',
          ),
        ),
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
