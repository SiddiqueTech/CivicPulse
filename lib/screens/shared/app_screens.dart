import 'dart:async';

import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

import '../../models/local_issue_report.dart';
import '../../services/demo_civic_store.dart';
import '../../services/user_profile_store.dart';
import '../../services/auth_service.dart';
import '../../services/firestore_service.dart';
import '../../theme/app_palette.dart';
import '../auth/login_screen.dart';
import '../citizen/edit_profile_screen.dart';
import '../settings/settings_screen.dart';

class _EmptyState extends StatelessWidget {
  const _EmptyState({
    required this.icon,
    required this.title,
    required this.detail,
  });

  final IconData icon;
  final String title;
  final String detail;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(28),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 84,
              height: 84,
              decoration: BoxDecoration(
                color: context.palette.primaryContainer,
                shape: BoxShape.circle,
              ),
              child: Icon(icon, size: 40, color: context.palette.primary),
            ),
            const SizedBox(height: 12),
            Text(
              title,
              textAlign: TextAlign.center,
              style: Theme.of(
                context,
              ).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 6),
            Text(
              detail,
              textAlign: TextAlign.center,
              style: TextStyle(
                color: Theme.of(context).colorScheme.onSurfaceVariant,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _InfoCard extends StatelessWidget {
  const _InfoCard({
    required this.label,
    required this.title,
    required this.detail,
  });

  final String label;
  final String title;
  final String detail;

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              label,
              style: TextStyle(
                color: Theme.of(context).colorScheme.primary,
                fontSize: 12,
                fontWeight: FontWeight.w800,
                letterSpacing: .7,
              ),
            ),
            const SizedBox(height: 7),
            Text(
              title,
              style: Theme.of(
                context,
              ).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 5),
            Text(
              detail,
              style: TextStyle(
                color: Theme.of(context).colorScheme.onSurfaceVariant,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _Faq extends StatelessWidget {
  const _Faq({required this.question, required this.answer});

  final String question;
  final String answer;

  @override
  Widget build(BuildContext context) {
    return Card(
      child: ExpansionTile(
        title: Text(question),
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
            child: Text(answer),
          ),
        ],
      ),
    );
  }
}

// ============================================================
// MY REPORTS SCREEN
// ============================================================

class MyReportsScreen extends StatefulWidget {
  const MyReportsScreen({super.key});

  @override
  State<MyReportsScreen> createState() => _MyReportsScreenState();
}

class _MyReportsScreenState extends State<MyReportsScreen> {
  StreamSubscription<QuerySnapshot>? _reportsSubscription;

  List<LocalIssueReport> _reports = [];

  bool _hasStreamError = false;
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    _initFirestoreListener();
  }

  void _initFirestoreListener() {
    _reportsSubscription?.cancel();
    _reportsSubscription = null;

    final user = FirebaseAuth.instance.currentUser;

    if (user == null) {
      if (!mounted) return;

      setState(() {
        _hasStreamError = true;
        _isLoading = false;
      });
      return;
    }

    setState(() {
      _isLoading = true;
      _hasStreamError = false;
    });

    _reportsSubscription = FirestoreService.instance
        .getReportsByCitizen(user.uid)
        .listen(
          (snapshot) {
            if (!mounted) return;

            final reports = <LocalIssueReport>[];

            for (final doc in snapshot.docs) {
              try {
                reports.add(
                  LocalIssueReport.fromFirestore(doc, citizenId: user.uid),
                );
              } catch (error, stackTrace) {
                debugPrint(
                  'Skipping malformed report document ${doc.id}: $error',
                );
                debugPrint('$stackTrace');
              }
            }

            reports.sort((a, b) => b.createdAt.compareTo(a.createdAt));

            if (!mounted) return;

            setState(() {
              _hasStreamError = false;
              _isLoading = false;
              _reports = reports;
            });
          },
          onError: (Object error, StackTrace stackTrace) {
            debugPrint('My reports Firestore stream error: $error');
            debugPrint('$stackTrace');

            if (!mounted) return;

            setState(() {
              _hasStreamError = true;
              _isLoading = false;
            });
          },
        );
  }

  @override
  void dispose() {
    _reportsSubscription?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('My Reports'),
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh),
            tooltip: 'Refresh reports',
            onPressed: _initFirestoreListener,
          ),
        ],
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : _hasStreamError
          ? const _EmptyState(
              icon: Icons.error_outline,
              title: 'Unable to load reports',
              detail: 'Please check your internet connection and try again.',
            )
          : _reports.isEmpty
          ? const _EmptyState(
              icon: Icons.location_city_outlined,
              title: 'No reports yet',
              detail: 'Your submitted reports will show here.',
            )
          : ListView.builder(
              padding: const EdgeInsets.all(16),
              itemCount: _reports.length,
              itemBuilder: (context, index) {
                return _ReportTile(report: _reports[index]);
              },
            ),
    );
  }
}

