import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';

import '../../models/local_issue_report.dart';
import '../../services/demo_civic_store.dart';
import '../../services/user_profile_store.dart';
import '../../theme/app_palette.dart';
import '../../widgets/theme_toggle_button.dart';
import '../auth/login_screen.dart';

/// Worker profile with task history and statistics.
///
/// Shares the same profile image (UserProfileStore) as the Worker Dashboard
/// and navigation drawer. Profile picture can be changed via gallery or camera.
class WorkerProfileScreen extends StatefulWidget {
  const WorkerProfileScreen({super.key});

  @override
  State<WorkerProfileScreen> createState() => _WorkerProfileScreenState();
}

class _WorkerProfileScreenState extends State<WorkerProfileScreen> {
  final ImagePicker _picker = ImagePicker();

  Future<void> _pickFromGallery() async {
    final XFile? image = await _picker.pickImage(source: ImageSource.gallery);
    if (image == null) return;
    final bytes = await image.readAsBytes();
    if (!mounted) return;
    UserProfileStore.instance.updateProfile(imageBytes: bytes);
  }

  Future<void> _pickFromCamera() async {
    try {
      final XFile? image = await _picker.pickImage(source: ImageSource.camera);
      if (image != null) {
        final bytes = await image.readAsBytes();
        if (!mounted) return;
        UserProfileStore.instance.updateProfile(imageBytes: bytes);
        return;
      }
    } catch (_) {
      // Fallback to gallery hardware/permission unavailable
    }
    final XFile? image = await _picker.pickImage(source: ImageSource.gallery);
    if (image == null) return;
    final bytes = await image.readAsBytes();
    if (!mounted) return;
    UserProfileStore.instance.updateProfile(imageBytes: bytes);
  }

  void _removePhoto() {
    UserProfileStore.instance.updateProfile(clearImage: true);
  }

