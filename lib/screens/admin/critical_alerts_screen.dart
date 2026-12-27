import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';

import '../../models/critical_alert.dart';
import '../../models/department.dart';
import '../../models/local_issue_report.dart';
import '../../services/firestore_service.dart';
import '../../services/worker_approval.dart';
import '../../theme/app_palette.dart';
import '../../widgets/theme_toggle_button.dart';
import 'assign_incident_screen.dart';
import 'incident_details_screen.dart';

/// Admin-only Critical Alerts from Smart Critical Detection.
///
/// Each alert explains WHY it fired (reports, area, time, citizens),
/// shows the zone on a map, lists the cluster reports, and suggests
/// an approved worker from the matching department. The system only
/// suggests — the Admin always makes the assignment.
class CriticalAlertsScreen extends StatelessWidget {
  const CriticalAlertsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final colors = context.palette;
    return Scaffold(
      appBar: AppBar(
        title: const Text('Critical Alerts'),
        actions: const [ThemeToggleButton()],
      ),
      body: StreamBuilder<QuerySnapshot>(
        stream: FirestoreService.instance.getCriticalAlertsStream(),
        builder: (context, snapshot) {
          if (snapshot.hasError) {
            return Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Text(
                  'Could not load critical alerts. '
                  'Make sure the latest Firestore rules are published.',
                  textAlign: TextAlign.center,
                  style: TextStyle(color: colors.textSecondary),
                ),
              ),
            );
          }
          if (!snapshot.hasData) {
            return const Center(child: CircularProgressIndicator());
          }
          final alerts =
              snapshot.data!.docs.map(CriticalAlert.fromFirestore).toList()
                ..sort((a, b) => b.riskScore.compareTo(a.riskScore));
          if (alerts.isEmpty) {
            return Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      Icons.shield_outlined,
                      size: 48,
                      color: colors.success,
                    ),
                    const SizedBox(height: 12),
                    Text(
                      'No critical zones right now',
                      style: TextStyle(
                        fontSize: 17,
                        fontWeight: FontWeight.w700,
                        color: colors.textPrimary,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      'When many reports arrive from the same area in a '
                      'short time, the alert will appear here.',
                      textAlign: TextAlign.center,
                      style: TextStyle(color: colors.textSecondary),
                    ),
                  ],
                ),
              ),
            );
          }
          return ListView.builder(
            padding: const EdgeInsets.all(16),
            itemCount: alerts.length,
            itemBuilder: (context, i) => _AlertCard(alert: alerts[i]),
          );
        },
      ),
    );
  }
}

class _AlertCard extends StatefulWidget {
  const _AlertCard({required this.alert});

  final CriticalAlert alert;

  @override
  State<_AlertCard> createState() => _AlertCardState();
}

class _AlertCardState extends State<_AlertCard> {
  bool _expanded = false;
  bool _busy = false;