// ============================================================
// INCIDENT HISTORY
// ============================================================

class IncidentHistoryScreen extends StatelessWidget {
  const IncidentHistoryScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return const _ReportCollection(
      title: 'Incident History',
      resolvedOnly: true,
    );
  }
}

class _ReportCollection extends StatelessWidget {
  const _ReportCollection({required this.title, this.resolvedOnly = false});

  final String title;
  final bool resolvedOnly;

  @override
  Widget build(BuildContext context) {
    final canPop = ModalRoute.of(context)?.canPop ?? false;

    return Scaffold(
      appBar: canPop ? AppBar(title: Text(title)) : null,
      body: AnimatedBuilder(
        animation: DemoCivicStore.instance,
        builder: (context, _) {
          final reports = DemoCivicStore.instance.reports
              .where((r) => !resolvedOnly || r.status == 'Resolved')
              .toList();

          if (reports.isEmpty) {
            return _EmptyState(
              icon: Icons.assignment_outlined,
              title: resolvedOnly
                  ? 'No resolved incidents yet'
                  : 'No reports yet',
              detail: resolvedOnly
                  ? 'Resolved reports will appear in your history.'
                  : 'Reports you submit will appear here.',
            );
          }

          return ListView.separated(
            padding: const EdgeInsets.all(16),
            itemCount: reports.length,
            separatorBuilder: (_, _) => const SizedBox(height: 10),
            itemBuilder: (context, index) {
              return _ReportTile(report: reports[index]);
            },
          );
        },
      ),
    );
  }
}

// ============================================================
// REPORT TILE
// ============================================================

class _ReportTile extends StatelessWidget {
  const _ReportTile({required this.report});

  final LocalIssueReport report;

  @override
  Widget build(BuildContext context) {
    return Card(
      child: ListTile(
        leading: CircleAvatar(
          backgroundColor: context.palette
              .statusColor(report.status)
              .withValues(alpha: 0.15),
          child: Icon(
            Icons.report_outlined,
            color: context.palette.statusColor(report.status),
          ),
        ),
        title: Text(
          report.description,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
        ),
        subtitle: Text(
          '${report.id} · ${report.category} · ${report.status}\n${report.address}',
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
        ),
        isThreeLine: true,
        trailing: const Icon(Icons.chevron_right),
        onTap: () {
          Navigator.push(
            context,
            MaterialPageRoute(
              builder: (_) => ReportTrackingScreen(report: report),
            ),
          );
        },
      ),
    );
  }
}

// ============================================================
// REPORT TRACKING SCREEN
// ============================================================

class ReportTrackingScreen extends StatelessWidget {
  const ReportTrackingScreen({super.key, required this.report});

