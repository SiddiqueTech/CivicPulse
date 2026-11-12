import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';

import '../../models/local_issue_report.dart';
import '../../services/demo_civic_store.dart';
import '../../services/user_profile_store.dart';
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
  final String title, detail;

  @override
  Widget build(BuildContext context) {
    return Center(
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
                    fontWeight: FontWeight.bold,
                  ),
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
  final String label, title, detail;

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
              style: Theme.of(context).textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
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
  final String question, answer;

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

class MyReportsScreen extends StatelessWidget {
  const MyReportsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return const _ReportCollection(title: 'My Reports');
  }
}

class IncidentHistoryScreen extends StatelessWidget {
  const IncidentHistoryScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return const _ReportCollection(title: 'Incident History', resolvedOnly: true);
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
                  : 'Reports you submit from this device will appear here.',
            );
          }
          return ListView.separated(
            padding: const EdgeInsets.all(16),
            itemCount: reports.length,
            separatorBuilder: (_, __) => const SizedBox(height: 10),
            itemBuilder: (context, index) => _ReportTile(report: reports[index]),
          );
        },
      ),
    );
  }
}

class _ReportTile extends StatelessWidget {
  const _ReportTile({required this.report});
  final LocalIssueReport report;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Card(
      child: ListTile(
        leading: CircleAvatar(
          backgroundColor: scheme.primaryContainer,
          child: Icon(Icons.report_outlined, color: scheme.primary),
        ),
        title: Text(
          report.description,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
        ),
        subtitle: Text('${report.id} · ${report.category}\n${report.address}'),
        isThreeLine: true,
        trailing: const Icon(Icons.chevron_right),
        onTap: () => Navigator.push(
          context,
          MaterialPageRoute(
            builder: (_) => ReportTrackingScreen(report: report),
          ),
        ),
      ),
    );
  }
}

class ReportTrackingScreen extends StatelessWidget {
  const ReportTrackingScreen({super.key, required this.report});
  final LocalIssueReport report;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Report Status'),
      ),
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
                        ? Theme.of(context).colorScheme.primary
                        : Theme.of(context).colorScheme.outline,
                    size: 20,
                  ),
                  title: Text(step),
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

class NotificationsScreen extends StatelessWidget {
  const NotificationsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Notifications'),
      ),
      body: AnimatedBuilder(
        animation: DemoCivicStore.instance,
        builder: (context, _) {
          final reports = DemoCivicStore.instance.reports;
          if (reports.isEmpty) {
            return const _EmptyState(
              icon: Icons.notifications_none,
              title: 'You’re all caught up',
              detail: 'Updates for your reports will appear here.',
            );
          }
          return ListView.builder(
            itemCount: reports.length,
            itemBuilder: (context, i) => ListTile(
              leading: const Icon(Icons.campaign_outlined),
              title: Text('${reports[i].id} status updated'),
              subtitle: Text('${reports[i].category} · Status: ${reports[i].status}'),
            ),
          );
        },
      ),
    );
  }
}

class CitizenProfileScreen extends StatefulWidget {
  const CitizenProfileScreen({super.key});

  @override
  State<CitizenProfileScreen> createState() => _CitizenProfileScreenState();
}

class _CitizenProfileScreenState extends State<CitizenProfileScreen> {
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

