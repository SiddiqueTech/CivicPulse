import 'dart:math' as math;

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';

import '../../models/city_stats.dart';
import '../../models/department.dart';
import '../../services/firestore_service.dart';
import '../../theme/app_palette.dart';
import '../../widgets/stat_card.dart';
import '../../widgets/theme_toggle_button.dart';

/// Admin Statistics screen (formerly the placeholder "Analytics" screen).
///
/// Computes exact counts from the admin reports stream, keeps the
/// `city_stats/overview` aggregate in sync for citizen/worker overviews,
/// and renders hand-built bars/donut (no chart package).
class AnalyticsScreen extends StatefulWidget {
  const AnalyticsScreen({super.key});

  @override
  State<AnalyticsScreen> createState() => _AnalyticsScreenState();
}

class _AnalyticsScreenState extends State<AnalyticsScreen> {
  String? _lastSyncedSignature;

  @override
  void initState() {
    super.initState();
    // Rejected reports are deleted from the database; only the count is
    // kept. Clean up any rejected documents that still exist.
    FirestoreService.instance.migrateRejectedReportsToCounter();
  }

  void _syncCityStatsIfChanged(CityStats stats) {
    if (stats.signature == _lastSyncedSignature) return;
    _lastSyncedSignature = stats.signature;
    FirestoreService.instance.updateCityStats(stats.toMap()).catchError((
      Object error,
    ) {
      debugPrint('Failed to sync city_stats/overview: $error');
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Statistics'),
        actions: const [ThemeToggleButton()],
      ),
      body: StreamBuilder<DocumentSnapshot>(
        stream: FirestoreService.instance.getCityStatsStream(),
        builder: (context, statsSnapshot) {
          final rejectedDeletedCount = statsSnapshot.hasData
              ? CityStats.fromFirestore(
                  statsSnapshot.data!,
                ).rejectedDeletedCount
              : 0;
          return StreamBuilder<QuerySnapshot>(
            stream: FirestoreService.instance.getAllReports(),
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
              final docs = snapshot.data?.docs ?? const [];
              final rawMaps = <Map<String, dynamic>>[];
              var last7Days = 0;
              var last30Days = 0;
              final now = DateTime.now();
              for (final doc in docs) {
                final data = doc.data();
                if (data is! Map<String, dynamic>) continue;
                rawMaps.add(data);
                final created = data['createdAt'];
                DateTime? createdAt;
                if (created is Timestamp) createdAt = created.toDate();
                if (created is DateTime) createdAt = created;
                if (createdAt != null) {
                  final age = now.difference(createdAt);
                  if (!age.isNegative && age.inDays < 7) last7Days++;
                  if (!age.isNegative && age.inDays < 30) last30Days++;
                }
              }
              final stats = CityStats.fromReportMaps(
                rawMaps,
                rejectedDeletedCount: rejectedDeletedCount,
              );
              WidgetsBinding.instance.addPostFrameCallback((_) {
                if (mounted) _syncCityStatsIfChanged(stats);
              });
              return StatisticsView(
                stats: stats,
                reportsLast7Days: last7Days,
                reportsLast30Days: last30Days,
              );
            },
          );
        },
      ),
    );
  }
}

/// Presentational statistics content (testable without Firestore).
class StatisticsView extends StatelessWidget {
  const StatisticsView({
    super.key,
    required this.stats,
    this.reportsLast7Days = 0,
    this.reportsLast30Days = 0,
  });

  final CityStats stats;
  final int reportsLast7Days;
  final int reportsLast30Days;

