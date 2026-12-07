import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';

import '../../models/local_issue_report.dart';
import '../../services/demo_civic_store.dart';
import '../../services/firestore_service.dart';
import '../../theme/app_palette.dart';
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
    final assignedWorkerId = _safeString(data['assignedWorkerId']) ??
        _safeString(data['assignedTo']);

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
      appBar: AppBar(
        title: const Text('All Reported Incidents'),
      ),
      body: SafeArea(
        child: StreamBuilder<QuerySnapshot>(
          stream: FirestoreService.instance.getAllReports(),
          builder: (context, snapshot) {
            List<LocalIssueReport> allReports = [];

            if (snapshot.hasData && snapshot.data!.docs.isNotEmpty) {
              allReports = snapshot.data!.docs.map(_reportFromDoc).toList();
            } else {
              allReports = List.from(DemoCivicStore.instance.reports);
            }

            final categoriesList = DemoCivicStore.instance.categories;

            final q = _query.text.toLowerCase();

            var reports = allReports.where((r) {
              final searchMatch = '${r.category} ${r.description} ${r.address} ${r.id}'
                  .toLowerCase()
                  .contains(q);
              final statusMatch = _status == 'All' || r.status == _status;
              final categoryMatch = _category == 'All' || r.category == _category;
              final priorityMatch = _priority == 'All' ||
                  r.priority == null ||
                  r.priority == _priority;

              return searchMatch && statusMatch && categoryMatch && priorityMatch;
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

    return ConstrainedBox(
      constraints: BoxConstraints(
        maxHeight: MediaQuery.of(context).size.height * 0.40,
      ),
      child: SingleChildScrollView(
        child: Card(
          margin: EdgeInsets.zero,
          child: Padding(
            padding: const EdgeInsets.all(14),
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
                      borderRadius: BorderRadius.circular(12),
                      borderSide: BorderSide(
                        color: colors.borderStrong,
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    _ChoiceChipFilter(
                      label: 'Status',
                      value: status,
                      items: const [
                        'All',
                        'Reported',
                        'Verified',
                        'Assigned',
                        'Accepted',
                        'In progress',
                        'Submitted for verification',
                        'Resolved',
                        'Rejected',
                      ],
                      onChanged: onStatusChanged,
                    ),
                    _ChoiceChipFilter(
                      label: 'Category',
                      value: category,
                      items: ['All', ...categories],
                      onChanged: onCategoryChanged,
                    ),
                    _ChoiceChipFilter(
                      label: 'Priority',
                      value: priority,
                      items: const [
                        'All',
                        'Low',
                        'Medium',
                        'High',
                        'Critical',
                      ],
                      onChanged: onPriorityChanged,
                    ),
                    _ChoiceChipFilter(
                      label: 'Sort',
                      value: sort,
                      items: const [
                        'Newest first',
                        'Oldest first',
                        'Status A-Z',
                      ],
                      onChanged: onSortChanged,
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _ChoiceChipFilter extends StatelessWidget {
  final String label;
  final String value;
  final List<String> items;
  final ValueChanged<String> onChanged;

  const _ChoiceChipFilter({
    required this.label,
    required this.value,
    required this.items,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    final colors = context.palette;

    return DropdownButtonFormField<String>(
      initialValue: value,
      isExpanded: true,
      decoration: InputDecoration(
        labelText: label,
        prefixIcon: const Icon(
          Icons.filter_alt_outlined,
          size: 18,
        ),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(10),
          borderSide: BorderSide(
            color: colors.borderStrong,
          ),
        ),
      ),
      items: items
          .map(
            (s) => DropdownMenuItem(
              value: s,
              child: Text(
                s,
                overflow: TextOverflow.ellipsis,
              ),
            ),
          )
          .toList(),
      onChanged: (v) => onChanged(v ?? value),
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
        borderRadius: BorderRadius.circular(12),
        onTap: () => Navigator.push(
          context,
          MaterialPageRoute(
            builder: (_) => AdminIncidentDetailsScreen(report: report),
          ),
        ),
        child: Padding(
          padding: const EdgeInsets.symmetric(
            horizontal: 12,
            vertical: 12,
          ),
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
                      style: const TextStyle(
                        fontWeight: FontWeight.w600,
                      ),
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
                      style: TextStyle(
                        color: colors.textMuted,
                        fontSize: 12,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              ConstrainedBox(
                constraints: const BoxConstraints(
                  maxWidth: 105,
                ),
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
                    const Icon(
                      Icons.chevron_right,
                      size: 18,
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Color _statusColor(BuildContext context, String status) {
    switch (status) {
      case 'Reported':
        return Colors.amber;
      case 'Verified':
        return Colors.blue;
      case 'Assigned':
      case 'Accepted':
      case 'In progress':
        return context.palette.info;
      case 'Submitted for verification':
        return Colors.orange;
      case 'Resolved':
        return context.palette.success;
      case 'Rejected':
        return context.palette.error;
      default:
        return context.palette.textMuted;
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
                Icons.search_off,
                size: 56,
                color: context.palette.primary,
              ),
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
                style: TextStyle(
                  color: context.palette.textSecondary,
                ),
              ),
            ],
          ),
        ),
      );
}