  final LocalIssueReport report;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Report Status')),
      body: AnimatedBuilder(
        animation: DemoCivicStore.instance,
        builder: (context, _) {
          return ListView(
            padding: const EdgeInsets.all(20),
            children: [
              _InfoCard(
                label: report.id,
                title: report.description,
                detail: report.address,
              ),
              const SizedBox(height: 16),
              _InfoCard(
                label: 'CATEGORY',
                title: report.category,
                detail: 'Status: ${report.status}',
              ),
              const SizedBox(height: 18),
              Text(
                'Status timeline',
                style: Theme.of(context).textTheme.titleMedium,
              ),
              const SizedBox(height: 10),
              for (final step in const [
                'Reported',
                'Verified',
                'Assigned',
                'In progress',
                'Submitted for verification',
                'Resolved',
              ])
                ListTile(
                  dense: true,
                  leading: Icon(
                    step == report.status
                        ? Icons.radio_button_checked
                        : Icons.circle_outlined,
                    color: step == report.status
                        ? context.palette.statusColor(step)
                        : Theme.of(context).colorScheme.outline,
                    size: 22,
                  ),
                  title: Text(
                    step,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontWeight: step == report.status
                          ? FontWeight.w800
                          : FontWeight.w500,
                      color: step == report.status
                          ? context.palette.statusColor(step)
                          : null,
                    ),
                  ),
                ),
              if (report.completionNote != null)
                _InfoCard(
                  label: 'WORKER NOTE',
                  title: report.completionNote!,
                  detail: 'Waiting for admin verification',
                ),
            ],
          );
        },
      ),
    );
  }
}

// ============================================================
// NOTIFICATIONS SCREEN
// ============================================================

class NotificationsScreen extends StatelessWidget {
  const NotificationsScreen({super.key});

  String _formatTime(dynamic value) {
    DateTime? time;
    if (value is Timestamp) time = value.toDate();
    if (value is DateTime) time = value;
    if (time == null) return '';
    final diff = DateTime.now().difference(time);
    if (diff.inMinutes < 1) return 'Just now';
    if (diff.inMinutes < 60) return '${diff.inMinutes}m ago';
    if (diff.inHours < 24) return '${diff.inHours}h ago';
    if (diff.inDays < 7) return '${diff.inDays}d ago';
    return '${time.day}/${time.month}/${time.year}';
  }

  IconData _iconForType(String type) {
    switch (type) {
      case 'new_report':
        return Icons.report_outlined;
      case 'worker_assigned':
        return Icons.assignment_ind_outlined;
      case 'work_submitted':
        return Icons.fact_check_outlined;
      case 'task_declined':
        return Icons.assignment_return_outlined;
      case 'report_resolved':
        return Icons.check_circle_outline;
      case 'report_rejected':
        return Icons.cancel_outlined;
      case 'worker_approved':
        return Icons.verified_outlined;
      case 'worker_rejected':
        return Icons.person_off_outlined;
      default:
        return Icons.campaign_outlined;
    }
  }

