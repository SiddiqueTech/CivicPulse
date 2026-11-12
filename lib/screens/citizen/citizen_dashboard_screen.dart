import 'package:flutter/material.dart';

import '../../services/demo_civic_store.dart';
import '../../services/user_profile_store.dart';
import '../../theme/app_palette.dart';
import '../../widgets/theme_toggle_button.dart';
import '../settings/settings_screen.dart';
import '../shared/app_screens.dart';
import 'category_screen.dart';

class CitizenDashboardScreen extends StatefulWidget {
  const CitizenDashboardScreen({super.key});

  @override
  State<CitizenDashboardScreen> createState() => _CitizenDashboardScreenState();
}

class _CitizenDashboardScreenState extends State<CitizenDashboardScreen>
    with SingleTickerProviderStateMixin {
  int selectedTab = 0;
  final GlobalKey<ScaffoldState> _scaffoldKey = GlobalKey<ScaffoldState>();
  late AnimationController _drawerController;
  bool _drawerOpen = false;

  @override
  void initState() {
    super.initState();
    _drawerController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 250),
    );
  }

  @override
  void dispose() {
    _drawerController.dispose();
    super.dispose();
  }

  void _toggleDrawer() {
    if (_drawerOpen) {
      _drawerController.reverse();
      setState(() => _drawerOpen = false);
    } else {
      _drawerController.forward();
      setState(() => _drawerOpen = true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final hasUnread = DemoCivicStore.instance.reports.isNotEmpty;
    return Scaffold(
      key: _scaffoldKey,
      appBar: AppBar(
        leading: IconButton(
          tooltip: 'Menu',
          icon: AnimatedIcon(
            icon: AnimatedIcons.menu_close,
            progress: _drawerController,
          ),
          onPressed: _toggleDrawer, 
        ),
        title: const Text('CivicPulse'),
        actions: [
          const ThemeToggleButton(),
          Stack(
            children: [
              IconButton(
                tooltip: 'Notifications',
                onPressed: () => _open(const NotificationsScreen()),
                icon: const Icon(Icons.notifications_none),
              ),
              if (hasUnread)
                Positioned(
                  right: 8,
                  top: 8,
                  child: Container(
                    width: 8,
                    height: 8,
                    decoration: const BoxDecoration(
                      color: Colors.red,
                      shape: BoxShape.circle,
                    ),
                  ),
                ),
            ],
          ),
        ],
      ),
      body: Stack(
        children: [
          _tabBody(scheme),
          AnimatedBuilder(
            animation: _drawerController,
            builder: (context, child) {
              if (_drawerController.value == 0) return const SizedBox.shrink();
              return GestureDetector(
                onTap: _toggleDrawer,
                child: Container(
                  color: Colors.black.withValues(alpha: 0.3 * _drawerController.value),
                ),
              );
            },
          ),
          AnimatedBuilder(
            animation: _drawerController,
            builder: (context, child) {
              final offset = (1 - _drawerController.value) * -280;
              return Positioned(
                left: offset,
                top: 0,
                bottom: 0,
                width: 280,
                child: Material(
                  elevation: 10,
                  borderRadius: const BorderRadius.only(
                    topRight: Radius.circular(18),
                    bottomRight: Radius.circular(18),
                  ),
                  child: Container(
                    decoration: BoxDecoration(
                      color: scheme.surface,
                      borderRadius: const BorderRadius.only(
                        topRight: Radius.circular(18),
                        bottomRight: Radius.circular(18),
                      ),
                      boxShadow: [
                        BoxShadow(
                          color: Colors.black.withValues(alpha: 0.18),
                          blurRadius: 16,
                          offset: const Offset(3, 0),
                        ),
                      ],
                    ),
                    child: SafeArea(
                      child: LayoutBuilder(
                        builder: (context, constraints) {
                          return Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              AnimatedBuilder(
                                animation: UserProfileStore.instance,
                                builder: (context, _) {
                                  final profile = UserProfileStore.instance.profile;
                                  final email = profile.email.isEmpty
                                      ? 'Add Email'
                                      : profile.email;
                                  final phone = profile.phone.isEmpty
                                      ? 'Add Phone Number'
                                      : profile.phone;
                                  return InkWell(
                                    onTap: () {
                                      setState(() => selectedTab = 3);
                                      _toggleDrawer();
                                    },
                                    child: Container(
                                      width: double.infinity,
                                      padding: const EdgeInsets.all(18),
                                      decoration: BoxDecoration(
                                        gradient: LinearGradient(
                                          colors: [
                                            scheme.primaryContainer,
                                            scheme.surface,
                                          ],
                                          begin: Alignment.topLeft,
                                          end: Alignment.bottomRight,
                                        ),
                                        borderRadius: const BorderRadius.only(
                                          topRight: Radius.circular(18),
                                        ),
                                      ),
                                      child: Column(
                                        crossAxisAlignment: CrossAxisAlignment.start,
                                        children: [
                                          CircleAvatar(
                                            radius: 32,
                                            backgroundColor: scheme.primary,
                                            backgroundImage: profile.imageBytes != null
                                                ? MemoryImage(profile.imageBytes!)
                                                : null,
                                            child: profile.imageBytes == null
                                                ? Icon(
                                                    Icons.person,
                                                    size: 34,
                                                    color: scheme.onPrimary,
                                                  )
                                                : null,
                                          ),
                                          const SizedBox(height: 12),
                                          Text(
                                            profile.name,
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                            style: TextStyle(
                                              fontSize: 16,
                                              fontWeight: FontWeight.w800,
                                              color: scheme.onSurface,
                                            ),
                                          ),
                                          const SizedBox(height: 4),
                                          Text(
                                            email,
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                            style: TextStyle(
                                              fontSize: 12.5,
                                              color: scheme.onSurfaceVariant,
                                            ),
                                          ),
                                          const SizedBox(height: 2),
                                          Text(
                                            phone,
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                            style: TextStyle(
                                              fontSize: 12.5,
                                              color: scheme.onSurfaceVariant,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                  );
                                },
                              ),
                              const SizedBox(height: 6),
                              Expanded(
                                child: ListView(
                                  padding: EdgeInsets.zero,
                                  children: [
                                    _DrawerTile(
                                      icon: Icons.home_outlined,
                                      label: 'Home',
                                      color: scheme.primary,
                                      onTap: () {
                                        setState(() => selectedTab = 0);
                                        _toggleDrawer();
                                      },
                                    ),
                                    _DrawerTile(
                                      icon: Icons.assignment_outlined,
                                      label: 'My Reports',
                                      color: scheme.tertiary,
                                      onTap: () {
                                        setState(() => selectedTab = 1);
                                        _toggleDrawer();
                                      },
                                    ),
                                    _DrawerTile(
                                      icon: Icons.search,
                                      label: 'Search',
                                      color: scheme.secondary,
                                      onTap: () {
                                        setState(() => selectedTab = 2);
                                        _toggleDrawer();
                                      },
                                    ),
                                    _DrawerTile(
                                      icon: Icons.person_outline,
                                      label: 'Profile',
                                      color: scheme.primary,
                                      onTap: () {
                                        setState(() => selectedTab = 3);
                                        _toggleDrawer();
                                      },
                                    ),
                                  ],
                                ),
                              ),
                              const Divider(height: 1),
                              Padding(
                                padding: const EdgeInsets.only(bottom: 8),
                                child: Column(
                                  children: [
                                    _DrawerTile(
                                      icon: Icons.settings_outlined,
                                      label: 'Settings',
                                      color: scheme.onSurfaceVariant,
                                      onTap: () {
                                        _toggleDrawer();
                                        _open(const SettingsScreen());
                                      },
                                    ),
                                    _DrawerTile(
                                      icon: Icons.help_outline,
                                      label: 'Help & FAQs',
                                      color: scheme.onSurfaceVariant,
                                      onTap: () {
                                        _toggleDrawer();
                                        _open(const HelpScreen());
                                      },
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          );
                        },
                      ),
                    ),
                  ),
                ),
              );
            },
          ),
        ],
      ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: selectedTab,
        onDestinationSelected: (value) => setState(() => selectedTab = value),
        destinations: const [
          NavigationDestination(
            icon: Icon(Icons.home_outlined),
            selectedIcon: Icon(Icons.home),
            label: 'Home',
          ),
          NavigationDestination(
            icon: Icon(Icons.assignment_outlined),
            selectedIcon: Icon(Icons.assignment),
            label: 'My Reports',
          ),
          NavigationDestination(icon: Icon(Icons.search), label: 'Search'),
          NavigationDestination(
            icon: Icon(Icons.person_outline),
            selectedIcon: Icon(Icons.person),
            label: 'Profile',
          ),
        ],
      ),
    );
  }

  Widget _tabBody(ColorScheme scheme) {
    switch (selectedTab) {
      case 1:
        return const MyReportsScreen();
      case 2:
        return const SearchReportsScreen();
      case 3:
        return const CitizenProfileScreen();
    }
    return AnimatedBuilder(
      animation: DemoCivicStore.instance,
      builder: (context, _) {
        final reports = DemoCivicStore.instance.reports;
        final totalReports = reports.length;
        final pending = reports.where(
          (r) => r.status == 'Reported' || r.status == 'Verified',
        ).length;
        final inProgress = reports.where((r) => r.status == 'In progress').length;
        final resolved = reports.where((r) => r.status == 'Resolved').length;
        final profile = UserProfileStore.instance.profile;
        return ListView(
          padding: const EdgeInsets.fromLTRB(18, 12, 18, 22),
          children: [
            _WelcomeSection(profile: profile, scheme: scheme),
            const SizedBox(height: 18),
            SizedBox(
              width: double.infinity,
              height: 56,
              child: ElevatedButton.icon(
                onPressed: () => _open(const CategoryScreen()),
                icon: const Icon(Icons.add_circle_outline, size: 20),
                label: const Text(
                  'Report a Community Issue',
                  style: TextStyle(fontSize: 15, fontWeight: FontWeight.w800),
                ),
                style: ElevatedButton.styleFrom(
                  backgroundColor: scheme.primary,
                  foregroundColor: scheme.onPrimary,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                  ),
                  elevation: 0,
                ),
              ),
            ),
            const SizedBox(height: 20),
            Text(
              'Your Impact',
              style: Theme.of(context).textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w800,
                    color: scheme.onSurface,
                  ),
            ),
            const SizedBox(height: 12),
            GridView.builder(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                crossAxisCount: 2,
                crossAxisSpacing: 10,
                mainAxisSpacing: 10,
                childAspectRatio: 1.6,
              ),
              itemCount: 4,
              itemBuilder: (_, index) {
                final items = [
                  _StatGridItem(
                    value: '$totalReports',
                    label: 'Total Reports',
                    icon: Icons.receipt_long_outlined,
                    color: scheme.primary,
                  ),
                  _StatGridItem(
                    value: '$pending',
                    label: 'Pending / Review',
                    icon: Icons.pending_outlined,
                    color: Colors.amber,
                  ),
                  _StatGridItem(
                    value: '$inProgress',
                    label: 'In Progress',
                    icon: Icons.timelapse_outlined,
                    color: Colors.blueAccent,
                  ),
                  _StatGridItem(
                    value: '$resolved',
                    label: 'Resolved',
                    icon: Icons.check_circle_outline,
                    color: Colors.green,
                  ),
                ];
                return Card(
                  elevation: 1,
                  shadowColor: Colors.black.withValues(alpha: 0.05),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                    side: BorderSide(color: context.palette.border),
                  ),
                  child: Padding(
                    padding: const EdgeInsets.all(10),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          items[index].icon,
                          color: items[index].color,
                          size: 18,
                        ),
                        const SizedBox(height: 4),
                        Text(
                          items[index].value,
                          style: TextStyle(
                            fontSize: 17,
                            fontWeight: FontWeight.w800,
                            color: items[index].color,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          items[index].label,
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            fontSize: 10,
                            color: scheme.onSurfaceVariant,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ],
                    ),
                  ),
                );
              },
            ),
            const SizedBox(height: 24),
            Row(
              children: [
                Expanded(
                  child: Text(
                    'Recent reports',
                    style: Theme.of(context).textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.bold,
                      color: scheme.onSurface,
                    ),
                  ),
                ),
                TextButton(
                  onPressed: () => setState(() => selectedTab = 1),
                  child: const Text('View all'),
                ),
              ],
            ),
            const SizedBox(height: 10),
            if (reports.isEmpty)
              _EmptyStateCard(
                icon: Icons.location_city_outlined,
                title: 'No reports yet',
                detail: 'Your submitted reports will show here.',
                color: scheme.primary,
              )
            else
              ...reports
                  .take(3)
                  .map(
                    (report) => Card(
                      elevation: 1,
                      shadowColor: Colors.black.withValues(alpha: 0.05),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14),
                        side: BorderSide(color: context.palette.border),
                      ),
                      child: ListTile(
                        leading: CircleAvatar(
                          backgroundColor: scheme.primaryContainer,
                          foregroundColor: scheme.primary,
                          child: Icon(
                            Icons.report_outlined,
                            color: scheme.primary,
                          ),
                        ),
                        title: Text(
                          report.description,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(color: scheme.onSurface),
                        ),
                        subtitle: Text(
                          '${report.id} · ${report.address}\n${report.status}',
                          style: TextStyle(
                            color: scheme.onSurfaceVariant,
                            fontSize: 12.5,
                          ),
                        ),
                        isThreeLine: true,
                        onTap: () =>
                            _open(ReportTrackingScreen(report: report)),
                      ),
                    ),
                  ),
            const SizedBox(height: 24),
            Text(
              'More',
              style: Theme.of(
                context,
              ).textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w800,
                    color: scheme.onSurface,
                  ),
            ),
            Card(
              elevation: 1,
              shadowColor: Colors.black.withValues(alpha: 0.05),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(16),
                side: BorderSide(color: context.palette.border),
              ),
              child: Column(
                children: [
                  ListTile(
                    leading: const Icon(Icons.history),
                    title: const Text('Incident history'),
                    trailing: const Icon(Icons.chevron_right),
                    onTap: () => _open(const IncidentHistoryScreen()),
                  ),
                  const Divider(height: 1),
                  ListTile(
                    leading: const Icon(Icons.help_outline),
                    title: const Text('Help and FAQs'),
                    trailing: const Icon(Icons.chevron_right),
                    onTap: () => _open(const HelpScreen()),
                  ),
                ],
              ),
            ),
          ],
        );
      },
    );
  }

  void _open(Widget page) =>
      Navigator.push(context, MaterialPageRoute(builder: (_) => page));
}

