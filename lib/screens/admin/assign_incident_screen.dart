import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';

import '../../models/department.dart';
import '../../models/local_issue_report.dart';
import '../../services/firestore_service.dart';
import '../../services/worker_approval.dart';
import '../../widgets/theme_toggle_button.dart';
import '../shared/dashboard_return.dart';

class AssignIncidentScreen extends StatefulWidget {
  const AssignIncidentScreen({
    super.key,
    required this.report,
    this.fromVerification = false,
  });

  final LocalIssueReport report;

  /// True when reached straight after verifying a report: shows an
  /// "Assign later" escape to the dashboard so the admin is never
  /// trapped here (e.g. when no worker is available).
  final bool fromVerification;

  @override
  State<AssignIncidentScreen> createState() => _AssignIncidentScreenState();
}

class _AssignIncidentScreenState extends State<AssignIncidentScreen> {
  String? _selectedWorkerId;
  bool _isAssigning = false;

  /// Department the Admin is assigning from. Defaults to the report's
  /// department; Admin can re-route to any live department (including
  /// one added after the report was created).
  String? _selectedDepartmentId;

  final FirestoreService _service = FirestoreService.instance;

  String get _reportDepartmentId {
    final stored = canonicalDepartmentId(widget.report.department);
    // Legacy reports created before the category mapping was fixed
    // can carry the old default ('water') for Road Maintenance /
    // Street Lights / Public Property. The category is the citizen's
    // actual issue, so prefer it when it maps somewhere else and the
    // stored value is exactly that old default.
    final fromCategory = departmentIdForCategory(widget.report.category);
    if (stored.isEmpty) return fromCategory;
    if (stored == 'water' && fromCategory != 'water') return fromCategory;
    return stored;
  }

  String _departmentIdFor(List<CivicDepartment> departments) {
    final selected = _selectedDepartmentId;
    if (selected != null && selected.isNotEmpty) {
      return canonicalDepartmentId(selected, departments: departments);
    }
    return canonicalDepartmentId(_reportDepartmentId, departments: departments);
  }

  bool _isApproved(Map<String, dynamic> data) {
    return workerApprovalFromProfile(data) == WorkerApprovalState.approved;
  }

  bool _belongsToDepartment(
    Map<String, dynamic> data,
    String departmentId,
    List<CivicDepartment> departments,
  ) {
    return workerBelongsToDepartment(
      data,
      departmentId,
      departments: departments,
    );
  }

  String _workerName(Map<String, dynamic> data) {
    return (data['name'] ?? data['fullName'] ?? data['displayName'] ?? 'Worker')
        .toString();
  }

  Future<void> _assignWorker(
    QueryDocumentSnapshot<Object?> worker,
    List<CivicDepartment> departments,
  ) async {
    final currentUser = FirebaseAuth.instance.currentUser;

    if (currentUser == null) {
      _showMessage('Admin login session not found.');
      return;
    }

    if (widget.report.status.toLowerCase() != 'verified') {
      _showMessage('Only verified incidents can be assigned.');
      return;
    }

    if (widget.report.assignedTo != null) {
      _showMessage('This incident is already assigned.');
      return;
    }

    setState(() {
      _isAssigning = true;
    });

    try {
      final adminSnapshot = await FirebaseFirestore.instance
          .collection('users')
          .doc(currentUser.uid)
          .get();

      final adminData = adminSnapshot.data() ?? <String, dynamic>{};

      final adminName =
          (adminData['name'] ??
                  adminData['fullName'] ??
                  adminData['displayName'] ??
                  'Admin')
              .toString();

      final departmentId = _departmentIdFor(departments);
      await _service.assignWorkerToReport(
        reportId: widget.report.id,
        workerId: worker.id,
        departmentId: departmentId,
        departmentName: departmentNameFor(
          departmentId,
          departments: departments,
        ),
        departments: departments,
        assignedByUid: currentUser.uid,
        assignedByName: adminName,
      );

      if (!mounted) return;

      returnToDashboard(
        context,
        message:
            '${_workerName(worker.data() as Map<String, dynamic>)} assigned successfully.',
      );
    } catch (error) {
      if (!mounted) return;

      _showMessage(FirestoreService.friendlyError(error));
    } finally {
      if (mounted) {
        setState(() {
          _isAssigning = false;
        });
      }
    }
  }