  Future<void> _setStatus(String status) async {
    setState(() => _busy = true);
    try {
      await FirestoreService.instance.updateCriticalAlertStatus(
        widget.alert.id,
        status,
      );
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            status == 'resolved'
                ? 'Critical alert resolved.'
                : 'Critical alert acknowledged.',
          ),
        ),
      );
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(FirestoreService.friendlyError(error))),
      );
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  String _timeAgo(DateTime? time) {
    if (time == null) return '';
    final diff = DateTime.now().difference(time);
    if (diff.inMinutes < 1) return 'just now';
    if (diff.inMinutes < 60) return '${diff.inMinutes} min ago';
    if (diff.inHours < 24) return '${diff.inHours} h ago';
    return '${diff.inDays} d ago';
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.palette;
    final alert = widget.alert;
    final accent = alert.isCritical ? colors.error : colors.warning;
    final accentBg = alert.isCritical
        ? colors.errorContainer
        : colors.warningContainer;

    return Card(
      margin: const EdgeInsets.only(bottom: 14),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: accentBg,
                    shape: BoxShape.circle,
                  ),
                  child: Icon(
                    Icons.warning_amber_rounded,
                    color: accent,
                    size: 24,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        alert.isCritical
                            ? 'Critical Zone — ${alert.dominantCategory}'
                            : 'Watch Zone — ${alert.dominantCategory}',
                        style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w800,
                          color: colors.textPrimary,
                        ),
                      ),
                      Text(
                        '${alert.reportCount} reports • '
                        '${alert.distinctReporters} citizens • '
                        '${_timeAgo(alert.lastDetectedAt)}'
                        '${alert.status == 'acknowledged' ? ' • Acknowledged' : ''}',
                        style: TextStyle(
                          fontSize: 13,
                          color: colors.textSecondary,
                        ),
                      ),
                    ],
                  ),
                ),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 6,
                  ),
                  decoration: BoxDecoration(
                    color: accent,
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Text(
                    'Risk ${alert.riskScore.round()}',
                    style: const TextStyle(
                      color: Colors.white,
                      fontWeight: FontWeight.w800,
                      fontSize: 13,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            // Explainability: exactly why the system fired.
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: colors.surfaceAlt,
                borderRadius: BorderRadius.circular(12),
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Icon(
                    Icons.psychology_outlined,
                    size: 20,
                    color: colors.primary,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      alert.explanation.isEmpty
                          ? 'Multiple reports clustered in one area.'
                          : alert.explanation,
                      style: TextStyle(color: colors.textPrimary),
                    ),
                  ),
                ],
              ),
            ),
            if (alert.areaAddress.isNotEmpty) ...[
              const SizedBox(height: 8),
              Row(
                children: [
                  Icon(
                    Icons.location_on_outlined,
                    size: 18,
                    color: colors.textSecondary,
                  ),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(
                      alert.areaAddress,
                      style: TextStyle(color: colors.textSecondary),
                    ),
                  ),
                ],
              ),
            ],
            const SizedBox(height: 12),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                OutlinedButton.icon(
                  onPressed: () => setState(() => _expanded = !_expanded),
                  icon: Icon(_expanded ? Icons.expand_less : Icons.expand_more),
                  label: Text(_expanded ? 'Hide details' : 'View zone'),
                ),
                if (alert.isActive)
                  OutlinedButton(
                    onPressed: _busy ? null : () => _setStatus('acknowledged'),
                    child: const Text('Acknowledge'),
                  ),
                FilledButton(
                  onPressed: _busy ? null : () => _setStatus('resolved'),
                  child: const Text('Mark resolved'),
                ),
              ],
            ),
            if (_expanded) ...[
              const SizedBox(height: 14),
              _ZoneMap(alert: alert),
              const SizedBox(height: 14),
              _SuggestedWorker(alert: alert),
              const SizedBox(height: 14),
              Text(
                'Reports in this zone',
                style: TextStyle(
                  fontWeight: FontWeight.w800,
                  color: colors.textPrimary,
                ),
              ),
              const SizedBox(height: 8),
              _ClusterReports(alert: alert),
            ],
          ],
        ),
      ),
    );
  }
}

class _ZoneMap extends StatelessWidget {
  const _ZoneMap({required this.alert});

  final CriticalAlert alert;