  @override
  Widget build(BuildContext context) {
    final uid = FirebaseAuth.instance.currentUser?.uid;
    return Scaffold(
      appBar: AppBar(
        title: const Text('Notifications'),
        actions: [
          if (uid != null)
            IconButton(
              tooltip: 'Mark all as read',
              icon: const Icon(Icons.done_all),
              onPressed: () async {
                try {
                  await FirestoreService.instance
                      .markAllNotificationsAsRead(uid)
                      .timeout(const Duration(seconds: 15));
                } catch (error) {
                  if (!context.mounted) return;
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(
                      content: Text(FirestoreService.friendlyError(error)),
                    ),
                  );
                }
              },
            ),
        ],
      ),
      body: uid == null
          ? const _EmptyState(
              icon: Icons.notifications_none,
              title: 'Sign in to see notifications',
              detail: 'Your report updates will appear here after sign-in.',
            )
          : StreamBuilder<QuerySnapshot>(
              stream: FirestoreService.instance.getNotifications(uid),
              builder: (context, snapshot) {
                if (snapshot.connectionState == ConnectionState.waiting &&
                    !snapshot.hasData) {
                  return const Center(child: CircularProgressIndicator());
                }
                if (snapshot.hasError) {
                  return Center(
                    child: Padding(
                      padding: const EdgeInsets.all(24),
                      child: Text(
                        FirestoreService.friendlyError(snapshot.error!),
                        textAlign: TextAlign.center,
                      ),
                    ),
                  );
                }
                final docs = [...(snapshot.data?.docs ?? const [])]
                  ..sort((a, b) {
                    DateTime timeOf(QueryDocumentSnapshot doc) {
                      final value =
                          (doc.data() as Map<String, dynamic>?)?['createdAt'];
                      if (value is Timestamp) return value.toDate();
                      if (value is DateTime) return value;
                      return DateTime.fromMillisecondsSinceEpoch(0);
                    }

                    return timeOf(b).compareTo(timeOf(a));
                  });
                if (docs.isEmpty) {
                  return const _EmptyState(
                    icon: Icons.notifications_none,
                    title: 'You\u2019re all caught up',
                    detail: 'Updates for your reports will appear here.',
                  );
                }
                return ListView.builder(
                  padding: const EdgeInsets.symmetric(vertical: 8),
                  itemCount: docs.length,
                  itemBuilder: (context, i) {
                    final data =
                        docs[i].data() as Map<String, dynamic>? ?? const {};
                    final title =
                        (data['title'] as String?)?.trim().isNotEmpty == true
                        ? data['title'] as String
                        : 'Report update';
                    final message = (data['message'] as String?) ?? '';
                    final type = (data['type'] as String?) ?? '';
                    final isRead = data['isRead'] == true;
                    final colors = context.palette;
                    return Card(
                      margin: const EdgeInsets.fromLTRB(16, 6, 16, 6),
                      color: isRead ? null : colors.primaryContainer,
                      child: ListTile(
                        leading: CircleAvatar(
                          backgroundColor: colors.primary.withValues(
                            alpha: 0.15,
                          ),
                          child: Icon(
                            _iconForType(type),
                            color: colors.primary,
                            size: 20,
                          ),
                        ),
                        title: Text(
                          title,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontWeight: isRead
                                ? FontWeight.w600
                                : FontWeight.w900,
                          ),
                        ),
                        subtitle: Text(
                          [
                            if (message.isNotEmpty) message,
                            _formatTime(data['createdAt']),
                          ].where((part) => part.isNotEmpty).join(' · '),
                          maxLines: 3,
                          overflow: TextOverflow.ellipsis,
                        ),
                        trailing: isRead
                            ? null
                            : Container(
                                width: 10,
                                height: 10,
                                decoration: BoxDecoration(
                                  color: colors.accent,
                                  shape: BoxShape.circle,
                                ),
                              ),
                        onTap: isRead
                            ? null
                            : () {
                                FirestoreService.instance
                                    .markNotificationAsRead(docs[i].id)
                                    .catchError((Object _) {});
                              },
                      ),
                    );
                  },
                );
              },
            ),
    );
  }
}

// ============================================================
// CITIZEN PROFILE SCREEN
// ============================================================

class CitizenProfileScreen extends StatefulWidget {
  const CitizenProfileScreen({super.key});

  @override
  State<CitizenProfileScreen> createState() => _CitizenProfileScreenState();
}

class _CitizenProfileScreenState extends State<CitizenProfileScreen> {
  final ImagePicker _picker = ImagePicker();

  Future<void> _pickFromGallery() async {
    final XFile? image = await _picker.pickImage(
      source: ImageSource.gallery,
      maxWidth: 1280,
      maxHeight: 1280,
      imageQuality: 70,
    );

    if (image == null) return;

    final bytes = await image.readAsBytes();

    if (!mounted) return;

    UserProfileStore.instance.updateProfile(imageBytes: bytes);
  }