  Future<void> _logout() async {
    final shouldLogout = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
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
      ),
    );
    if (shouldLogout == true && mounted) {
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
                          border: Border.all(color: context.palette.surface, width: 2),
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
                onTap: () => Navigator.push(
                  context,
                  MaterialPageRoute(builder: (_) => const EditProfileScreen()),
                ),
              ),
              ListTile(
                leading: const Icon(Icons.history),
                title: const Text('Incident history'),
                trailing: const Icon(Icons.chevron_right),
                onTap: () => Navigator.push(
                  context,
                  MaterialPageRoute(builder: (_) => const IncidentHistoryScreen()),
                ),
              ),
              ListTile(
                leading: const Icon(Icons.settings_outlined),
                title: const Text('Settings'),
                trailing: const Icon(Icons.chevron_right),
                onTap: () => Navigator.push(
                  context,
                  MaterialPageRoute(builder: (_) => const SettingsScreen()),
                ),
              ),
              ListTile(
                leading: const Icon(Icons.help_outline),
                title: const Text('Help & FAQs'),
                trailing: const Icon(Icons.chevron_right),
                onTap: () => Navigator.push(
                  context,
                  MaterialPageRoute(builder: (_) => const HelpScreen()),
                ),
              ),
              ListTile(
                leading: const Icon(Icons.support_agent_outlined),
                title: const Text('Contact support'),
                trailing: const Icon(Icons.chevron_right),
                onTap: () => Navigator.push(
                  context,
                  MaterialPageRoute(builder: (_) => const ContactSupportScreen()),
                ),
              ),
              ListTile(
                leading: const Icon(Icons.info_outline),
                title: const Text('About CivicPulse'),
                trailing: const Icon(Icons.chevron_right),
                onTap: () => Navigator.push(
                  context,
                  MaterialPageRoute(builder: (_) => const AboutCivicPulseScreen()),
                ),
              ),
              const SizedBox(height: 24),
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
              const SizedBox(height: 12),
              const ListTile(
                leading: Icon(Icons.info_outline),
                title: Text('Account data is stored locally for this demo'),
              ),
            ],
          );
        },
      ),
    );
  }
}

class SearchReportsScreen extends StatefulWidget {
  const SearchReportsScreen({super.key});
  @override
  State<SearchReportsScreen> createState() => _SearchReportsScreenState();
}

class _SearchReportsScreenState extends State<SearchReportsScreen> {
  final query = TextEditingController();
  String status = 'All';

  @override
  void dispose() {
    query.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final canPop = ModalRoute.of(context)?.canPop ?? false;
    return Scaffold(
      appBar: canPop ? AppBar(title: const Text('Search Reports')) : null,
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.all(16),
            child: TextField(
              controller: query,
              onChanged: (_) => setState(() {}),
              decoration: const InputDecoration(
                prefixIcon: Icon(Icons.search),
                hintText: 'Search title, category, location',
              ),
            ),
          ),
          SizedBox(
            height: 45,
            child: ListView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 12),
              children: ['All', 'Reported', 'Assigned', 'In progress', 'Resolved']
                  .map(
                    (s) => Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 4),
                      child: ChoiceChip(
                        label: Text(s),
                        selected: status == s,
                        onSelected: (_) => setState(() => status = s),
                      ),
                    ),
                  )
                  .toList(),
            ),
          ),
          Expanded(
            child: AnimatedBuilder(
              animation: DemoCivicStore.instance,
              builder: (context, _) {
                final q = query.text.toLowerCase();
                final reports = DemoCivicStore.instance.reports
                    .where(
                      (r) =>
                          (status == 'All' || r.status == status) &&
                          '${r.category} ${r.description} ${r.address}'
                              .toLowerCase()
                              .contains(q),
                    )
                    .toList();
                if (reports.isEmpty) {
                  return const _EmptyState(
                    icon: Icons.search_off,
                    title: 'No matching reports',
                    detail: 'Try another keyword or status filter.',
                  );
                }
                return ListView(
                  children: reports.map((r) => _ReportTile(report: r)).toList(),
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}

class HelpScreen extends StatelessWidget {
  const HelpScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Help & FAQs'),
      ),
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
                'Open My Reports to see reports submitted in this app session and their current status.',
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
      appBar: AppBar(
        title: const Text('Contact Support'),
      ),
      body: Form(
        key: formKey,
        child: ListView(
          padding: const EdgeInsets.all(20),
          children: [
            const Text(
              'Send a note to the CivicPulse project team.',
            ),
            const SizedBox(height: 18),
            TextFormField(
              controller: subject,
              decoration: const InputDecoration(labelText: 'Subject'),
              validator: (v) =>
                  v == null || v.trim().isEmpty ? 'Enter a subject' : null,
            ),
            const SizedBox(height: 14),
            TextFormField(
              controller: message,
              minLines: 4,
              maxLines: 6,
              decoration: const InputDecoration(labelText: 'Message'),
              validator: (v) => v == null || v.trim().length < 10
                  ? 'Enter at least 10 characters'
                  : null,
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

class AboutCivicPulseScreen extends StatelessWidget {
  const AboutCivicPulseScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('About CivicPulse'),
      ),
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
