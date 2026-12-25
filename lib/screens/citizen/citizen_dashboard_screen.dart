import 'dart:async';

import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';

import '../../models/city_stats.dart';
import '../../models/local_issue_report.dart';
import '../../services/user_profile_store.dart';
import '../../services/auth_service.dart';
import '../../services/firestore_service.dart';
import '../../theme/app_palette.dart';
import '../../widgets/theme_toggle_button.dart';
import '../settings/settings_screen.dart';
import '../shared/app_screens.dart';
import '../auth/login_screen.dart';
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

  StreamSubscription<QuerySnapshot>? _reportsSubscription;

  StreamSubscription<DocumentSnapshot>? _cityStatsSubscription;

  final List<LocalIssueReport> _reports = [];

  CityStats _cityStats = CityStats.empty();

  bool _isCityStatsLoading = true;

  bool _cityStatsExists = false;

  String? _cityStatsError;

  bool _hasStreamError = false;

  @override
  void initState() {
    super.initState();

    _drawerController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 250),
    );

    _initFirestoreListener();
  }

  void _initFirestoreListener() {
    final user = FirebaseAuth.instance.currentUser;

    if (user == null) {
      debugPrint(
        'Citizen dashboard: no authenticated user; '
        'report listener not started.',
      );
      return;
    }

    _reportsSubscription = FirestoreService.instance
        .getReportsByCitizen(user.uid)
        .listen(
          (snapshot) {
            if (!mounted) return;

            final reports = <LocalIssueReport>[];

            // Parse each document independently.
            // One malformed document must not prevent other
            // valid citizen reports from appearing.
            for (final doc in snapshot.docs) {
              try {
                reports.add(
                  LocalIssueReport.fromFirestore(doc, citizenId: user.uid),
                );
              } catch (error, stackTrace) {
                debugPrint(
                  'Skipping malformed report document '
                  '${doc.id}: $error',
                );

                debugPrint('$stackTrace');
              }
            }

            reports.sort((a, b) => b.createdAt.compareTo(a.createdAt));

            if (!mounted) return;

            setState(() {
              _hasStreamError = false;

              _reports
                ..clear()
                ..addAll(reports);
            });
          },
          onError: (Object error, StackTrace stackTrace) {
            debugPrint('Citizen reports Firestore stream error: $error');

            debugPrint('$stackTrace');

            if (!mounted) return;

            setState(() {
              _hasStreamError = true;
            });
          },
        );

    _cityStatsSubscription = FirestoreService.instance
        .getCityStatsStream()
        .listen(
          (docSnapshot) {
            if (!mounted) return;

            if (!docSnapshot.exists) {
              setState(() {
                _cityStats = CityStats.empty();
                _cityStatsExists = false;
                _isCityStatsLoading = false;
                _cityStatsError = null;
              });
              return;
            }

            final raw = docSnapshot.data();
            final data = raw is Map<String, dynamic>
                ? raw
                : raw is Map
                ? Map<String, dynamic>.from(raw)
                : <String, dynamic>{};
            final stats = CityStats.fromMap(data);
            final hasTimestamp = data['updatedAt'] != null;

            if (!hasTimestamp || !stats.hasValidOverviewTotal) {
              setState(() {
                _cityStats = CityStats.empty();
                _cityStatsExists = false;
                _isCityStatsLoading = false;
                _cityStatsError =
                    'City-wide statistics are unavailable or out of date.';
              });
              return;
            }

            setState(() {
              _cityStats = stats;
              _cityStatsExists = true;
              _isCityStatsLoading = false;
              _cityStatsError = null;
            });
          },
          onError: (Object error, StackTrace stackTrace) {
            debugPrint('City overview stats stream error: $error');

            debugPrint('$stackTrace');

            if (!mounted) return;

            setState(() {
              _isCityStatsLoading = false;
              _cityStatsError =
                  'Unable to load city-wide statistics. Please try again later.';
            });
          },
        );
  }

  @override
  void dispose() {
    _reportsSubscription?.cancel();
    _cityStatsSubscription?.cancel();
    _drawerController.dispose();

    super.dispose();
  }

  void _toggleDrawer() {
    if (_drawerOpen) {
      _drawerController.reverse();

      setState(() {
        _drawerOpen = false;
      });
    } else {
      _drawerController.forward();

      setState(() {
        _drawerOpen = true;
      });
    }
  }

  Future<void> _confirmLogout() async {
    _toggleDrawer();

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
    final scheme = Theme.of(context).colorScheme;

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
                onPressed: () {
                  _open(const NotificationsScreen());
                },
                icon: const Icon(Icons.notifications_none),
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
              if (_drawerController.value == 0) {
                return const SizedBox.shrink();
              }

              return GestureDetector(
                onTap: _toggleDrawer,
                child: Container(
                  color: Colors.black.withValues(
                    alpha: 0.3 * _drawerController.value,
                  ),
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
                                  final profile =
                                      UserProfileStore.instance.profile;

                                  final email = profile.email.isEmpty
                                      ? 'Add Email'
                                      : profile.email;

                                  final phone = profile.phone.isEmpty
                                      ? 'Add Phone Number'
                                      : profile.phone;

                                  return InkWell(
                                    onTap: () {
                                      setState(() {
                                        selectedTab = 3;
                                      });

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
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          CircleAvatar(
                                            radius: 32,
                                            backgroundColor: scheme.primary,
                                            backgroundImage:
                                                profile.imageBytes != null
                                                ? MemoryImage(
                                                    profile.imageBytes!,
                                                  )
                                                : const AssetImage(
                                                    'assets/profile.jpg',
                                                  ),
                                            child: null,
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
                                        setState(() {
                                          selectedTab = 0;
                                        });

                                        _toggleDrawer();
                                      },
                                    ),

                                    _DrawerTile(
                                      icon: Icons.add_circle_outline,
                                      label: 'Report an Issue',
                                      color: scheme.primary,
                                      onTap: () {
                                        _toggleDrawer();

                                        _open(const CategoryScreen());
                                      },
                                    ),

                                    _DrawerTile(
                                      icon: Icons.assignment_outlined,
                                      label: 'My Reports',
                                      color: scheme.tertiary,
                                      onTap: () {
                                        setState(() {
                                          selectedTab = 1;
                                        });

                                        _toggleDrawer();
                                      },
                                    ),

                                    _DrawerTile(
                                      icon: Icons.search,
                                      label: 'Search',
                                      color: scheme.secondary,
                                      onTap: () {
                                        setState(() {
                                          selectedTab = 2;
                                        });

                                        _toggleDrawer();
                                      },
                                    ),

                                    _DrawerTile(
                                      icon: Icons.person_outline,
                                      label: 'Profile',
                                      color: scheme.primary,
                                      onTap: () {
                                        setState(() {
                                          selectedTab = 3;
                                        });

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

                                    _DrawerTile(
                                      icon: Icons.logout,
                                      label: 'Logout',
                                      color: Colors.red,
                                      onTap: () => _confirmLogout(),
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

      floatingActionButton: FloatingActionButton.extended(
        onPressed: () {
          _open(const CategoryScreen());
        },
        icon: const Icon(Icons.add_a_photo_outlined),
        label: const Text(
          'Report Issue',
          style: TextStyle(fontWeight: FontWeight.w800),
        ),
        backgroundColor: scheme.primary,
        foregroundColor: scheme.onPrimary,
      ),

      bottomNavigationBar: NavigationBar(
        selectedIndex: selectedTab,
        onDestinationSelected: (value) {
          setState(() {
            selectedTab = value;
          });
        },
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

    return _buildDashboardBody(scheme);
  }

  Widget _buildDashboardBody(ColorScheme scheme) {
    final profile = UserProfileStore.instance.profile;

    return ListView(
      padding: const EdgeInsets.fromLTRB(18, 12, 18, 22),
      children: [
        if (_hasStreamError) ...[
          const Padding(
            padding: EdgeInsets.all(16.0),
            child: Text(
              'Unable to load reports. Please check your connection and try again.',
              style: TextStyle(color: Colors.red),
            ),
          ),
          const SizedBox(height: 14),
        ],

        _WelcomeSection(profile: profile, scheme: scheme),

        const SizedBox(height: 14),

        // Prominent Report an Issue Banner
        InkWell(
          onTap: () {
            _open(const CategoryScreen());
          },
          borderRadius: BorderRadius.circular(16),
          child: Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              gradient: LinearGradient(
                colors: [scheme.primary, scheme.secondary],
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              ),
              borderRadius: BorderRadius.circular(16),
              boxShadow: [
                BoxShadow(
                  color: scheme.primary.withValues(alpha: 0.3),
                  blurRadius: 10,
                  offset: const Offset(0, 4),
                ),
              ],
            ),
            child: Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: 0.2),
                    shape: BoxShape.circle,
                  ),
                  child: const Icon(
                    Icons.add_a_photo_outlined,
                    color: Colors.white,
                    size: 28,
                  ),
                ),

                const SizedBox(width: 14),

                const Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Report an Issue',
                        style: TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.w800,
                          color: Colors.white,
                        ),
                      ),
                      SizedBox(height: 3),
                      Text(
                        'Report potholes, water leaks, sanitation & more',
                        style: TextStyle(fontSize: 12, color: Colors.white70),
                      ),
                    ],
                  ),
                ),

                const Icon(
                  Icons.arrow_forward_ios_rounded,
                  color: Colors.white,
                  size: 18,
                ),
              ],
            ),
          ),
        ),

        const SizedBox(height: 20),

        // Personal Statistics Section
        Text(
          'My Reports',
          style: Theme.of(context).textTheme.titleLarge?.copyWith(
            fontWeight: FontWeight.w800,
            color: scheme.onSurface,
          ),
        ),

        const SizedBox(height: 12),

        GridView.count(
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          crossAxisCount: 2,
          crossAxisSpacing: 10,
          mainAxisSpacing: 10,
          childAspectRatio: 1.6,
          children: [
            _StatCard(
              icon: Icons.receipt_long_outlined,
              color: scheme.primary,
              label: 'My Total Reports',
              value: _reports.length.toString(),
            ),

            _StatCard(
              icon: Icons.pending_outlined,
              color: Colors.amber,
              label: 'Pending / Review',
              value: _reports
                  .where(
                    (r) => r.status == 'Reported' || r.status == 'Verified',
                  )
                  .length
                  .toString(),
            ),

            _StatCard(
              icon: Icons.schedule_outlined,
              color: Colors.orange,
              label: 'Awaiting Admin Review',
              value: _reports
                  .where((r) => r.status == 'Submitted for verification')
                  .length
                  .toString(),
            ),

            _StatCard(
              icon: Icons.remove_circle_outlined,
              color: Colors.red,
              label: 'Rejected',
              value: _reports
                  .where((r) => r.status == 'Rejected')
                  .length
                  .toString(),
            ),
          ],
        ),

        const SizedBox(height: 24),

        // Public City Statistics Section
        Text(
          'City Overview',
          style: Theme.of(context).textTheme.titleLarge?.copyWith(
            fontWeight: FontWeight.w800,
            color: scheme.onSurface,
          ),
        ),

        const SizedBox(height: 12),

        if (_cityStatsError != null) ...[
          Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: Text(
              _cityStatsError!,
              style: const TextStyle(color: Colors.red, fontSize: 12.5),
            ),
          ),
        ] else if (!_isCityStatsLoading && !_cityStatsExists) ...[
          Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: Text(
              'City-wide statistics are not available yet. They update when an admin reviews the dashboard.',
              style: TextStyle(color: scheme.onSurfaceVariant, fontSize: 12.5),
            ),
          ),
        ],

        GridView.count(
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          crossAxisCount: 2,
          crossAxisSpacing: 10,
          mainAxisSpacing: 10,
          childAspectRatio: 1.6,
          children: [
            _CityStatCard(
              icon: Icons.assignment_outlined,
              color: scheme.primary,
              label: 'Total Reports',
              value: _cityStatValue(_cityStats.totalReports.toString()),
            ),

            _CityStatCard(
              icon: Icons.schedule_outlined,
              color: Colors.orange,
              label: 'Submitted / Pending',
              value: _cityStatValue(
                _cityStats.submittedOrPendingCount.toString(),
              ),
            ),

            _CityStatCard(
              icon: Icons.timelapse_outlined,
              color: Colors.blue,
              label: 'In Progress',
              value: _cityStatValue(
                _cityStats.activeInProgressCount.toString(),
              ),
            ),

            _CityStatCard(
              icon: Icons.check_circle_outline,
              color: Colors.green,
              label: 'Resolved / Solved',
              value: _cityStatValue(_cityStats.resolvedCount.toString()),
            ),

            _CityStatCard(
              icon: Icons.remove_circle_outlined,
              color: Colors.red,
              label: 'Rejected Reports',
              value: _cityStatValue(_cityStats.rejectedCount.toString()),
            ),

            _CityStatCard(
              icon: Icons.analytics_outlined,
              color: scheme.primary,
              label: 'Resolution Rate',
              value: _cityStatValue(_cityStats.formattedResolutionRate),
            ),
          ],
        ),

        const SizedBox(height: 24),

        Row(
          children: [
            Expanded(
              child: Text(
                'My Recent Reports',
                style: Theme.of(context).textTheme.titleMedium?.copyWith(
                  fontWeight: FontWeight.bold,
                  color: scheme.onSurface,
                ),
              ),
            ),

            TextButton(
              onPressed: () => _open(const MyReportsScreen()),
              child: const Text('View all'),
            ),
          ],
        ),

        const SizedBox(height: 10),

        if (_reports.isEmpty)
          _EmptyStateCard(
            icon: Icons.location_city_outlined,
            title: 'No reports yet',
            detail: 'Your submitted reports will show here.',
            color: scheme.primary,
          )
        else
          ..._reports
              .take(3)
              .map(
                (report) => _ReportListTile(
                  report: report,
                  onTap: () {
                    _open(ReportTrackingScreen(report: report));
                  },
                ),
              ),

        const SizedBox(height: 24),

        Text(
          'More',
          style: Theme.of(context).textTheme.titleMedium?.copyWith(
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
                onTap: () {
                  _open(const IncidentHistoryScreen());
                },
              ),

              const Divider(height: 1),

              ListTile(
                leading: const Icon(Icons.help_outline),
                title: const Text('Help and FAQs'),
                trailing: const Icon(Icons.chevron_right),
                onTap: () {
                  _open(const HelpScreen());
                },
              ),
            ],
          ),
        ),
      ],
    );
  }

  String _cityStatValue(String actualValue) {
    if (_isCityStatsLoading) return '...';
    if (_cityStatsError != null || !_cityStatsExists) return '-';
    return actualValue;
  }

  void _open(Widget page) {
    Navigator.push(context, MaterialPageRoute(builder: (_) => page));
  }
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
              : const AssetImage('assets/profile.jpg'),
          child: null,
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
            style: TextStyle(
              color: Theme.of(context).colorScheme.onSurfaceVariant,
            ),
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

