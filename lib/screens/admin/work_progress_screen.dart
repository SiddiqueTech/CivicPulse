import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';

import '../../models/local_issue_report.dart';
import '../../services/firestore_service.dart';
import '../../models/city_stats.dart';
import '../../theme/app_palette.dart';
import '../../widgets/status_filter_chips.dart';
import '../../widgets/theme_toggle_button.dart';
import 'incident_details_screen.dart';

class WorkProgressScreen extends StatefulWidget {
  const WorkProgressScreen({super.key});

  @override
  State<WorkProgressScreen> createState() => _WorkProgressScreenState();
}

class _WorkProgressScreenState extends State<WorkProgressScreen> {
  String _selectedStatus = 'All';
  String _selectedWorker = 'All';
  String _selectedDepartment = 'All';
  String _selectedCategory = 'All';

  final TextEditingController _searchController = TextEditingController();

  final List<String> _statusOptions = StatusFilterChips.reportStatuses;

  @override
  void initState() {
    super.initState();
    // Rejected reports are deleted from the database; only the count is
    // kept in Statistics. Clean up any that still exist.
    FirestoreService.instance.migrateRejectedReportsToCounter();
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  String? _readString(dynamic value) {
    if (value == null) return null;
    final result = value.toString().trim();
    return result.isEmpty ? null : result;
  }

  DateTime _readDate(dynamic value) {
    if (value is Timestamp) return value.toDate();
    if (value is DateTime) return value;
    return DateTime.now();
  }

  Map<String, dynamic> _readMap(dynamic value) {
    if (value is Map) {
      return Map<String, dynamic>.from(value);
    }
    return {};
  }

  LocalIssueReport _convertReport(
    QueryDocumentSnapshot document,
    Map<String, String> workerNames,
  ) {
    final data = _readMap(document.data());
    final location = _readMap(data['location']);
    final assignedWorkerId =
        _readString(data['assignedWorkerId']) ??
        _readString(data['assignedTo']);

    final completedAtValue = data['completedAt'];
    final verifiedAtValue = data['verifiedAt'];

    return LocalIssueReport(
      id: _readString(data['reportId']) ?? document.id,
      category: _readString(data['category']) ?? 'Uncategorized',
      description: _readString(data['description']) ?? '',
      address:
          _readString(location['address'] ?? data['address']) ??
          'Address not available',
      createdAt: _readDate(data['createdAt']),
      status: _readString(data['status']) ?? 'Reported',
      assignedTo: assignedWorkerId,
      assignedWorkerName:
          _readString(data['assignedWorkerName']) ??
          (assignedWorkerId == null
              ? null
              : workerNames[assignedWorkerId] ?? 'Worker'),
      department: _readString(data['departmentId'] ?? data['department']),
      priority: _readString(data['priority']),
      completionNote: _readString(data['completionNote']),
      beforePhotoBytes: null,
      afterPhotoBytes: null,
      photoBytes: null,
      completedAt: completedAtValue == null
          ? null
          : _readDate(completedAtValue),
      verifiedBy: _readString(data['verifiedBy']),
      verifiedAt: verifiedAtValue == null ? null : _readDate(verifiedAtValue),
      rejectionReason: _readString(data['rejectionReason']),
      citizenName: _readString(data['citizenName']),
      citizenEmail: _readString(data['citizenEmail']),
      citizenId: _readString(data['citizenId']),
      history: const [],
    );
  }

  bool _matchesFilters(LocalIssueReport report, String workerId) {
    final search = _searchController.text.trim().toLowerCase();

    final matchesStatus =
        _selectedStatus == 'All' ||
        CityStats.normalizeStatus(report.status) == _selectedStatus;

    final matchesWorker =
        _selectedWorker == 'All' || workerId == _selectedWorker;

    final matchesDepartment =
        _selectedDepartment == 'All' ||
        (report.department ?? '').toLowerCase() ==
            _selectedDepartment.toLowerCase();

    final matchesCategory =
        _selectedCategory == 'All' ||
        report.category.toLowerCase() == _selectedCategory.toLowerCase();

    final matchesSearch =
        search.isEmpty ||
        report.id.toLowerCase().contains(search) ||
        report.description.toLowerCase().contains(search) ||
        report.category.toLowerCase().contains(search) ||
        report.address.toLowerCase().contains(search) ||
        (report.assignedWorkerName ?? '').toLowerCase().contains(search);

    return matchesStatus &&
        matchesWorker &&
        matchesDepartment &&
        matchesCategory &&
        matchesSearch;
  }

  String _displayDepartment(String? department) {
    if (department == null || department.isEmpty) {
      return 'Not assigned';
    }

    switch (department.toLowerCase()) {
      case 'water':
        return 'Water Supply';
      case 'gas':
        return 'Gas';
      case 'electricity':
        return 'Electricity';
      case 'sanitation':
        return 'Sanitation';
      case 'roads':
        return 'Road Maintenance';
      default:
        return department;
    }
  }

  String _formatDate(DateTime date) {
    return '${date.day}/${date.month}/${date.year} '
        '${date.hour.toString().padLeft(2, '0')}:'
        '${date.minute.toString().padLeft(2, '0')}';
  }

  Color _statusColor(String status) => AppPalette.light.statusColor(status);

  Widget _buildChipRow({
    required String label,
    required String value,
    required List<String> options,
    required ValueChanged<String> onChanged,
  }) {
    return Row(
      children: [
        SizedBox(
          width: 76,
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
            selected: value,
            onSelected: onChanged,
          ),
        ),
      ],
    );
  }

