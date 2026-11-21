import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';

import '../../models/local_issue_report.dart';
import '../../services/demo_civic_store.dart';
import '../../services/user_profile_store.dart';
import '../../theme/app_palette.dart';
import '../../widgets/theme_toggle_button.dart';
import 'submit_work_verification_screen.dart';

/// Worker submits before/after work photos and a completion note.
///
/// Uses [ImagePicker] for gallery/camera selection (works on Android, iOS and
/// web via the browser file picker). Selected images are shown as previews
/// with validation before submission.
class WorkEvidenceScreen extends StatefulWidget {
  const WorkEvidenceScreen({super.key, required this.report});

  final LocalIssueReport report;

  @override
  State<WorkEvidenceScreen> createState() => _WorkEvidenceScreenState();
}

class _WorkEvidenceScreenState extends State<WorkEvidenceScreen> {
  final ImagePicker _picker = ImagePicker();
  final _noteController = TextEditingController();

  Uint8List? _beforePhoto;
  Uint8List? _afterPhoto;
  bool _submitting = false;

  @override
  void initState() {
    super.initState();
    _beforePhoto = widget.report.beforePhotoBytes;
    _afterPhoto = widget.report.afterPhotoBytes;
    _noteController.text = widget.report.completionNote ?? '';
  }

  @override
  void dispose() {
    _noteController.dispose();
    super.dispose();
  }

  Future<void> _pickImage({required bool isBefore}) async {
    final XFile? image = await _picker.pickImage(
      source: ImageSource.gallery,
      imageQuality: 85,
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
  }

  Future<void> _pickCamera({required bool isBefore}) async {
    final XFile? image = await _picker.pickImage(
      source: ImageSource.camera,
      imageQuality: 85,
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
  }

  void _removePhoto(bool isBefore) {
    setState(() {
      if (isBefore) {
        _beforePhoto = null;
      } else {
        _afterPhoto = null;
      }
    });
  }

  void _showPhotoOptions({required bool isBefore}) {
    showModalBottomSheet(
      context: context,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(16)),
      ),
      builder: (context) {
        final colors = context.palette;
        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                ListTile(
                  leading: Icon(Icons.photo_library_outlined, color: colors.primary),
                  title: const Text('Pick from Gallery'),
                  onTap: () {
                    Navigator.pop(context);
                    _pickImage(isBefore: isBefore);
                  },
                ),
                ListTile(
                  leading: Icon(Icons.camera_alt_outlined, color: colors.primary),
                  title: const Text('Take from Camera'),
                  onTap: () {
                    Navigator.pop(context);
                    _pickCamera(isBefore: isBefore);
                  },
                ),
                if ((isBefore ? _beforePhoto : _afterPhoto) != null)
                  ListTile(
                    leading: Icon(Icons.delete_outline, color: colors.error),
                    title: const Text('Remove Photo'),
                    onTap: () {
                      Navigator.pop(context);
                      _removePhoto(isBefore);
                    },
                  ),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _photoPreview(String label, Uint8List? bytes, bool isBefore) {
    final colors = context.palette;
    if (bytes == null) {
      return Card(
        child: InkWell(
          borderRadius: BorderRadius.circular(14),
          onTap: () => _showPhotoOptions(isBefore: isBefore),
          child: Padding(
            padding: const EdgeInsets.all(20),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(
                  Icons.add_a_photo_outlined,
                  size: 40,
                  color: colors.primary,
                ),
                const SizedBox(height: 10),
                Text(
                  'Add $label photo',
                  style: TextStyle(
                    fontWeight: FontWeight.w700,
                    color: colors.textPrimary,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  'Gallery or Camera',
                  style: TextStyle(fontSize: 12, color: colors.textSecondary),
                ),
              ],
            ),
          ),
        ),
      );
    }
    return Card(
      child: Stack(
        children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(14),
            child: Image.memory(bytes, fit: BoxFit.cover, width: double.infinity, height: 200),
          ),
          Positioned(
            top: 8,
            right: 8,
            child: Container(
              decoration: BoxDecoration(
                color: Colors.black54,
                borderRadius: BorderRadius.circular(8),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  IconButton(
                    icon: const Icon(Icons.edit, color: Colors.white, size: 20),
                    onPressed: () => _showPhotoOptions(isBefore: isBefore),
                    tooltip: 'Change $label photo',
                  ),
                  IconButton(
                    icon: const Icon(Icons.delete_outline, color: Colors.white, size: 20),
                    onPressed: () => _removePhoto(isBefore),
                    tooltip: 'Remove $label photo',
                  ),
                ],
              ),
            ),
          ),
          Positioned(
            bottom: 8,
            left: 8,
            child: Container(
              decoration: BoxDecoration(
                color: Colors.black54,
                borderRadius: BorderRadius.circular(8),
              ),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                child: Text(
                  label,
                  style: const TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.w700,
                    fontSize: 13,
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _submit() async {
    final note = _noteController.text.trim();
    if (note.length < 8) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Please add a completion note of at least 8 characters.'),
        ),
      );
      return;
    }

    setState(() => _submitting = true);

    DemoCivicStore.instance.submitCompletionEvidence(
      widget.report,
      note,
      beforePhoto: _beforePhoto,
      afterPhoto: _afterPhoto,
      actor: UserProfileStore.instance.profile.name,
    );

    if (!mounted) return;
    setState(() => _submitting = false);

    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Completion evidence saved.')),
    );

    if (!mounted) return;
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => SubmitWorkVerificationScreen(report: widget.report),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.palette;
    return Scaffold(
      appBar: AppBar(
        title: const Text('Work Evidence'),
        actions: const [ThemeToggleButton()],
      ),
      body: AnimatedBuilder(
        animation: DemoCivicStore.instance,
        builder: (context, _) {
          final store = DemoCivicStore.instance;
          final current = store.reports.firstWhere(
            (r) => r.id == widget.report.id,
            orElse: () => widget.report,
          );

          final profile = UserProfileStore.instance.profile;
          final isAssigned = current.assignedTo == profile.name ||
              current.assignedWorkerName == profile.name;

          if (!isAssigned) {
            return _NotAssignedScreen(report: current);
          }

          return ListView(
            padding: const EdgeInsets.all(18),
            children: [
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Task',
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w800,
                          letterSpacing: 1,
                          color: colors.primary,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        current.description,
                        style: Theme.of(context).textTheme.titleLarge?.copyWith(
                              fontWeight: FontWeight.w800,
                              color: colors.textPrimary,
                            ),
                      ),
                      const SizedBox(height: 12),
                      _DetailRow(
                        icon: Icons.departure_board_outlined,
                        label: 'Status',
                        value: current.status,
                      ),
                      _DetailRow(
                        icon: Icons.person_outline,
                        label: 'Assigned To',
                        value: current.assignedWorkerName ?? current.assignedTo ?? 'Unassigned',
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 18),
              Text(
                'Before-work photo',
                style: Theme.of(context).textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.w800,
                      color: colors.textPrimary,
                    ),
              ),
              const SizedBox(height: 8),
              _photoPreview('Before', _beforePhoto, true),
              const SizedBox(height: 16),
              Text(
                'After-work photo',
                style: Theme.of(context).textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.w800,
                      color: colors.textPrimary,
                    ),
              ),
              const SizedBox(height: 8),
              _photoPreview('After', _afterPhoto, false),
              const SizedBox(height: 18),
              Text(
                'Completion description *',
                style: Theme.of(context).textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.w800,
                      color: colors.textPrimary,
                    ),
              ),
              const SizedBox(height: 8),
              TextField(
                controller: _noteController,
                minLines: 4,
                maxLines: 6,
                decoration: const InputDecoration(
                  labelText: 'Describe the work performed',
                  hintText: 'What was fixed, replaced, or cleaned?',
                ),
              ),
              const SizedBox(height: 18),
              Text(
                'Completion date: ${_formatDate(DateTime.now())}',
                style: TextStyle(
                  fontSize: 13,
                  color: colors.textMuted,
                  fontWeight: FontWeight.w600,
                ),
              ),
              const SizedBox(height: 24),
              SizedBox(
                width: double.infinity,
                height: 52,
                child: FilledButton(
                  onPressed: _submitting ? null : _submit,
                  child: _submitting
                      ? const SizedBox(
                          height: 20,
                          width: 20,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : const Text('Save Completion Evidence'),
                ),
              ),
              const SizedBox(height: 10),
              _InfoBox(
                title: 'Next step',
                icon: Icons.arrow_forward_outlined,
                color: colors.info,
                children: const [
                  'After saving evidence, go to “Submit for Admin Verification”',
                  'to send your completed work to the admin for review.',
                ],
              ),
            ],
          );
        },
      ),
    );
  }

  String _formatDate(DateTime dt) =>
      '${dt.day}/${dt.month}/${dt.year} ${dt.hour.toString().padLeft(2, '0')}:${dt.minute.toString().padLeft(2, '0')}';
}