class _WelcomeSection extends StatelessWidget {
  const _WelcomeSection({required this.profile, required this.scheme});
  final UserProfile profile;
  final ColorScheme scheme;

  @override
  Widget build(BuildContext context) {
    final firstName = profile.name.split(' ').first;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        CircleAvatar(
          radius: 30,
          backgroundColor: scheme.primaryContainer,
          backgroundImage: profile.imageBytes != null
              ? MemoryImage(profile.imageBytes!)
              : null,
          child: profile.imageBytes == null
              ? Icon(
                  Icons.person,
                  size: 30,
                  color: scheme.primary,
                )
              : null,
        ),
        const SizedBox(width: 14),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Good day, $firstName',
                style: Theme.of(context).textTheme.titleLarge?.copyWith(
                      fontWeight: FontWeight.w800,
                      color: scheme.onSurface,
                    ),
              ),
              const SizedBox(height: 4),
              Text(
                'Together, we can make our community better.',
                style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                      color: scheme.onSurfaceVariant,
                    ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _StatGridItem {
  final String value;
  final String label;
  final IconData icon;
  final Color color;
  const _StatGridItem({
    required this.value,
    required this.label,
    required this.icon,
    required this.color,
  });
}

class _EmptyStateCard extends StatelessWidget {
  const _EmptyStateCard({
    required this.icon,
    required this.title,
    required this.detail,
    required this.color,
  });
  final IconData icon;
  final String title;
  final String detail;
  final Color color;

  @override
  Widget build(BuildContext context) => Card(
        elevation: 1,
        shadowColor: Colors.black.withValues(alpha: 0.05),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: BorderSide(color: context.palette.border),
        ),
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Column(
            children: [
              Icon(icon, size: 40, color: color),
              const SizedBox(height: 8),
              Text(
                title,
                style: Theme.of(context).textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.bold,
                      color: Theme.of(context).colorScheme.onSurface,
                    ),
              ),
              const SizedBox(height: 3),
              Text(
                detail,
                style: TextStyle(color: Theme.of(context).colorScheme.onSurfaceVariant),
              ),
            ],
          ),
        ),
      );
  }

class _DrawerTile extends StatelessWidget {
  const _DrawerTile({
    required this.icon,
    required this.label,
    required this.onTap,
    this.color,
  });
  final IconData icon;
  final String label;
  final VoidCallback onTap;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final tileColor = color ?? scheme.primary;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 2),
      child: Material(
        color: Colors.transparent,
        borderRadius: BorderRadius.circular(12),
        child: InkWell(
          borderRadius: BorderRadius.circular(12),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
            child: Row(
              children: [
                Container(
                  width: 36,
                  height: 36,
                  decoration: BoxDecoration(
                    color: tileColor.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Icon(icon, color: tileColor, size: 20),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    label,
                    style: TextStyle(
                      fontWeight: FontWeight.w600,
                      color: scheme.onSurface,
                    ),
                  ),
                ),
                Icon(
                  Icons.chevron_right,
                  size: 18,
                  color: scheme.onSurfaceVariant,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
