import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';

import '../../models/local_issue_report.dart';
import '../../services/user_profile_store.dart';
import '../../services/firestore_service.dart';
import '../../services/auth_service.dart';
import '../../theme/app_palette.dart';
import '../auth/login_screen.dart';

class WorkerProfileScreen extends StatefulWidget {
  const WorkerProfileScreen({super.key});

  @override
  State<WorkerProfileScreen> createState() => _WorkerProfileScreenState();
}

class _WorkerProfileScreenState extends State<WorkerProfileScreen> {
  final ImagePicker _picker = ImagePicker();

  DateTime _safeDate(dynamic value) {
    if (value is Timestamp) return value.toDate();
    if (value is DateTime) return value;
    if (value is String) return DateTime.tryParse(value) ?? DateTime.now();
    return DateTime.now();
  }

  String? _safeString(dynamic value) {
    if (value == null) return null;
    final s = value.toString().trim();
    return s.isEmpty ? null : s;
  }

  Map<String, dynamic> _safeMap(dynamic value) {
    if (value is Map<String, dynamic>) return value;
    if (value is Map) return Map<String, dynamic>.from(value);
    return <String, dynamic>{};
  }

  LocalIssueReport _reportFromDoc(DocumentSnapshot doc) {
    final data = _safeMap(doc.data());
    final location = _safeMap(data['location']);
    final assignedWorkerId =
        _safeString(data['assignedWorkerId']) ?? _safeString(data['assignedTo']);

    return LocalIssueReport(
      id: _safeString(data['reportId']) ?? doc.id,
      category: _safeString(data['category']) ?? 'Uncategorized',
      description: _safeString(data['description']) ?? '',
      address: _safeString(location['address'] ?? data['address']) ??
          'Address not available',
      createdAt: _safeDate(data['createdAt']),
      status: _safeString(data['status']) ?? 'Reported',
      assignedTo: assignedWorkerId,
      assignedWorkerName: _safeString(data['assignedWorkerName']) ??
          (assignedWorkerId != null ? 'Worker' : null),
      department: _safeString(data['departmentId'] ?? data['department']),
      priority: _safeString(data['priority']),
      completionNote: _safeString(data['completionNote']),
      completedAt:
          data['completedAt'] != null ? _safeDate(data['completedAt']) : null,
      verifiedBy: _safeString(data['verifiedBy']),
      verifiedAt:
          data['verifiedAt'] != null ? _safeDate(data['verifiedAt']) : null,
      rejectionReason: _safeString(data['rejectionReason']),
      citizenName: _safeString(data['citizenName']),
      citizenEmail: _safeString(data['citizenEmail']),
      citizenId: _safeString(data['citizenId']),
    );
  }

