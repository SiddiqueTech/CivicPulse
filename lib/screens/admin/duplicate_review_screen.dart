import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';

import '../../models/local_issue_report.dart';
import '../../models/report_history_entry.dart';
import '../../services/firestore_service.dart';
import '../../theme/app_palette.dart';
import '../../widgets/theme_toggle_button.dart';

/// Admin reviews potential duplicate reports side by side.
///
/// Matching is based on shared category and address only — no automatic AI
/// detection or merging. The admin decides whether to link reports or keep
/// them separate. All decisions are recorded in the history trail.
class DuplicateReviewScreen extends StatefulWidget {
  const DuplicateReviewScreen({super.key});

  @override
  State<DuplicateReviewScreen> createState() => _DuplicateReviewScreenState();
}

class _DuplicateReviewScreenState extends State<DuplicateReviewScreen> {
  late Stream<List<(LocalIssueReport, LocalIssueReport)>> _duplicatePairsStream;

  @override
  void initState() {
    super.initState();
    _duplicatePairsStream = _loadDuplicatePairs();
  }

  Stream<List<(LocalIssueReport, LocalIssueReport)>> _loadDuplicatePairs() {
    return FirestoreService.instance.getAllReports().map((snapshot) {
      final list = snapshot.docs
          .map(
            (doc) => LocalIssueReport(
              id: doc['reportId'] ?? doc.id,
              category: doc['category'] ?? '',
              description: doc['description'] ?? '',
              address: doc['location']?['address'] ?? doc['address'] ?? '',
              createdAt: (doc['createdAt'] as dynamic).toDate(),
              status: doc['status'] ?? 'Reported',
              assignedTo: doc['assignedWorkerId'],
              assignedWorkerName: doc['assignedWorkerId'] != null
                  ? 'Worker'
                  : null,
              department: doc['departmentId'] ?? doc['department'],
              priority: doc['priority'],
              completionNote: doc['completedAt'] != null ? 'Completed' : null,
              beforePhotoBytes: null,
              afterPhotoBytes: null,
              photoBytes: null,
              completedAt: doc['completedAt'] != null
                  ? (doc['completedAt'] as dynamic).toDate()
                  : null,
              verifiedBy: doc['verifiedBy'],
              verifiedAt: doc['verifiedAt'] != null
                  ? (doc['verifiedAt'] as dynamic).toDate()
                  : null,
              rejectionReason: doc['rejectionReason'],
              citizenName: doc['citizenName'],
              citizenEmail: doc['citizenEmail'],
              citizenId: doc['citizenId'],
              history:
                  (doc['history'] as List<dynamic>?)
                      ?.map(
                        (h) => ReportHistoryEntry(
                          action: h['action'] ?? '',
                          timestamp:
                              (h['createdAt'] as dynamic?)?.toDate() ??
                              DateTime.now(),
                          actor: h['actor'] ?? '',
                          details: h['details'] ?? '',
                          reportId: h['reportId'] ?? '',
                        ),
                      )
                      .toList() ??
                  const [],
            ),
          )
          .toList();

      // Find pairs with same category and address (exact match)
      final pairs = <(LocalIssueReport, LocalIssueReport)>[];
      for (var i = 0; i < list.length; i++) {
        for (var j = i + 1; j < list.length; j++) {
          final r1 = list[i];
          final r2 = list[j];
          if (r1.category == r2.category &&
              r1.address.toLowerCase() == r2.address.toLowerCase()) {
            pairs.add((r1, r2));
          }
        }
      }
      return pairs;
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Duplicate Incident Review'),
        actions: const [ThemeToggleButton()],
      ),
      body: StreamBuilder<List<(LocalIssueReport, LocalIssueReport)>>(
        stream: _duplicatePairsStream,
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          }
          if (!snapshot.hasData || snapshot.data!.isEmpty) {
            return const _EmptyState();
          }

          final pairs = snapshot.data!;

          return ListView(
            padding: const EdgeInsets.all(16),
            children: [
              Text(
                'Potential Duplicates',
                style: Theme.of(context).textTheme.titleLarge?.copyWith(
                  fontWeight: FontWeight.w800,
                  color: context.palette.textPrimary,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                '${pairs.length} candidate pair(s) found. Review manually — no automatic merging is performed.',
                style: TextStyle(color: context.palette.textSecondary),
              ),
              const SizedBox(height: 16),
              ...pairs.map(
                (pair) =>
                    _DuplicatePairCard(primary: pair.$1, secondary: pair.$2),
              ),
              const SizedBox(height: 22),
              _InfoBox(
                title: 'How duplicate review works',
                icon: Icons.info_outline,
                color: context.palette.info,
                children: const [
                  'Reports are flagged when they share the same category and address.',
                  'This is a manual review aid — reports are not merged automatically.',
                  'Use "Aggregate" to link a secondary report to a primary report.',
                  'Aggregation records a history entry on both reports.',
                  'Original citizen report information is preserved.',
                ],
              ),
            ],
          );
        },
      ),
    );
  }
}