/// A statistic card for the dashboard.
class _StatCard extends StatelessWidget {
  const _StatCard({
    required this.icon,
    required this.color,
    required this.label,
    required this.value,
  });

  final IconData icon;
  final Color color;
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;

    return Card(
      elevation: 1,
      shadowColor: Colors.black.withValues(alpha: 0.05),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
        side: BorderSide(color: colors.outline),
      ),
      child: Padding(
        padding: const EdgeInsets.all(10),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, color: color, size: 18),

            const SizedBox(height: 4),

            Text(
              value,
              style: TextStyle(
                fontSize: 17,
                fontWeight: FontWeight.w800,
                color: color,
              ),
            ),

            const SizedBox(height: 2),

            Text(
              label,
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 10,
                color: colors.onSurfaceVariant,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// A city overview statistic card.
class _CityStatCard extends StatelessWidget {
  const _CityStatCard({
    required this.icon,
    required this.color,
    required this.label,
    required this.value,
  });

  final IconData icon;
  final Color color;
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;

    return Card(
      elevation: 1,
      shadowColor: Colors.black.withValues(alpha: 0.05),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
        side: BorderSide(color: colors.outline),
      ),
      child: Padding(
        padding: const EdgeInsets.all(10),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, color: color, size: 18),

            const SizedBox(height: 4),

            Text(
              value,
              style: TextStyle(
                fontSize: 17,
                fontWeight: FontWeight.w800,
                color: color,
              ),
            ),

            const SizedBox(height: 2),

            Text(
              label,
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 10,
                color: colors.onSurfaceVariant,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// A list tile for a report in the recent reports list.
class _ReportListTile extends StatelessWidget {
  const _ReportListTile({required this.report, required this.onTap});

  final LocalIssueReport report;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;

    return Card(
      elevation: 1,
      shadowColor: Colors.black.withValues(alpha: 0.05),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
        side: BorderSide(color: colors.outline),
      ),
      child: ListTile(
        leading: CircleAvatar(
          backgroundColor: colors.primaryContainer,
          foregroundColor: colors.primary,
          child: Icon(Icons.report_outlined, color: colors.primary),
        ),

        title: Text(
          report.description,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(color: colors.onSurface),
        ),

        subtitle: Text(
          '${report.id} · ${report.address}\n${report.status}',
          style: TextStyle(color: colors.onSurfaceVariant, fontSize: 12.5),
        ),

        isThreeLine: true,
        onTap: onTap,
      ),
    );
  }
}