class _DetailRow extends StatelessWidget {
  final IconData icon;
  final String label;
  final String value;

  const _DetailRow({
    required this.icon,
    required this.label,
    required this.value,
  });

  @override
  Widget build(BuildContext context) {
    final colors = context.palette;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, color: colors.primary, size: 20),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  label,
                  style: TextStyle(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w700,
                    color: colors.textMuted,
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  value,
                  style: TextStyle(
                    fontSize: 14,
                    color: colors.textPrimary,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _InfoBox extends StatelessWidget {
  final String title;
  final IconData icon;
  final Color color;
  final List<String> children;

  const _InfoBox({
    required this.title,
    required this.icon,
    required this.color,
    required this.children,
  });

  @override
  Widget build(BuildContext context) {
    final colors = context.palette;
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(icon, color: color),
                const SizedBox(width: 8),
                Text(
                  title,
                  style: TextStyle(
                    fontWeight: FontWeight.w800,
                    color: colors.textPrimary,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            ...children.map(
              (c) => Padding(
                padding: const EdgeInsets.only(bottom: 6),
                child: Text(
                  '• $c',
                  style: TextStyle(
                    fontSize: 13.5,
                    color: colors.textSecondary,
                    height: 1.5,
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _NotAssignedScreen extends StatelessWidget {
  final LocalIssueReport report;

  const _NotAssignedScreen({required this.report});

  @override
  Widget build(BuildContext context) {
    final colors = context.palette;
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(28),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.person_off_outlined, size: 56, color: colors.error),
            const SizedBox(height: 16),
            Text(
              'Not assigned to you',
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.titleLarge?.copyWith(
                    fontWeight: FontWeight.w800,
                    color: colors.textPrimary,
                  ),
            ),
            const SizedBox(height: 8),
            Text(
              'You can only add evidence for tasks assigned to your account.',
              textAlign: TextAlign.center,
              style: TextStyle(color: colors.textSecondary),
            ),
            const SizedBox(height: 24),
            SizedBox(
              width: double.infinity,
              height: 50,
              child: ElevatedButton(
                onPressed: () => Navigator.pop(context),
                child: const Text('Back'),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