  Future<void> _pickFromCamera() async {
    try {
      final XFile? image = await _picker.pickImage(
        source: ImageSource.camera,
        maxWidth: 1280,
        maxHeight: 1280,
        imageQuality: 70,
      );

      if (image == null) return;

      final bytes = await image.readAsBytes();

      if (!mounted) return;

      UserProfileStore.instance.updateProfile(imageBytes: bytes);
    } catch (e) {
      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Could not open camera: ${e.toString()}')),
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
      builder: (context) {
        return AlertDialog(
          title: const Text('Confirm Logout'),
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
        );
      },
    );

    if (shouldLogout == true && mounted) {
      await AuthService.instance.logout();

      if (!mounted) return;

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
    final canPop = ModalRoute.of(context)?.canPop ?? false;

    return Scaffold(
      appBar: canPop
          ? AppBar(
              title: const Text('My Profile'),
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
                profile.phone.isEmpty ? 'Add Phone Number' : profile.phone,
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: Theme.of(context).colorScheme.onSurfaceVariant,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                'Role: Citizen',
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: context.palette.textSecondary,
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                ),
              ),
              const SizedBox(height: 24),
              ListTile(
                leading: const Icon(Icons.edit_outlined),
                title: const Text('Edit Profile'),
                trailing: const Icon(Icons.chevron_right),
                onTap: () {
                  Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (_) => const EditProfileScreen(),
                    ),
                  );
                },
              ),
              ListTile(
                leading: const Icon(Icons.history),
                title: const Text('Incident history'),
                trailing: const Icon(Icons.chevron_right),
                onTap: () {
                  Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (_) => const IncidentHistoryScreen(),
                    ),
                  );
                },
              ),
              ListTile(
                leading: const Icon(Icons.settings_outlined),
                title: const Text('Settings'),
                trailing: const Icon(Icons.chevron_right),
                onTap: () {
                  Navigator.push(
                    context,
                    MaterialPageRoute(builder: (_) => const SettingsScreen()),
                  );
                },
              ),
              ListTile(
                leading: const Icon(Icons.help_outline),
                title: const Text('Help & FAQs'),
                trailing: const Icon(Icons.chevron_right),
                onTap: () {
                  Navigator.push(
                    context,
                    MaterialPageRoute(builder: (_) => const HelpScreen()),
                  );
                },
              ),
              ListTile(
                leading: const Icon(Icons.support_agent_outlined),
                title: const Text('Contact support'),
                trailing: const Icon(Icons.chevron_right),
                onTap: () {
                  Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (_) => const ContactSupportScreen(),
                    ),
                  );
                },
              ),
              ListTile(
                leading: const Icon(Icons.info_outline),
                title: const Text('About CivicPulse'),
                trailing: const Icon(Icons.chevron_right),
                onTap: () {
                  Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (_) => const AboutCivicPulseScreen(),
                    ),
                  );
                },
              ),
              const SizedBox(height: 24),
              SizedBox(
                width: double.infinity,
                height: 54,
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
              const SizedBox(height: 12),
              const ListTile(
                leading: Icon(Icons.info_outline),
                title: Text('Your account data is kept secure'),
              ),
            ],
          );
        },
      ),
    );
  }
}

// ============================================================
// SEARCH REPORTS SCREEN
// ============================================================

// ============================================================
// SEARCH REPORTS SCREEN
// ============================================================

class SearchReportsScreen extends StatefulWidget {
  const SearchReportsScreen({super.key});

  @override
  State<SearchReportsScreen> createState() => _SearchReportsScreenState();
}

class _SearchReportsScreenState extends State<SearchReportsScreen> {
  StreamSubscription<QuerySnapshot>? _reportsSubscription;

  List<LocalIssueReport> _allReports = [];

  bool _hasStreamError = false;
  bool _isLoading = true;

  String _searchQuery = '';
  String _statusFilter = 'All';

  // UI labels mapped to the exact status values stored in Firestore.
  final Map<String, String> _statusOptions = const {
    'All': 'All',
    'Reported': 'Reported',
    'Verified': 'Verified',
    'Assigned': 'Assigned',
    'In Progress': 'In progress',
    'Submitted': 'Submitted for verification',
    'Resolved': 'Resolved',
    'Rejected': 'Rejected',
  };

  String _normaliseStatus(String status) {
    return status.trim().toLowerCase().replaceAll(RegExp(r'\s+'), ' ');
  }