  @override
  Widget build(BuildContext context) {
    final colors = context.palette;
    final statusRows = <(String, int)>[
      ('Reported', stats.reportedCount),
      ('Verified', stats.verifiedCount),
      ('Assigned', stats.assignedCount),
      ('Accepted', stats.acceptedCount),
      ('In progress', stats.inProgressCount),
      ('Submitted for verification', stats.submittedForVerificationCount),
      ('Resolved', stats.resolvedCount),
      ('Rejected', stats.rejectedCount),
      if (stats.otherStatusCount > 0) ('Other', stats.otherStatusCount),
    ];
    final categories = stats.categoryCounts.entries.toList()
      ..sort((a, b) => b.value.compareTo(a.value));
    final departments = stats.departmentCounts.entries.toList()
      ..sort((a, b) => b.value.total.compareTo(a.value.total));

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Container(
          padding: const EdgeInsets.all(20),
          decoration: BoxDecoration(
            gradient: LinearGradient(
              colors: [colors.primary, colors.accent],
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
            ),
            borderRadius: BorderRadius.circular(24),
          ),
          child: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Total Reports',
                      style: TextStyle(
                        color: Colors.white70,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    Text(
                      '${stats.totalReports}',
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 40,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                    Text(
                      'Resolution rate ${stats.formattedResolutionRate} '
                      '(${stats.resolvedCount} resolved)',
                      style: const TextStyle(color: Colors.white),
                    ),
                  ],
                ),
              ),
              _ResolutionDonut(rate: stats.resolutionRate / 100),
            ],
          ),
        ),
        const SizedBox(height: 16),
        if (stats.totalReports == 0)
          Card(
            child: Padding(
              padding: const EdgeInsets.all(20),
              child: Text(
                'No reports yet. Statistics will appear here as citizens '
                'submit reports.',
                style: TextStyle(color: colors.textMuted),
              ),
            ),
          ),
        LayoutBuilder(
          builder: (context, constraints) {
            final columns = constraints.maxWidth >= 520 ? 4 : 2;
            final tileWidth =
                (constraints.maxWidth - (columns - 1) * 10) / columns;
            final tiles = <(String, int, IconData)>[
              ('Pending Review', stats.pendingCount, Icons.hourglass_top),
              ('Verified', stats.verifiedCount, Icons.verified_outlined),
              ('Assigned', stats.assignedCount, Icons.assignment_ind_outlined),
              ('In Progress', stats.inProgressCount, Icons.engineering),
              (
                'Awaiting Verification',
                stats.submittedForVerificationCount,
                Icons.fact_check_outlined,
              ),
              ('Resolved', stats.resolvedCount, Icons.check_circle_outline),
              ('Rejected', stats.rejectedCount, Icons.cancel_outlined),
              ('Last 7 Days', reportsLast7Days, Icons.calendar_view_week),
            ];
            return Wrap(
              spacing: 10,
              runSpacing: 10,
              children: [
                for (final (label, value, icon) in tiles)
                  SizedBox(
                    width: tileWidth,
                    child: CivicStatCard(
                      value: '$value',
                      label: label,
                      icon: icon,
                    ),
                  ),
              ],
            );
          },
        ),
        const SizedBox(height: 8),
        Text(
          'Reports in last 30 days: $reportsLast30Days',
          style: TextStyle(color: colors.textMuted),
        ),
        const SizedBox(height: 20),
        const _SectionTitle('Reports by Status'),
        const SizedBox(height: 10),
        Card(
          margin: EdgeInsets.zero,
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              children: [
                for (final (label, value) in statusRows)
                  _BarRow(
                    label: label,
                    value: value,
                    total: stats.totalReports,
                    color: colors.statusColor(label),
                  ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 20),
        const _SectionTitle('Reports by Category'),
        const SizedBox(height: 10),
        Card(
          margin: EdgeInsets.zero,
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: categories.isEmpty
                ? Text(
                    'No category data yet.',
                    style: TextStyle(color: colors.textMuted),
                  )
                : Column(
                    children: [
                      for (final entry in categories)
                        _BarRow(
                          label: departmentNameFor(entry.key),
                          value: entry.value,
                          total: stats.totalReports,
                          color: colors.primary,
                        ),
                    ],
                  ),
          ),
        ),
        const SizedBox(height: 20),
        const _SectionTitle('Reports by Department'),
        const SizedBox(height: 10),
        Card(
          margin: EdgeInsets.zero,
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: departments.isEmpty
                ? Text(
                    'No department data yet.',
                    style: TextStyle(color: colors.textMuted),
                  )
                : Column(
                    children: [
                      for (final entry in departments) ...[
                        _BarRow(
                          label: departmentNameFor(entry.key),
                          value: entry.value.total,
                          total: stats.totalReports,
                          color: colors.accent,
                        ),
                        Padding(
                          padding: const EdgeInsets.only(left: 2, bottom: 10),
                          child: Text(
                            'Resolved ${entry.value.resolved} · '
                            'In progress ${entry.value.inProgress} · '
                            'Assigned ${entry.value.assigned}',
                            style: TextStyle(
                              color: colors.textMuted,
                              fontSize: 12,
                            ),
                          ),
                        ),
                      ],
                    ],
                  ),
          ),
        ),
        const SizedBox(height: 24),
      ],
    );
  }
}

class _SectionTitle extends StatelessWidget {
  const _SectionTitle(this.text);
  final String text;

  @override
  Widget build(BuildContext context) {
    return Text(
      text,
      style: Theme.of(
        context,
      ).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w900),
    );
  }
}

class _BarRow extends StatelessWidget {
  const _BarRow({
    required this.label,
    required this.value,
    required this.total,
    required this.color,
  });

  final String label;
  final int value;
  final int total;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final colors = context.palette;
    final fraction = total > 0 ? (value / total).clamp(0.0, 1.0) : 0.0;
    final percent = total > 0 ? (value / total * 100).round() : 0;
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  label,
                  style: const TextStyle(fontWeight: FontWeight.w700),
                ),
              ),
              Text(
                '$value ($percent%)',
                style: TextStyle(
                  color: colors.textMuted,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          ClipRRect(
            borderRadius: BorderRadius.circular(999),
            child: LinearProgressIndicator(
              value: fraction,
              minHeight: 10,
              backgroundColor: colors.surfaceAlt,
              valueColor: AlwaysStoppedAnimation<Color>(color),
            ),
          ),
        ],
      ),
    );
  }
}

class _ResolutionDonut extends StatelessWidget {
  const _ResolutionDonut({required this.rate});
  final double rate;

  @override
  Widget build(BuildContext context) {
    final percent = (rate.clamp(0.0, 1.0) * 100).round();
    return SizedBox(
      width: 92,
      height: 92,
      child: Stack(
        alignment: Alignment.center,
        children: [
          CustomPaint(
            size: const Size(92, 92),
            painter: _DonutPainter(rate.clamp(0.0, 1.0)),
          ),
          Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                '$percent%',
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 20,
                  fontWeight: FontWeight.w900,
                ),
              ),
              const Text(
                'resolved',
                style: TextStyle(color: Colors.white70, fontSize: 11),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _DonutPainter extends CustomPainter {
  const _DonutPainter(this.rate);
  final double rate;

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final radius = math.min(size.width, size.height) / 2 - 6;
    final background = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 10
      ..color = Colors.white.withValues(alpha: 0.35);
    final foreground = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 10
      ..strokeCap = StrokeCap.round
      ..color = Colors.white;
    canvas.drawCircle(center, radius, background);
    if (rate > 0) {
      canvas.drawArc(
        Rect.fromCircle(center: center, radius: radius),
        -math.pi / 2,
        math.pi * 2 * rate,
        false,
        foreground,
      );
    }
  }

  @override
  bool shouldRepaint(_DonutPainter oldDelegate) => oldDelegate.rate != rate;
}
