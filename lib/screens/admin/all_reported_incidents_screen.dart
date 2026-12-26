import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';

import '../../models/city_stats.dart';
import '../../models/local_issue_report.dart';
import '../../services/demo_civic_store.dart';
import '../../services/firestore_service.dart';
import '../../theme/app_palette.dart';
import '../../widgets/status_filter_chips.dart';
import 'incident_details_screen.dart';

/// Admin view of all citizen-submitted incidents.
///
/// Includes search, status/category/priority filters, and sorting.
/// Tapping an incident opens its details.
class AllReportedIncidentsScreen extends StatefulWidget {
  const AllReportedIncidentsScreen({super.key});

  @override
  State<AllReportedIncidentsScreen> createState() =>
      _AllReportedIncidentsScreenState();
}

class _AllReportedIncidentsScreenState
    extends State<AllReportedIncidentsScreen> {
  final _query = TextEditingController();
  String _status = 'All';
  String _category = 'All';
  String _priority = 'All';
  String _sort = 'Newest first';
  // Start with the newest 100 reports for speed. "Load more" raises the
  // limit, so every older report stays reachable (nothing is hidden).
  int _limit = 100;

  @override
  void initState() {
    super.initState();
    // Rejected reports are deleted from the database; only the count is
    // kept in Statistics. Clean up any that still exist.
    FirestoreService.instance.migrateRejectedReportsToCounter();
  }

  @override
  void dispose() {
    _query.dispose();
    super.dispose();
  }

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

  LocalIssueReport _reportFromDoc(QueryDocumentSnapshot doc) {
    final data = _safeMap(doc.data());
    final location = _safeMap(data['location']);
    final assignedWorkerId =
        _safeString(data['assignedWorkerId']) ??
        _safeString(data['assignedTo']);

    return LocalIssueReport(
      id: _safeString(data['reportId']) ?? doc.id,
      category: _safeString(data['category']) ?? 'Uncategorized',
      description: _safeString(data['description']) ?? '',
      address:
          _safeString(location['address'] ?? data['address']) ??
          'Address not available',
      createdAt: _safeDate(data['createdAt']),
      status: _safeString(data['status']) ?? 'Reported',
      assignedTo: assignedWorkerId,
      assignedWorkerName:
          _safeString(data['assignedWorkerName']) ??
          (assignedWorkerId != null ? 'Worker' : null),
      department: _safeString(data['departmentId'] ?? data['department']),
      priority: _safeString(data['priority']),
      completionNote: _safeString(data['completionNote']),
      completedAt: data['completedAt'] != null
          ? _safeDate(data['completedAt'])
          : null,
      verifiedBy: _safeString(data['verifiedBy']),
      verifiedAt: data['verifiedAt'] != null
          ? _safeDate(data['verifiedAt'])
          : null,
      rejectionReason: _safeString(data['rejectionReason']),
      citizenName: _safeString(data['citizenName']),
      citizenEmail: _safeString(data['citizenEmail']),
      citizenId: _safeString(data['citizenId']),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('All Reported Incidents')),
      body: SafeArea(
        child: StreamBuilder<QuerySnapshot>(
          stream: FirestoreService.instance.getAllReports(limit: _limit),
          builder: (context, snapshot) {
            if (snapshot.connectionState == ConnectionState.waiting &&
                !snapshot.hasData) {
              return const Center(child: CircularProgressIndicator());
            }
            if (snapshot.hasError) {
              return Center(
                child: Padding(
                  padding: const EdgeInsets.all(20),
                  child: Text(
                    FirestoreService.friendlyError(snapshot.error!),
                    textAlign: TextAlign.center,
                  ),
                ),
              );
            }

            final loadedDocs = snapshot.data?.docs ?? const [];
            final hasMore = loadedDocs.length >= _limit;
            final allReports = loadedDocs.map(_reportFromDoc).toList();

            final categoriesList = DemoCivicStore.instance.categories;

            final q = _query.text.toLowerCase();

            var reports = allReports.where((r) {
              final searchMatch =
                  '${r.category} ${r.description} ${r.address} ${r.id}'
                      .toLowerCase()
                      .contains(q);
              final statusMatch =
                  _status == 'All' ||
                  CityStats.normalizeStatus(r.status) == _status;
              final categoryMatch =
                  _category == 'All' || r.category == _category;
              final priorityMatch =
                  _priority == 'All' ||
                  r.priority == null ||
                  r.priority == _priority;

              return searchMatch &&
                  statusMatch &&
                  categoryMatch &&
                  priorityMatch;
            }).toList();

            reports.sort((a, b) {
              switch (_sort) {
                case 'Newest first':
                  return b.createdAt.compareTo(a.createdAt);
                case 'Oldest first':
                  return a.createdAt.compareTo(b.createdAt);
                case 'Status A-Z':
                  return a.status.compareTo(b.status);
                default:
                  return b.createdAt.compareTo(a.createdAt);
              }
            });

            return Column(
              children: [
                _FilterBar(
                  query: _query,
                  status: _status,
                  category: _category,
                  priority: _priority,
                  sort: _sort,
                  onStatusChanged: (v) => setState(() => _status = v),
                  onCategoryChanged: (v) => setState(() => _category = v),
                  onPriorityChanged: (v) => setState(() => _priority = v),
                  onSortChanged: (v) => setState(() => _sort = v),
                  onQueryChanged: (_) => setState(() {}),
                  categories: categoriesList,
                ),
                if (_status == 'Rejected')
                  StreamBuilder<DocumentSnapshot>(
                    stream: FirestoreService.instance.getCityStatsStream(),
                    builder: (context, statsSnap) {
                      final count = statsSnap.hasData
                          ? CityStats.fromFirestore(
                              statsSnap.data!,
                            ).rejectedCount
                          : 0;
                      return Padding(
                        padding: const EdgeInsets.fromLTRB(16, 10, 16, 0),
                        child: Text(
                          'Rejected reports are removed from the database. '
                          'Total rejected so far: $count',
                          style: TextStyle(
                            color: context.palette.textMuted,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      );
                    },
                  ),
                Expanded(
                  child: reports.isEmpty
                      ? const _EmptyState()
                      : ListView.separated(
                          padding: const EdgeInsets.all(14),
                          itemCount: reports.length,
                          separatorBuilder: (_, _) => const SizedBox(height: 8),
                          itemBuilder: (context, index) =>
                              _IncidentTile(report: reports[index]),
                        ),
                ),
                if (hasMore)
                  Padding(
                    padding: const EdgeInsets.fromLTRB(14, 0, 14, 14),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          'Showing newest $_limit reports. Search/filter '
                          'applies to loaded reports.',
                          textAlign: TextAlign.center,
                          style: Theme.of(context).textTheme.bodySmall,
                        ),
                        const SizedBox(height: 6),
                        OutlinedButton.icon(
                          onPressed: () => setState(() => _limit += 100),
                          icon: const Icon(Icons.expand_more),
                          label: const Text('Load more reports'),
                        ),
                      ],
                    ),
                  ),
              ],
            );
          },
        ),
      ),
    );
  }
}

