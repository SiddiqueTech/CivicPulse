import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';

import '../../models/local_issue_report.dart';
import '../../services/firestore_service.dart';
import '../../widgets/theme_toggle_button.dart';

class AssignIncidentScreen extends StatefulWidget {
  const AssignIncidentScreen({super.key, required this.report});

  final LocalIssueReport report;

  @override
  State<AssignIncidentScreen> createState() => _AssignIncidentScreenState();
}

class _AssignIncidentScreenState extends State<AssignIncidentScreen> {
  String? _selectedWorkerId;
  bool _isAssigning = false;

  final FirestoreService _service = FirestoreService.instance;

  static const Map<String, String> _departmentNames = {
    'water': 'Water Supply',
    'gas': 'Gas',
    'electricity': 'Electricity',
    'sanitation': 'Sanitation',
    'roads': 'Roads',
  };

  String get _departmentId {
    const validIds = ['water', 'gas', 'electricity', 'sanitation', 'roads'];

    final department = widget.report.department?.trim().toLowerCase();

    if (department != null && validIds.contains(department)) {
      return department;
    }

    return _service.categoryToDepartmentId(widget.report.category);
  }

  String get _departmentName {
    return _departmentNames[_departmentId] ?? widget.report.category;
  }

  String _normalize(String value) {
    return value.trim().toLowerCase().replaceAll('_', ' ');
  }

  bool _isApproved(Map<String, dynamic> data) {
    final status = _normalize((data['status'] ?? '').toString());

    return data['workerApproved'] == true ||
        status == 'approved' ||
        status == 'active';
  }

  bool _belongsToDepartment(Map<String, dynamic> data) {
    final departments = [
      data['departmentId'],
      data['department'],
      data['departmentName'],
    ];

    final expectedId = _normalize(_departmentId);
    final expectedName = _normalize(_departmentName);

    return departments.any((value) {
      if (value == null) return false;

      final department = _normalize(value.toString());

      return department == expectedId || department == expectedName;
    });
  }

  String _workerName(Map<String, dynamic> data) {
    return (data['name'] ?? data['fullName'] ?? data['displayName'] ?? 'Worker')
        .toString();
  }

  Future<void> _assignWorker(QueryDocumentSnapshot<Object?> worker) async {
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

      await _service.assignWorkerToReport(
        reportId: widget.report.id,
        workerId: worker.id,
        departmentId: _departmentId,
        assignedByUid: currentUser.uid,
        assignedByName: adminName,
      );

      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            '${_workerName(worker.data() as Map<String, dynamic>)} assigned successfully.',
          ),
          backgroundColor: Colors.green,
        ),
      );

      Navigator.pop(context, true);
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
      body: StreamBuilder<QuerySnapshot<Object?>>(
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

                return _isApproved(data) && _belongsToDepartment(data);
              }).toList() ??
              [];

          return SingleChildScrollView(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _buildIncidentSummary(),
                const SizedBox(height: 24),

                Text(
                  'Available Workers',
                  style: Theme.of(
                    context,
                  ).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.bold),
                ),
                const SizedBox(height: 6),

                Text(
                  'Department: $_departmentName',
                  style: TextStyle(color: colors.primary),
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
                  const Card(
                    child: Padding(
                      padding: EdgeInsets.all(18),
                      child: Center(
                        child: Text(
                          'No approved workers found for this department.',
                          textAlign: TextAlign.center,
                        ),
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
                          style: const TextStyle(fontWeight: FontWeight.w700),
                        ),
                        subtitle: Text(
                          email.isEmpty
                              ? _departmentName
                              : '$email\n$_departmentName',
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                        ),
                        secondary: Stack(
                          children: [
                            CircleAvatar(
                              backgroundColor: colors.primaryContainer,
                              child: Icon(Icons.person, color: colors.primary),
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
                                  color: const Color(0xFF10B981),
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
                              _assignWorker(selectedWorker.first);
                            }
                          },
                    icon: _isAssigning
                        ? const SizedBox(
                            height: 18,
                            width: 18,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : const Icon(Icons.assignment_ind),
                    label: Text(
                      _isAssigning ? 'Assigning...' : 'Assign Selected Worker',
                    ),
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }

  Widget _buildIncidentSummary() {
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
            _detailRow('Department', _departmentName),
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