  List<LocalIssueReport> get _filteredReports {
    final query = _searchQuery.trim().toLowerCase();

    return _allReports.where((report) {
      // Apply selected status.
      if (_statusFilter != 'All') {
        final actualStatus = _statusOptions[_statusFilter]!;

        if (_normaliseStatus(report.status) != _normaliseStatus(actualStatus)) {
          return false;
        }
      }

      // Search Report ID, Category, Description and Location.
      if (query.isNotEmpty) {
        final searchableText = [
          report.id,
          report.category,
          report.description,
          report.address,
        ].join(' ').toLowerCase();

        if (!searchableText.contains(query)) {
          return false;
        }
      }

      return true;
    }).toList();
  }

  @override
  void initState() {
    super.initState();
    _initFirestoreListener();
  }

  void _initFirestoreListener() {
    _reportsSubscription?.cancel();
    _reportsSubscription = null;

    final user = FirebaseAuth.instance.currentUser;

    if (user == null) {
      if (!mounted) return;

      setState(() {
        _hasStreamError = true;
        _isLoading = false;
      });
      return;
    }

    setState(() {
      _isLoading = true;
      _hasStreamError = false;
    });

    // Load only the logged-in citizen's reports.
    _reportsSubscription = FirestoreService.instance
        .getReportsByCitizen(user.uid)
        .listen(
          (snapshot) {
            if (!mounted) return;

            final reports = <LocalIssueReport>[];

            for (final doc in snapshot.docs) {
              try {
                reports.add(
                  LocalIssueReport.fromFirestore(doc, citizenId: user.uid),
                );
              } catch (error, stackTrace) {
                debugPrint(
                  'Skipping malformed report document ${doc.id}: $error',
                );
                debugPrint('$stackTrace');
              }
            }

            if (!mounted) return;

            setState(() {
              _allReports = reports;
              _hasStreamError = false;
              _isLoading = false;
            });
          },
          onError: (Object error, StackTrace stackTrace) {
            debugPrint('Search reports Firestore stream error: $error');
            debugPrint('$stackTrace');

            if (!mounted) return;

            setState(() {
              _hasStreamError = true;
              _isLoading = false;
            });
          },
        );
  }

  @override
  void dispose() {
    _reportsSubscription?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final reports = _filteredReports;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Search Reports'),
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh),
            tooltip: 'Refresh reports',
            onPressed: _initFirestoreListener,
          ),
        ],
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : _hasStreamError
          ? const _EmptyState(
              icon: Icons.error_outline,
              title: 'Unable to load reports',
              detail: 'Please check your internet connection and try again.',
            )
          : Column(
              children: [
                // Search bar.
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 16, 16, 10),
                  child: TextField(
                    onChanged: (value) {
                      setState(() {
                        _searchQuery = value;
                      });
                    },
                    decoration: InputDecoration(
                      hintText: 'Search reports...',
                      prefixIcon: const Icon(Icons.search),
                      suffixIcon: _searchQuery.isNotEmpty
                          ? IconButton(
                              icon: const Icon(Icons.clear),
                              onPressed: () {
                                setState(() {
                                  _searchQuery = '';
                                });
                              },
                            )
                          : null,
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(16),
                      ),
                    ),
                  ),
                ),

                // Status filter chips.
                SizedBox(
                  height: 48,
                  child: ListView(
                    scrollDirection: Axis.horizontal,
                    padding: const EdgeInsets.symmetric(horizontal: 12),
                    children: _statusOptions.keys.map((status) {
                      final selected = _statusFilter == status;

                      return Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 4),
                        child: ChoiceChip(
                          label: Text(status),
                          selected: selected,
                          onSelected: (_) {
                            setState(() {
                              _statusFilter = status;
                            });
                          },
                        ),
                      );
                    }).toList(),
                  ),
                ),

                const SizedBox(height: 8),
                const Divider(height: 1),

                // Reports list.
                Expanded(
                  child: reports.isEmpty
                      ? const _EmptyState(
                          icon: Icons.search_off_outlined,
                          title: 'No reports found',
                          detail:
                              'No reports match your search or selected status.',
                        )
                      : ListView.builder(
                          padding: const EdgeInsets.all(16),
                          itemCount: reports.length,
                          itemBuilder: (context, index) {
                            return _ReportTile(report: reports[index]);
                          },
                        ),
                ),
              ],
            ),
    );
  }
}