class _FilterBar extends StatelessWidget {
  final TextEditingController query;
  final String status;
  final String category;
  final String priority;
  final String sort;
  final ValueChanged<String> onStatusChanged;
  final ValueChanged<String> onCategoryChanged;
  final ValueChanged<String> onPriorityChanged;
  final ValueChanged<String> onSortChanged;
  final ValueChanged<String> onQueryChanged;
  final List<String> categories;

  const _FilterBar({
    required this.query,
    required this.status,
    required this.category,
    required this.priority,
    required this.sort,
    required this.onStatusChanged,
    required this.onCategoryChanged,
    required this.onPriorityChanged,
    required this.onSortChanged,
    required this.onQueryChanged,
    required this.categories,
  });

  @override
  Widget build(BuildContext context) {
    final colors = context.palette;

    return Card(
      margin: EdgeInsets.zero,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.zero),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(14, 14, 14, 8),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: query,
              onChanged: onQueryChanged,
              decoration: InputDecoration(
                prefixIcon: const Icon(Icons.search),
                hintText: 'Search title, category, location',
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(16),
                  borderSide: BorderSide(color: colors.borderStrong),
                ),
              ),
            ),
            const SizedBox(height: 8),
            // Status filters as horizontal chips, like citizen reports.
            StatusFilterChips(
              options: StatusFilterChips.reportStatuses,
              selected: status,
              onSelected: onStatusChanged,
            ),
            _ChipRow(
              label: 'Category',
              options: ['All', ...categories],
              selected: category,
              onSelected: onCategoryChanged,
            ),
            _ChipRow(
              label: 'Priority',
              options: const ['All', 'Low', 'Medium', 'High', 'Critical'],
              selected: priority,
              onSelected: onPriorityChanged,
            ),
            _ChipRow(
              label: 'Sort',
              options: const ['Newest first', 'Oldest first', 'Status A-Z'],
              selected: sort,
              onSelected: onSortChanged,
            ),
          ],
        ),
      ),
    );
  }
}