  void _showMessage(String message) {
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(SnackBar(content: Text(message)));
  }

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Assign Incident to Worker'),
        actions: const [ThemeToggleButton()],
      ),
      body: StreamBuilder<DepartmentCatalog>(
        stream: _service.streamDepartmentCatalog(),
        builder: (context, catalogSnapshot) {
          final departments =
              (catalogSnapshot.data ?? DepartmentCatalog.fallback).departments;
          final departmentId = _departmentIdFor(departments);
          final departmentName = departmentNameFor(
            departmentId,
            departments: departments,
          );
          return StreamBuilder<QuerySnapshot<Object?>>(
            stream: _service.getWorkersStream(),
            builder: (context, snapshot) {
              if (snapshot.connectionState == ConnectionState.waiting) {
                return const Center(child: CircularProgressIndicator());
              }

              if (snapshot.hasError) {
                return Center(
                  child: Padding(
                    padding: const EdgeInsets.all(20),
                    child: Text(
                      'Unable to load workers.\n${snapshot.error}',
                      textAlign: TextAlign.center,
                    ),
                  ),
                );
              }

              final workers =
                  snapshot.data?.docs.where((worker) {
                    final data = worker.data() as Map<String, dynamic>;

                    return _isApproved(data) &&
                        _belongsToDepartment(data, departmentId, departments);
                  }).toList() ??
                  [];

              return SingleChildScrollView(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _buildIncidentSummary(departmentName),
                    const SizedBox(height: 16),
                    DropdownButtonFormField<String>(
                      key: ValueKey(
                        'assign-dept-$departmentId-${departments.map((d) => d.id).join(',')}',
                      ),
                      initialValue: departmentId,
                      isExpanded: true,
                      decoration: const InputDecoration(
                        labelText: 'Department',
                        prefixIcon: Icon(Icons.apartment_outlined),
                      ),
                      items:
                          [
                                ...departments,
                                if (!departments.any(
                                  (d) => d.id == departmentId,
                                ))
                                  CivicDepartment(
                                    id: departmentId,
                                    name: departmentName,
                                    sortOrder: 999,
                                  ),
                              ]
                              .map(
                                (department) => DropdownMenuItem<String>(
                                  value: department.id,
                                  child: Text(
                                    department.name,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                ),
                              )
                              .toList(),
                      onChanged: _isAssigning
                          ? null
                          : (value) {
                              setState(() {
                                _selectedDepartmentId = value;
                                _selectedWorkerId = null;
                              });
                            },
                    ),
                    if (widget.fromVerification) ...[
                      const SizedBox(height: 16),
                      Card(
                        child: Padding(
                          padding: const EdgeInsets.all(16),
                          child: Row(
                            children: [
                              Icon(
                                Icons.verified_outlined,
                                color: colors.primary,
                              ),
                              const SizedBox(width: 12),
                              const Expanded(
                                child: Text(
                                  'Report verified. Assign a worker now, '
                                  'or assign later from the dashboard.',
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ],
                    const SizedBox(height: 24),

                    Text(
                      'Available Workers',
                      style: Theme.of(context).textTheme.titleLarge?.copyWith(
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const SizedBox(height: 16),

                    if (widget.report.status.toLowerCase() != 'verified')
                      const Card(
                        child: Padding(
                          padding: EdgeInsets.all(16),
                          child: Text(
                            'This incident must be verified before assigning a worker.',
                          ),
                        ),
                      )
                    else if (workers.isEmpty)
                      Card(
                        child: Padding(
                          padding: const EdgeInsets.all(18),
                          child: Column(
                            children: [
                              const Text(
                                'No approved worker is available for this '
                                'department right now. The report stays '
                                'Verified and can be assigned later.',
                                textAlign: TextAlign.center,
                              ),
                              const SizedBox(height: 16),
                              SizedBox(
                                width: double.infinity,
                                child: FilledButton.icon(
                                  onPressed: _isAssigning
                                      ? null
                                      : () => returnToDashboard(
                                          context,
                                          message:
                                              'Report verified. Assign a '
                                              'worker later when one is '
                                              'available.',
                                        ),
                                  icon: const Icon(Icons.dashboard_outlined),
                                  label: const Text('Back to Dashboard'),
                                ),
                              ),
                            ],
                          ),
                        ),
                      )
                    else
                      ...workers.map((worker) {
                        final data = worker.data() as Map<String, dynamic>;

                        final name = _workerName(data);
                        final email = (data['email'] ?? '').toString();

                        final selected = _selectedWorkerId == worker.id;

                        return Card(
                          margin: const EdgeInsets.only(bottom: 10),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(20),
                            side: BorderSide(
                              color: selected
                                  ? colors.primary
                                  : colors.outlineVariant,
                              width: selected ? 2 : 1,
                            ),
                          ),
                          child: RadioListTile<String>(
                            value: worker.id,
                            groupValue: _selectedWorkerId,
                            onChanged: _isAssigning
                                ? null
                                : (value) {
                                    setState(() {
                                      _selectedWorkerId = value;
                                    });
                                  },
                            title: Text(
                              name,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            subtitle: Text(
                              email.isEmpty
                                  ? departmentName
                                  : '$email\n$departmentName',
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                            ),
                            secondary: Stack(
                              children: [
                                CircleAvatar(
                                  backgroundColor: colors.primaryContainer,
                                  child: Icon(
                                    Icons.person,
                                    color: colors.primary,
                                  ),
                                ),
                                // Approved workers in this list are available
                                // for assignment: green availability dot.
                                Positioned(
                                  right: 0,
                                  bottom: 0,
                                  child: Container(
                                    width: 12,
                                    height: 12,
                                    decoration: BoxDecoration(
                                      color: const Color(0xFF047857),
                                      shape: BoxShape.circle,
                                      border: Border.all(
                                        color: colors.surface,
                                        width: 2,
                                      ),
                                    ),
                                  ),
                                ),
                              ],
                            ),
                            selected: selected,
                            isThreeLine: email.isNotEmpty,
                          ),
                        );
                      }),

                    const SizedBox(height: 20),

                    SizedBox(
                      width: double.infinity,
                      child: ElevatedButton.icon(
                        onPressed:
                            _isAssigning ||
                                _selectedWorkerId == null ||
                                widget.report.status.toLowerCase() != 'verified'
                            ? null
                            : () {
                                final selectedWorker = workers.where(
                                  (worker) => worker.id == _selectedWorkerId,
                                );

                                if (selectedWorker.isNotEmpty) {
                                  _assignWorker(
                                    selectedWorker.first,
                                    departments,
                                  );
                                }
                              },
                        icon: _isAssigning
                            ? const SizedBox(
                                height: 18,
                                width: 18,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                ),
                              )
                            : const Icon(Icons.assignment_ind),
                        label: Text(
                          _isAssigning
                              ? 'Assigning...'
                              : 'Assign Selected Worker',
                        ),
                      ),
                    ),
                    if (widget.fromVerification && workers.isNotEmpty) ...[
                      const SizedBox(height: 12),
                      SizedBox(
                        width: double.infinity,
                        child: OutlinedButton.icon(
                          onPressed: _isAssigning
                              ? null
                              : () => returnToDashboard(
                                  context,
                                  message:
                                      'Report verified. You can assign a '
                                      'worker later.',
                                ),
                          icon: const Icon(Icons.schedule_outlined),
                          label: const Text('Assign Later'),
                        ),
                      ),
                    ],
                  ],
                ),
              );
            },
          );
        },
      ),
    );
  }

  Widget _buildIncidentSummary(String departmentName) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Incident Details',
              style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 14),
            _detailRow('Category', widget.report.category),
            _detailRow('Description', widget.report.description),
            _detailRow('Location', widget.report.address),
            _detailRow('Department', departmentName),
            _detailRow('Status', widget.report.status),
            _detailRow(
              'Reported On',
              widget.report.createdAt.toString().split('.').first,
            ),
          ],
        ),
      ),
    );
  }

  Widget _detailRow(String title, String value) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 92,
            child: Text(
              '$title:',
              style: const TextStyle(fontWeight: FontWeight.w600),
            ),
          ),
          Expanded(child: Text(value)),
        ],
      ),
    );
  }
}