// ============================================================
// HELP SCREEN
// ============================================================

class HelpScreen extends StatelessWidget {
  const HelpScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Help & FAQs')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: const [
          _Faq(
            question: 'How do I report an issue?',
            answer:
                'Choose a category, describe the issue, add evidence if available, confirm the location, then review and submit.',
          ),
          _Faq(
            question: 'Can I attach a photo?',
            answer:
                'Yes, you can take a photo from your camera or select one from gallery.',
          ),
          _Faq(
            question: 'How do I track a report?',
            answer:
                'Open My Reports to see reports submitted in this app and their current status.',
          ),
          _Faq(
            question: 'Does this send my report to the city?',
            answer:
                'Yes, verified reports are assigned to municipal worker departments for resolution.',
          ),
        ],
      ),
    );
  }
}

// ============================================================
// CONTACT SUPPORT SCREEN
// ============================================================

class ContactSupportScreen extends StatefulWidget {
  const ContactSupportScreen({super.key});

  @override
  State<ContactSupportScreen> createState() => _ContactSupportScreenState();
}

class _ContactSupportScreenState extends State<ContactSupportScreen> {
  final formKey = GlobalKey<FormState>();
  final subject = TextEditingController();
  final message = TextEditingController();

  @override
  void dispose() {
    subject.dispose();
    message.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Contact Support')),
      body: Form(
        key: formKey,
        child: ListView(
          padding: const EdgeInsets.all(20),
          children: [
            const Text('Send a note to the CivicPulse project team.'),
            const SizedBox(height: 18),
            TextFormField(
              controller: subject,
              decoration: const InputDecoration(labelText: 'Subject'),
              validator: (v) {
                return v == null || v.trim().isEmpty ? 'Enter a subject' : null;
              },
            ),
            const SizedBox(height: 14),
            TextFormField(
              controller: message,
              minLines: 4,
              maxLines: 6,
              decoration: const InputDecoration(labelText: 'Message'),
              validator: (v) {
                return v == null || v.trim().length < 10
                    ? 'Enter at least 10 characters'
                    : null;
              },
            ),
            const SizedBox(height: 18),
            FilledButton(
              onPressed: () {
                if (formKey.currentState!.validate()) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(
                      content: Text(
                        'Message submitted. Support team will respond shortly.',
                      ),
                    ),
                  );
                }
              },
              child: const Text('Submit message'),
            ),
          ],
        ),
      ),
    );
  }
}

// ============================================================
// ABOUT CIVICPULSE SCREEN
// ============================================================

class AboutCivicPulseScreen extends StatelessWidget {
  const AboutCivicPulseScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('About CivicPulse')),
      body: ListView(
        padding: const EdgeInsets.all(24),
        children: [
          CircleAvatar(
            radius: 38,
            backgroundColor: context.palette.primaryContainer,
            foregroundColor: context.palette.primary,
            child: Icon(
              Icons.location_city_outlined,
              size: 42,
              color: context.palette.primary,
            ),
          ),
          const SizedBox(height: 18),
          Text(
            'CivicPulse',
            textAlign: TextAlign.center,
            style: Theme.of(
              context,
            ).textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 12),
          Text(
            'A community issue reporting and resolution system.',
            textAlign: TextAlign.center,
            style: TextStyle(color: context.palette.textSecondary),
          ),
          const SizedBox(height: 22),
          const _InfoCard(
            label: 'PROJECT STATUS',
            title: 'CivicPulse Platform',
            detail:
                'Connects citizens, field workers, and municipal administrators to manage urban infrastructure.',
          ),
        ],
      ),
    );
  }
}