  void _showPhotoOptions() {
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
                    _pickFromGallery();
                  },
                ),
                ListTile(
                  leading: Icon(Icons.camera_alt_outlined, color: colors.primary),
                  title: const Text('Take from Camera'),
                  onTap: () {
                    Navigator.pop(context);
                    _pickFromCamera();
                  },
                ),
                if (UserProfileStore.instance.profile.imageBytes != null)
                  ListTile(
                    leading: Icon(Icons.delete_outline, color: colors.error),
                    title: const Text('Remove Photo'),
                    onTap: () {
                      Navigator.pop(context);
                      _removePhoto();
                    },
                  ),
              ],
            ),
          ),
        );
      },
    );
  }

  Future<void> _logout() async {
    final shouldLogout = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Logout'),
        content: const Text('Are you sure you want to logout?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Logout'),
          ),
        ],
      ),
    );
    if (shouldLogout == true && mounted) {
      // Reset profile to default citizen role on logout.
      UserProfileStore.instance.updateProfile(
        name: 'CivicPulse Citizen',
        email: 'citizen@civicpulse.app',
        phone: '+91 XXXXX XXXXX',
        role: 'Citizen',
        workerApproved: false,
        adminAuthorized: false,
        department: null,
        clearImage: true,
      );
      Navigator.pushAndRemoveUntil(
        context,
        MaterialPageRoute(builder: (_) => const LoginScreen()),
        (route) => false,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final profile = UserProfileStore.instance.profile;
    final isAuthorized = profile.canAccessWorkerScreens;
    final canPop = ModalRoute.of(context)?.canPop ?? false;

    return Scaffold(
      appBar: canPop
          ? AppBar(
              title: const Text('Worker Profile'),
              actions: [
                IconButton(
                  icon: const Icon(Icons.logout),
                  tooltip: 'Logout',
                  onPressed: _logout,
                ),
              ],
            )
          : null,
      body: AnimatedBuilder(
        animation: UserProfileStore.instance,
        builder: (context, _) {
          if (!isAuthorized) {
            return _NotAuthorizedScreen();
          }

          final store = DemoCivicStore.instance;
          final workerTasks = store.tasksForDepartment(
            profile.department ?? 'Unassigned',
          );
          final history = workerTasks.where(
            (r) => r.status == 'Resolved' || r.completionNote != null,
          ).toList()..sort((a, b) =>
              (b.completedAt ?? b.createdAt)
                  .compareTo(a.completedAt ?? a.createdAt));

          return ListView(
            padding: const EdgeInsets.all(20),
            children: [
              GestureDetector(
                onTap: _showPhotoOptions,
                child: Stack(
                  alignment: Alignment.center,
                  children: [
                    CircleAvatar(
                      radius: 44,
                      backgroundColor: context.palette.primaryContainer,
                      backgroundImage: profile.imageBytes != null
                          ? MemoryImage(profile.imageBytes!)
                          : const AssetImage('assets/profile.jpg'),
                      child: null,
                    ),
                    Positioned(
                      bottom: 0,
                      right: MediaQuery.of(context).size.width / 2 - 50,
                      child: Container(
                        padding: const EdgeInsets.all(6),
                        decoration: BoxDecoration(
                          color: context.palette.primary,
                          shape: BoxShape.circle,
                          border: Border.all(
                              color: context.palette.surface, width: 2),
                        ),
                        child: Icon(
                          Icons.camera_alt,
                          size: 16,
                          color: context.palette.onPrimary,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 16),
              Text(
                profile.name,
                textAlign: TextAlign.center,
                style: Theme.of(context).textTheme.titleLarge,
              ),
              const SizedBox(height: 4),
              Text(
                profile.email.isEmpty ? 'Add Email' : profile.email,
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: Theme.of(context).colorScheme.onSurfaceVariant,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                'Worker · ${profile.department ?? 'Department not assigned'}',
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: context.palette.textSecondary,
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                ),
              ),
              const SizedBox(height: 24),
              Text(
                'Completed Task History',
                style: Theme.of(context).textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.w800,
                      color: context.palette.textPrimary,
                    ),
              ),
              const SizedBox(height: 10),
              if (history.isEmpty)
                _EmptyState(
                  icon: Icons.task_outlined,
                  title: 'No completed tasks yet',
                  detail: 'Completed and verified tasks will appear here.',
                )
              else
                ...history.map((r) => _HistoryTile(report: r)),
              const SizedBox(height: 22),
              SizedBox(
                width: double.infinity,
                height: 50,
                child: OutlinedButton.icon(
                  onPressed: _logout,
                  icon: const Icon(Icons.logout),
                  label: const Text('Logout'),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: context.palette.error,
                    side: BorderSide(color: context.palette.error),
                  ),
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}

class _NotAuthorizedScreen extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    final colors = context.palette;
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(28),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.lock_outline, size: 56, color: colors.error),
            const SizedBox(height: 16),
            Text(
              'Worker access not authorized',
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.titleLarge?.copyWith(
                    fontWeight: FontWeight.w800,
                    color: colors.textPrimary,
                  ),
              ),
            const SizedBox(height: 8),
            Text(
              'Your worker account is awaiting admin approval.',
              textAlign: TextAlign.center,
              style: TextStyle(color: colors.textSecondary),
              ),
            ],
          ),
        ),
      );
  }
}

class _StatCard extends StatelessWidget {
  final String value;
  final String label;
  final IconData icon;
  final Color color;

  const _StatCard({
    required this.value,
    required this.label,
    required this.icon,
    required this.color,
  });

  @override
  Widget build(BuildContext context) => Card(
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(icon, color: color, size: 20),
              const SizedBox(height: 6),
              Text(
                value,
                style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                      fontWeight: FontWeight.w800,
                      color: color,
                    ),
              ),
              const SizedBox(height: 2),
              Text(
                label,
                style: TextStyle(
                  fontSize: 11,
                  color: context.palette.textSecondary,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
        ),
      );
}

class _HistoryTile extends StatelessWidget {
  final LocalIssueReport report;

  const _HistoryTile({required this.report});

  @override
  Widget build(BuildContext context) {
    final colors = context.palette;
    return Card(
      margin: const EdgeInsets.only(bottom: 8),
      child: ListTile(
        leading: CircleAvatar(
          backgroundColor: colors.successContainer,
          child: const Icon(Icons.check_circle, color: Colors.green, size: 20),
        ),
        title: Text(
          report.description,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: const TextStyle(fontWeight: FontWeight.w600),
        ),
        subtitle: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              '${report.id} · ${report.category}',
              style: TextStyle(color: colors.textSecondary, fontSize: 12.5),
            ),
            if (report.completionNote != null)
              Text(
                report.completionNote!,
                style: TextStyle(color: colors.textMuted, fontSize: 12),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
          ],
        ),
        trailing: const Icon(Icons.check_circle, color: Colors.green),
      ),
    );
  }
}

class _EmptyState extends StatelessWidget {
  final IconData icon;
  final String title;
  final String detail;

  const _EmptyState({
    required this.icon,
    required this.title,
    required this.detail,
  });

  @override
  Widget build(BuildContext context) => Center(
        child: Padding(
          padding: const EdgeInsets.all(28),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(icon, size: 48, color: context.palette.primary),
              const SizedBox(height: 12),
              Text(
                title,
                style: Theme.of(context).textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.w800,
                      color: context.palette.textPrimary,
                    ),
              ),
              const SizedBox(height: 6),
              Text(
                detail,
                textAlign: TextAlign.center,
                style: TextStyle(color: context.palette.textSecondary),
              ),
            ],
          ),
        ),
      );
}