  @override
  Widget build(BuildContext context) {
    final colors = context.palette;
    final center = LatLng(alert.centerLatitude, alert.centerLongitude);
    return Container(
      height: 220,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: colors.border),
      ),
      clipBehavior: Clip.antiAlias,
      child: FlutterMap(
        options: MapOptions(initialCenter: center, initialZoom: 15),
        children: [
          TileLayer(
            urlTemplate: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
            userAgentPackageName: 'com.example.civic_pulse',
          ),
          CircleLayer(
            circles: [
              CircleMarker(
                point: center,
                radius: alert.radiusMeters < 120 ? 120 : alert.radiusMeters,
                useRadiusInMeter: true,
                color: colors.error.withValues(alpha: 0.18),
                borderColor: colors.error,
                borderStrokeWidth: 2,
              ),
            ],
          ),
          MarkerLayer(
            markers: [
              Marker(
                point: center,
                width: 44,
                height: 44,
                alignment: Alignment.topCenter,
                child: Icon(Icons.location_on, size: 40, color: colors.error),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

/// Suggests an approved worker from the matching department with the
/// lightest current load. Workers have no live location in the app,
/// so this is honestly a department + availability suggestion, not a
/// distance claim. Admin still assigns manually.
class _SuggestedWorker extends StatelessWidget {
  const _SuggestedWorker({required this.alert});

  final CriticalAlert alert;

  bool _approved(Map<String, dynamic> data) {
    return workerApprovalFromProfile(data) == WorkerApprovalState.approved;
  }

  bool _matchesDepartment(Map<String, dynamic> data) {
    final deptId = canonicalDepartmentId(
      alert.departmentId ?? departmentIdForCategory(alert.dominantCategory),
    );
    if (deptId.isEmpty) return true;
    return workerBelongsToDepartment(data, deptId);
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.palette;
    return StreamBuilder<QuerySnapshot>(
      stream: FirestoreService.instance.getWorkersStream(),
      builder: (context, snapshot) {
        String text;
        if (!snapshot.hasData) {
          text = 'Finding a suggested worker…';
        } else {
          final candidates =
              snapshot.data!.docs
                  .map((d) {
                    final raw = d.data();
                    return raw is Map<String, dynamic>
                        ? raw
                        : <String, dynamic>{};
                  })
                  .where((data) => _approved(data) && _matchesDepartment(data))
                  .toList()
                ..sort((a, b) {
                  final la = a['assignedTaskCount'] is num
                      ? (a['assignedTaskCount'] as num).toInt()
                      : 0;
                  final lb = b['assignedTaskCount'] is num
                      ? (b['assignedTaskCount'] as num).toInt()
                      : 0;
                  return la.compareTo(lb);
                });
          if (candidates.isEmpty) {
            text =
                'No approved worker available in this department yet. '
                'The zone stays flagged until one is assigned.';
          } else {
            final w = candidates.first;
            final name = (w['name'] ?? 'Worker').toString();
            final load = w['assignedTaskCount'] is num
                ? (w['assignedTaskCount'] as num).toInt()
                : 0;
            text =
                'Suggested worker: $name '
                '(matching department, $load active task${load == 1 ? '' : 's'}). '
                'Open a report below to assign.';
          }
        }
        return Container(
          width: double.infinity,
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: colors.primaryContainer,
            borderRadius: BorderRadius.circular(12),
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(
                Icons.engineering_outlined,
                size: 20,
                color: colors.onPrimaryContainer,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  text,
                  style: TextStyle(color: colors.onPrimaryContainer),
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}

class _ClusterReports extends StatelessWidget {
  const _ClusterReports({required this.alert});

  final CriticalAlert alert;

  @override
  Widget build(BuildContext context) {
    final colors = context.palette;
    return FutureBuilder<List<DocumentSnapshot>>(
      future: FirestoreService.instance.getReportsByIds(alert.reportIds),
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Padding(
            padding: EdgeInsets.symmetric(vertical: 12),
            child: Center(child: CircularProgressIndicator()),
          );
        }
        if (snapshot.hasError || !snapshot.hasData) {
          return Text(
            'Could not load the zone reports.',
            style: TextStyle(color: colors.textSecondary),
          );
        }
        final reports = snapshot.data!.map((doc) {
          final raw = doc.data();
          final data = raw is Map<String, dynamic> ? raw : <String, dynamic>{};
          return LocalIssueReport.fromMap(doc.id, data);
        }).toList();
        if (reports.isEmpty) {
          return Text(
            'These reports are no longer available.',
            style: TextStyle(color: colors.textSecondary),
          );
        }
        return Column(
          children: reports.map((report) {
            final canAssign = report.status == 'Verified';
            return ListTile(
              contentPadding: EdgeInsets.zero,
              leading: Icon(Icons.report_outlined, color: colors.primary),
              title: Text(
                '${report.category} — ${report.status}',
                style: TextStyle(
                  fontWeight: FontWeight.w700,
                  color: colors.textPrimary,
                ),
              ),
              subtitle: Text(
                report.address.isEmpty ? report.description : report.address,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(color: colors.textSecondary),
              ),
              trailing: canAssign
                  ? FilledButton(
                      onPressed: () => Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (_) => AssignIncidentScreen(report: report),
                        ),
                      ),
                      child: const Text('Assign'),
                    )
                  : const Icon(Icons.chevron_right),
              onTap: () => Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (_) => AdminIncidentDetailsScreen(report: report),
                ),
              ),
            );
          }).toList(),
        );
      },
    );
  }
}