/// One labelled horizontal chip row (Category / Priority / Sort).
class _ChipRow extends StatelessWidget {
  const _ChipRow({
    required this.label,
    required this.options,
    required this.selected,
    required this.onSelected,
  });

  final String label;
  final List<String> options;
  final String selected;
  final ValueChanged<String> onSelected;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        SizedBox(
          width: 62,
          child: Text(
            label,
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w700,
              color: context.palette.textMuted,
            ),
          ),
        ),
        Expanded(
          child: StatusFilterChips(
            options: options,
            selected: selected,
            onSelected: onSelected,
          ),
        ),
      ],
    );
  }
}

class _IncidentTile extends StatelessWidget {
  final LocalIssueReport report;

  const _IncidentTile({required this.report});

  @override
  Widget build(BuildContext context) {
    final colors = context.palette;
    final statusColor = _statusColor(context, report.status);

    return Card(
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: () => Navigator.push(
          context,
          MaterialPageRoute(
            builder: (_) => AdminIncidentDetailsScreen(report: report),
          ),
        ),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              CircleAvatar(
                backgroundColor: colors.primaryContainer,
                child: Icon(
                  Icons.report_outlined,
                  color: colors.primary,
                  size: 20,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      report.description,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(fontWeight: FontWeight.w600),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      '${report.id} · ${report.category}',
                      style: TextStyle(
                        color: colors.textSecondary,
                        fontSize: 12.5,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    Text(
                      report.address,
                      style: TextStyle(color: colors.textMuted, fontSize: 12),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 105),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 4,
                      ),
                      decoration: BoxDecoration(
                        color: statusColor.withValues(alpha: 0.12),
                        borderRadius: BorderRadius.circular(6),
                        border: Border.all(
                          color: statusColor.withValues(alpha: 0.4),
                          width: 1,
                        ),
                      ),
                      child: Text(
                        report.status,
                        textAlign: TextAlign.center,
                        maxLines: 3,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 10,
                          fontWeight: FontWeight.w700,
                          color: statusColor,
                        ),
                      ),
                    ),
                    const SizedBox(height: 4),
                    const Icon(Icons.chevron_right, size: 18),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Color _statusColor(BuildContext context, String status) =>
      context.palette.statusColor(status);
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
          Icon(Icons.search_off, size: 56, color: context.palette.primary),
          const SizedBox(height: 16),
          Text(
            'No matching incidents',
            textAlign: TextAlign.center,
            style: Theme.of(context).textTheme.titleLarge?.copyWith(
              fontWeight: FontWeight.w800,
              color: context.palette.textPrimary,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            'Try adjusting your search or filters.',
            textAlign: TextAlign.center,
            style: TextStyle(color: context.palette.textSecondary),
          ),
        ],
      ),
    ),
  );
}