  Future<void> _pickFromGallery() async {
    try {
      final XFile? image =
          await _picker.pickImage(source: ImageSource.gallery);

      if (image == null) return;

      final bytes = await image.readAsBytes();

      if (!mounted) return;

      UserProfileStore.instance.updateProfile(imageBytes: bytes);
    } catch (e) {
      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Could not select image: $e')),
      );
    }
  }

  Future<void> _pickFromCamera() async {
    try {
      final XFile? image =
          await _picker.pickImage(source: ImageSource.camera);

      if (image == null) return;

      final bytes = await image.readAsBytes();

      if (!mounted) return;

      UserProfileStore.instance.updateProfile(imageBytes: bytes);
    } catch (e) {
      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Could not open camera: $e')),
      );
    }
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
                  leading: Icon(
                    Icons.photo_library_outlined,
                    color: colors.primary,
                  ),
                  title: const Text('Pick from Gallery'),
                  onTap: () {
                    Navigator.pop(context);
                    _pickFromGallery();
                  },
                ),
                ListTile(
                  leading: Icon(
                    Icons.camera_alt_outlined,
                    color: colors.primary,
                  ),
                  title: const Text('Take from Camera'),
                  onTap: () {
                    Navigator.pop(context);
                    _pickFromCamera();
                  },
                ),
                if (UserProfileStore.instance.profile.imageBytes != null)
                  ListTile(
                    leading: Icon(
                      Icons.delete_outline,
                      color: colors.error,
                    ),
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

    if (shouldLogout != true || !mounted) return;

    try {
      await AuthService.instance.logout();

      if (!mounted) return;

      Navigator.pushAndRemoveUntil(
        context,
        MaterialPageRoute(
          builder: (_) => const LoginScreen(),
        ),
        (route) => false,
      );
    } catch (e) {
      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Logout failed: $e')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final String? userId = FirebaseAuth.instance.currentUser?.uid;

    final Stream<QuerySnapshot> workerTasksStream = userId != null
        ? FirestoreService.instance.getReportsByWorker(userId)
        : const Stream<QuerySnapshot>.empty();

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
          final profile = UserProfileStore.instance.profile;
          final isAuthorized = profile.canAccessWorkerScreens;

          if (!isAuthorized) {
            return const _NotAuthorizedScreen();
          }

          return StreamBuilder<QuerySnapshot>(
            stream: workerTasksStream,
            builder: (context, snapshot) {
              if (snapshot.hasError) {
                return const _EmptyState(
                  icon: Icons.error_outlined,
                  title: 'Error loading tasks',
                  detail: 'Could not load worker tasks. Please try again.',
                );
              }

              if (snapshot.connectionState == ConnectionState.waiting) {
                return const _EmptyState(
                  icon: Icons.autorenew,
                  title: 'Loading tasks...',
                  detail: 'Fetching your completed task history.',
                );
              }

              final docs = snapshot.data?.docs ?? [];
              final allWorkerReports = docs.map(_reportFromDoc).toList();

              // Filter for tasks submitted for verification or resolved
              final completedTasks = allWorkerReports.where((r) {
                return r.status == 'Submitted for verification' ||
                    r.status == 'Resolved';
              }).toList();

              completedTasks.sort((a, b) => b.createdAt.compareTo(a.createdAt));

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
                          backgroundColor:
                              context.palette.primaryContainer,
                          backgroundImage: profile.imageBytes != null
                              ? MemoryImage(profile.imageBytes!)
                              : const AssetImage('assets/profile.jpg'),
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
                                color: context.palette.surface,
                                width: 2,
                              ),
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
                  if (completedTasks.isEmpty)
                    const _EmptyState(
                      icon: Icons.task_outlined,
                      title: 'No completed tasks yet',
                      detail:
                          'Completed and verified tasks will appear here.',
                    )
                  else
                    ...completedTasks
                        .map((report) => _HistoryTile(report: report)),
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
                        side: BorderSide(
                          color: context.palette.error,
                        ),
                      ),
                    ),
                  ),
                ],
              );
            },
          );
        },
      ),
    );
  }
}

class _NotAuthorizedScreen extends StatelessWidget {
  const _NotAuthorizedScreen();

  @override
  Widget build(BuildContext context) {
    final colors = context.palette;

    return Center(
      child: Padding(
        padding: const EdgeInsets.all(28),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              Icons.lock_outline,
              size: 56,
              color: colors.error,
            ),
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
              Icon(
                icon,
                size: 48,
                color: context.palette.primary,
              ),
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
                style: TextStyle(
                  color: context.palette.textSecondary,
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
          child: const Icon(
            Icons.check_circle,
            color: Colors.green,
            size: 20,
          ),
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
              style: TextStyle(
                color: colors.textSecondary,
                fontSize: 12.5,
              ),
            ),
            if (report.completionNote != null)
              Text(
                report.completionNote!,
                style: TextStyle(
                  color: colors.textMuted,
                  fontSize: 12,
                ),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
          ],
        ),
        trailing: const Icon(
          Icons.check_circle,
          color: Colors.green,
        ),
      ),
    );
  }
}