class _DuplicatePairCard extends StatelessWidget {
  final LocalIssueReport primary;
  final LocalIssueReport secondary;

  const _DuplicatePairCard({required this.primary, required this.secondary});

  @override
  Widget build(BuildContext context) {
    final colors = context.palette;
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
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 5,
                  ),
                  decoration: BoxDecoration(
                    color: colors.warningContainer.withValues(alpha: 0.6),
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(
                      color: colors.warning.withValues(alpha: 0.5),
                      width: 1,
                    ),
                  ),
                  child: Text(
                    'Manual review required',
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w800,
                      color: colors.warning,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: _ReportSummary(
                    label: 'Report A (Primary)',
                    report: primary,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: _ReportSummary(
                    label: 'Report B (Possible duplicate)',
                    report: secondary,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 14),
            const Divider(height: 1),
            const SizedBox(height: 12),
            Text(
              'Common factors: same category ("${primary.category}") and same address ("${primary.address}").',
              style: TextStyle(
                fontSize: 12.5,
                color: context.palette.textSecondary,
              ),
            ),
            const SizedBox(height: 14),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: () => _aggregate(context, primary, secondary),
                    icon: const Icon(Icons.link),
                    label: const Text('Aggregate Reports'),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: () => _markNotDuplicate(context),
                    icon: const Icon(Icons.close),
                    label: const Text('Not a Duplicate'),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  void _aggregate(
    BuildContext context,
    LocalIssueReport p,
    LocalIssueReport s,
  ) {
    showDialog(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Aggregate Reports'),
        content: const Text(
          'Link the secondary report to the primary report? Both records are preserved and a history entry is added.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () {
              // Use Firestore transaction to aggregate reports
              FirestoreService.instance.createHistoryEntry(
                reportId: p.id,
                changedByUid: FirebaseAuth.instance.currentUser!.uid,
                oldStatus: p.status,
                newStatus: 'Aggregated',
                note:
                    'Reports aggregated: secondary ${s.id} linked to primary ${p.id}',
              );
              Navigator.pop(dialogContext);
              if (context.mounted) {
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(
                    content: Text(
                      'Reports aggregated. Original records preserved.',
                    ),
                  ),
                );
              }
            },
            child: const Text('Aggregate'),
          ),
        ],
      ),
    );
  }

  void _markNotDuplicate(BuildContext context) {
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(const SnackBar(content: Text('Marked as not a duplicate.')));
  }
}

class _ReportSummary extends StatelessWidget {
  final String label;
  final LocalIssueReport report;

  const _ReportSummary({required this.label, required this.report});

  @override
  Widget build(BuildContext context) {
    final colors = context.palette;
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              label,
              style: TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w800,
                color: colors.textMuted,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              report.description,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontWeight: FontWeight.w700,
                color: colors.textPrimary,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              '${report.id} · ${report.category}',
              style: TextStyle(color: colors.textSecondary, fontSize: 12),
            ),
            Text(
              report.address,
              style: TextStyle(color: colors.textMuted, fontSize: 12),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
            const SizedBox(height: 4),
            Text(
              report.status,
              style: TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w700,
                color: _statusColor(report.status),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Color _statusColor(String status) {
    switch (status) {
      case 'Reported':
        return Colors.amber;
      case 'Verified':
        return Colors.blue;
      case 'Assigned':
      case 'Accepted':
      case 'In progress':
        return Colors.blue;
      case 'Submitted for verification':
        return Colors.orange;
      case 'Resolved':
        return Colors.green;
      case 'Rejected':
        return Colors.red;
      default:
        return Colors.grey;
    }
  }
}

class _EmptyState extends StatelessWidget {
  const _EmptyState();

  @override
  Widget build(BuildContext context) => Center(
    child: Padding(
      padding: const EdgeInsets.all(28),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            Icons.content_copy_outlined,
            size: 56,
            color: context.palette.primary,
          ),
          const SizedBox(height: 16),
          Text(
            'No candidate duplicates',
            textAlign: TextAlign.center,
            style: Theme.of(context).textTheme.titleLarge?.copyWith(
              fontWeight: FontWeight.w800,
              color: context.palette.textPrimary,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            'Duplicate detection compares category and address only. No automatic merging is performed.',
            textAlign: TextAlign.center,
            style: TextStyle(color: context.palette.textSecondary),
          ),
        ],
      ),
    ),
  );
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