  Widget _buildFilters(
    List<String> workers,
    List<String> departments,
    List<String> categories,
  ) {
    return Card(
      margin: const EdgeInsets.only(bottom: 16),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(14, 14, 14, 8),
        child: Column(
          children: [
            TextField(
              controller: _searchController,
              onChanged: (_) => setState(() {}),
              decoration: InputDecoration(
                hintText: 'Search reports...',
                prefixIcon: const Icon(Icons.search),
                suffixIcon: IconButton(
                  icon: const Icon(Icons.clear),
                  onPressed: () {
                    _searchController.clear();
                    setState(() {});
                  },
                ),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(16),
                ),
              ),
            ),
            const SizedBox(height: 8),
            // Status filters as horizontal chips, like citizen reports.
            StatusFilterChips(
              options: _statusOptions,
              selected: _selectedStatus,
              onSelected: (value) => setState(() => _selectedStatus = value),
            ),
            if (_selectedStatus == 'Rejected')
              StreamBuilder<DocumentSnapshot>(
                stream: FirestoreService.instance.getCityStatsStream(),
                builder: (context, statsSnap) {
                  final count = statsSnap.hasData
                      ? CityStats.fromFirestore(statsSnap.data!).rejectedCount
                      : 0;
                  return Padding(
                    padding: const EdgeInsets.only(top: 4, bottom: 8),
                    child: Align(
                      alignment: Alignment.centerLeft,
                      child: Text(
                        'Rejected reports are removed from the database. '
                        'Total rejected so far: $count',
                        style: TextStyle(
                          color: context.palette.textMuted,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  );
                },
              ),
            _buildChipRow(
              label: 'Worker',
              value: _selectedWorker,
              options: ['All', ...workers],
              onChanged: (value) => setState(() => _selectedWorker = value),
            ),
            _buildChipRow(
              label: 'Department',
              value: _selectedDepartment,
              options: ['All', ...departments],
              onChanged: (value) => setState(() => _selectedDepartment = value),
            ),
            _buildChipRow(
              label: 'Category',
              value: _selectedCategory,
              options: ['All', ...categories],
              onChanged: (value) => setState(() => _selectedCategory = value),
            ),
            Align(
              alignment: Alignment.centerRight,
              child: TextButton.icon(
                onPressed: () {
                  setState(() {
                    _selectedStatus = 'All';
                    _selectedWorker = 'All';
                    _selectedDepartment = 'All';
                    _selectedCategory = 'All';
                    _searchController.clear();
                  });
                },
                icon: const Icon(Icons.filter_alt_off),
                label: const Text('Clear Filters'),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildReportCard(LocalIssueReport report) {
    final colors = context.palette;
    final statusColor = _statusColor(report.status);

    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      child: InkWell(
        borderRadius: BorderRadius.circular(18),
        onTap: () {
          Navigator.push(
            context,
            MaterialPageRoute(
              builder: (_) => AdminIncidentDetailsScreen(report: report),
            ),
          );
        },
        child: Padding(
          padding: const EdgeInsets.all(15),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      report.category,
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w800,
                        color: colors.textPrimary,
                      ),
                    ),
                  ),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 6,
                    ),
                    decoration: BoxDecoration(
                      color: statusColor.withValues(alpha: 0.12),
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: Text(
                      report.status,
                      style: TextStyle(
                        color: statusColor,
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              Text(
                report.description,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(color: colors.textSecondary, fontSize: 13),
              ),
              const SizedBox(height: 12),
              _infoRow(
                Icons.confirmation_number_outlined,
                'Report ID',
                report.id,
              ),
              _infoRow(
                Icons.person_outline,
                'Worker',
                report.assignedWorkerName ?? 'Not assigned',
              ),
              _infoRow(
                Icons.business_outlined,
                'Department',
                _displayDepartment(report.department),
              ),
              _infoRow(Icons.location_on_outlined, 'Location', report.address),
              _infoRow(
                Icons.calendar_today_outlined,
                'Created',
                _formatDate(report.createdAt),
              ),
              if (report.priority != null)
                _infoRow(Icons.flag_outlined, 'Priority', report.priority!),
              const SizedBox(height: 8),
              Align(
                alignment: Alignment.centerRight,
                child: Text(
                  'View Details  →',
                  style: TextStyle(
                    color: colors.primary,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _infoRow(IconData icon, String label, String value) {
    final colors = context.palette;

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        children: [
          Icon(icon, size: 17, color: colors.primary),
          const SizedBox(width: 8),
          Text(
            '$label: ',
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w700,
              color: colors.textMuted,
            ),
          ),
          Expanded(
            child: Text(
              value,
              style: TextStyle(fontSize: 12, color: colors.textPrimary),
              overflow: TextOverflow.ellipsis,
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Work Progress'),
        actions: const [ThemeToggleButton()],
      ),
      body: StreamBuilder<QuerySnapshot>(
        stream: FirestoreService.instance.getWorkersStream(),
        builder: (context, workerSnapshot) {
          if (workerSnapshot.hasError) {
            return Center(
              child: Padding(
                padding: const EdgeInsets.all(20),
                child: Text(
                  'Unable to load workers:\n${workerSnapshot.error}',
                  textAlign: TextAlign.center,
                  style: const TextStyle(color: Colors.red),
                ),
              ),
            );
          }

          if (workerSnapshot.connectionState == ConnectionState.waiting &&
              !workerSnapshot.hasData) {
            return const Center(child: CircularProgressIndicator());
          }

          final workerNames = <String, String>{};
          final workerOptions = <String>[];

          for (final document in workerSnapshot.data?.docs ?? []) {
            final data = _readMap(document.data());

            if (_readString(data['role'])?.toLowerCase() != 'worker') {
              continue;
            }

            final name =
                _readString(data['name']) ??
                _readString(data['fullName']) ??
                'Worker';

            workerNames[document.id] = name;
            workerOptions.add(name);
          }

          return StreamBuilder<QuerySnapshot>(
            stream: FirestoreService.instance.getAllReports(),
            builder: (context, reportSnapshot) {
              if (reportSnapshot.hasError) {
                return Center(
                  child: Padding(
                    padding: const EdgeInsets.all(20),
                    child: Text(
                      'Unable to load reports:\n${reportSnapshot.error}',
                      textAlign: TextAlign.center,
                      style: const TextStyle(color: Colors.red),
                    ),
                  ),
                );
              }

              if (reportSnapshot.connectionState == ConnectionState.waiting &&
                  !reportSnapshot.hasData) {
                return const Center(child: CircularProgressIndicator());
              }

              final reports = <LocalIssueReport>[];

              for (final document in reportSnapshot.data?.docs ?? []) {
                try {
                  reports.add(_convertReport(document, workerNames));
                } catch (error) {
                  debugPrint('Unable to convert report ${document.id}: $error');
                }
              }

              final departments =
                  reports
                      .map((report) => report.department)
                      .whereType<String>()
                      .where((value) => value.isNotEmpty)
                      .toSet()
                      .toList()
                    ..sort();

              final categories =
                  reports
                      .map((report) => report.category)
                      .where((value) => value.isNotEmpty)
                      .toSet()
                      .toList()
                    ..sort();

              final filteredReports = reports.where((report) {
                return _matchesFilters(report, report.assignedWorkerName ?? '');
              }).toList()..sort((a, b) => b.createdAt.compareTo(a.createdAt));

              return ListView(
                padding: const EdgeInsets.all(16),
                children: [
                  Text(
                    'Work Overview',
                    style: Theme.of(context).textTheme.titleLarge?.copyWith(
                      fontWeight: FontWeight.w800,
                      color: context.palette.textPrimary,
                    ),
                  ),
                  const SizedBox(height: 5),
                  Text(
                    'Monitor reports and worker progress by status.',
                    style: TextStyle(
                      color: context.palette.textSecondary,
                      fontSize: 13,
                    ),
                  ),
                  const SizedBox(height: 16),
                  _buildFilters(workerOptions, departments, categories),
                  Row(
                    children: [
                      Text(
                        'Reports',
                        style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w800,
                          color: context.palette.textPrimary,
                        ),
                      ),
                      const Spacer(),
                      Text(
                        '${filteredReports.length} found',
                        style: TextStyle(
                          color: context.palette.textSecondary,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  if (filteredReports.isEmpty)
                    Padding(
                      padding: const EdgeInsets.only(top: 45),
                      child: Column(
                        children: [
                          Icon(
                            Icons.assignment_outlined,
                            size: 55,
                            color: context.palette.textMuted,
                          ),
                          const SizedBox(height: 12),
                          Text(
                            'No matching reports found.',
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              color: context.palette.textSecondary,
                            ),
                          ),
                        ],
                      ),
                    )
                  else
                    ...filteredReports.map(_buildReportCard),
                ],
              );
            },
          );
        },
      ),
    );
  }
}
