import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

import '../../models/department.dart';
import '../../models/worker.dart';
import '../../services/firestore_service.dart';
import '../../services/push_notification_service.dart';
import '../../theme/app_palette.dart';

/// Admin manages registered worker accounts.
class WorkerManagementScreen extends StatefulWidget {
  const WorkerManagementScreen({super.key});

  @override
  State<WorkerManagementScreen> createState() => _WorkerManagementScreenState();
}

class _WorkerManagementScreenState extends State<WorkerManagementScreen> {
  String selectedDeptId = 'All';

  String? processingWorkerId;

  @override
  Widget build(BuildContext context) {
    final canPop = ModalRoute.of(context)?.canPop ?? false;
    final adminUid = FirebaseAuth.instance.currentUser?.uid;

    return Scaffold(
      appBar: canPop ? AppBar(title: const Text('Worker Management')) : null,
      body: _workerBody(selectedDeptId, adminUid),
    );
  }

  Widget _workerBody(String dept, String? adminUid) {
    if (adminUid == null) {
      return const Center(child: Text('Please login as an administrator.'));
    }

    return StreamBuilder<DepartmentCatalog>(
      stream: FirestoreService.instance.streamDepartmentCatalog(),
      builder: (context, catalogSnapshot) {
        final departments =
            (catalogSnapshot.data ?? DepartmentCatalog.fallback).departments;
        return StreamBuilder<QuerySnapshot>(
          stream: FirestoreService.instance.getWorkersStream(),
          builder: (context, snapshot) {
            if (snapshot.connectionState == ConnectionState.waiting) {
              return const Center(child: CircularProgressIndicator());
            }

            if (snapshot.hasError) {
              return _errorState(snapshot.error.toString());
            }

            if (!snapshot.hasData || snapshot.data!.docs.isEmpty) {
              return _emptyState(
                dept == 'All'
                    ? dept
                    : departmentNameFor(dept, departments: departments),
              );
            }

            final workers = snapshot.data!.docs.map((doc) {
              final data = doc.data() as Map<String, dynamic>;

              final workerApproved = data['workerApproved'] == true;
              final statusValue = (data['status'] ?? '')
                  .toString()
                  .toLowerCase();

              String workerStatus;

              if (statusValue == 'rejected') {
                workerStatus = 'rejected';
              } else if (workerApproved ||
                  statusValue == 'active' ||
                  statusValue == 'approved') {
                workerStatus = 'approved';
              } else {
                workerStatus = 'pending';
              }

              return Worker(
                id: (data['uid'] ?? doc.id).toString(),
                name: (data['name'] ?? 'Unknown').toString(),
                email: (data['email'] ?? '').toString(),
                department: departmentNameFor(
                  workerDepartmentId(data, departments: departments),
                  departments: departments,
                ).ifEmpty('Unknown'),
                status: workerStatus,
                phone: data['phone']?.toString(),
                assignedTaskCount: _toInt(data['assignedTaskCount']),
                completedTaskCount: _toInt(data['completedTaskCount']),
              );
            }).toList();

            final filteredWorkers = dept == 'All'
                ? workers
                : workers
                      .where(
                        (worker) =>
                            canonicalDepartmentId(
                              worker.department,
                              departments: departments,
                            ) ==
                            dept,
                      )
                      .toList();

            if (filteredWorkers.isEmpty) {
              return _emptyState(
                dept == 'All'
                    ? dept
                    : departmentNameFor(dept, departments: departments),
              );
            }

            return ListView(
              padding: const EdgeInsets.all(16),
              children: [
                Text(
                  'Registered Workers',
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w800,
                    color: context.palette.primary,
                  ),
                ),
                const SizedBox(height: 12),

                _buildDepartmentFilter(departments),

                const SizedBox(height: 16),

                ..._buildWorkerCards(filteredWorkers),
              ],
            );
          },
        );
      },
    );
  }

  Widget _buildDepartmentFilter(List<CivicDepartment> departments) {
    final options = <({String id, String name})>[
      (id: 'All', name: 'All'),
      ...departments.map((d) => (id: d.id, name: d.name)),
      if (selectedDeptId != 'All' &&
          !departments.any((d) => d.id == selectedDeptId))
        (
          id: selectedDeptId,
          name: departmentNameFor(selectedDeptId, departments: departments),
        ),
    ];
    return DropdownButtonFormField<String>(
      key: ValueKey(
        'worker-dept-$selectedDeptId-${options.map((o) => o.id).join(',')}',
      ),
      initialValue: selectedDeptId,
      isExpanded: true,
      decoration: const InputDecoration(
        labelText: 'Filter by Department',
        border: OutlineInputBorder(),
      ),
      items: options
          .map(
            (option) => DropdownMenuItem<String>(
              value: option.id,
              child: Text(
                option.name,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ),
          )
          .toList(),
      onChanged: (value) {
        if (value != null) {
          setState(() {
            selectedDeptId = value;
          });
        }
      },
    );
  }

  List<Widget> _buildWorkerCards(List<Worker> workers) {
    return workers.map((worker) => _workerCard(context, worker)).toList();
  }

  Widget _workerCard(BuildContext context, Worker worker) {
    final isProcessing = processingWorkerId == worker.id;

    final Color statusColor;

    switch (worker.status) {
      case 'approved':
        statusColor = Colors.green;
        break;
      case 'rejected':
        statusColor = Colors.red;
        break;
      default:
        statusColor = Colors.orange;
    }

    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: CircleAvatar(
                backgroundColor: context.palette.primary.withValues(
                  alpha: 0.12,
                ),
                child: Icon(Icons.person, color: context.palette.primary),
              ),
              title: Text(
                worker.name,
                style: const TextStyle(fontWeight: FontWeight.w700),
              ),
              subtitle: Padding(
                padding: const EdgeInsets.only(top: 5),
                child: Text(
                  '${worker.email}\n'
                  '${worker.department}\n'
                  'Assigned Tasks: ${worker.assignedTaskCount}  •  '
                  'Completed: ${worker.completedTaskCount}',
                ),
              ),
              isThreeLine: true,
              trailing: Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
                decoration: BoxDecoration(
                  color: statusColor.withValues(alpha: 0.1),
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: statusColor),
                ),
                child: Text(
                  _toTitleCase(worker.status),
                  style: TextStyle(
                    color: statusColor,
                    fontSize: 10,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ),

            const SizedBox(height: 10),

            if (isProcessing)
              const Center(
                child: Padding(
                  padding: EdgeInsets.all(8),
                  child: CircularProgressIndicator(),
                ),
              )
            else if (worker.status == 'pending')
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: () =>
                          _updateWorkerStatus(worker, approve: false),
                      icon: const Icon(Icons.close),
                      label: const Text('Reject'),
                      style: OutlinedButton.styleFrom(
                        foregroundColor: Colors.red,
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: ElevatedButton.icon(
                      onPressed: () =>
                          _updateWorkerStatus(worker, approve: true),
                      icon: const Icon(Icons.check),
                      label: const Text('Approve'),
                    ),
                  ),
                ],
              )
            else if (worker.status == 'approved')
              SizedBox(
                width: double.infinity,
                child: OutlinedButton.icon(
                  onPressed: () => _updateWorkerStatus(worker, approve: false),
                  icon: const Icon(Icons.block),
                  label: const Text('Deactivate Worker'),
                  style: OutlinedButton.styleFrom(foregroundColor: Colors.red),
                ),
              )
            else
              SizedBox(
                width: double.infinity,
                child: ElevatedButton.icon(
                  onPressed: () => _updateWorkerStatus(worker, approve: true),
                  icon: const Icon(Icons.check_circle_outline),
                  label: const Text('Approve Worker'),
                ),
              ),
          ],
        ),
      ),
    );
  }

  Future<void> _updateWorkerStatus(
    Worker worker, {
    required bool approve,
  }) async {
    final action = approve ? 'approve' : 'reject';

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          title: Text(approve ? 'Approve Worker?' : 'Reject Worker?'),
          content: Text(
            approve
                ? 'Do you want to approve ${worker.name}?'
                : 'Do you want to reject/deactivate ${worker.name}?',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext, false),
              child: const Text('Cancel'),
            ),
            ElevatedButton(
              onPressed: () => Navigator.pop(dialogContext, true),
              child: Text(approve ? 'Approve' : 'Reject'),
            ),
          ],
        );
      },
    );

    if (confirmed != true || !mounted) return;

    setState(() {
      processingWorkerId = worker.id;
    });

    try {
      final admin = FirebaseAuth.instance.currentUser;

      if (admin == null) {
        throw Exception('Admin session not found. Please login again.');
      }

      await FirebaseFirestore.instance
          .collection('users')
          .doc(worker.id)
          .update({
            'workerApproved': approve,
            'status': approve ? 'Active' : 'Rejected',
            'isActive': approve,
            'updatedAt': FieldValue.serverTimestamp(),
            'updatedBy': admin.uid,
          });

      // Tell the worker by push + in-app (best effort; approval already
      // saved). The notification server verifies this account really
      // is in the approved/rejected state and creates the in-app
      // record itself, so there is exactly one of each.
      try {
        await PushNotificationService.instance.notifyEvent(
          event: approve ? 'worker_approved' : 'worker_rejected',
          workerUid: worker.id,
        );
      } catch (_) {
        // Notification failure must not undo the approval decision.
      }

      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            approve
                ? '${worker.name} approved successfully.'
                : '${worker.name} rejected successfully.',
          ),
          backgroundColor: approve ? Colors.green : Colors.orange,
        ),
      );
    } on FirebaseException catch (e) {
      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Firestore error: ${e.message ?? e.code}'),
          backgroundColor: Colors.red,
        ),
      );
    } catch (e) {
      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Unable to $action worker: $e'),
          backgroundColor: Colors.red,
        ),
      );
    } finally {
      if (mounted) {
        setState(() {
          processingWorkerId = null;
        });
      }
    }
  }

  int _toInt(dynamic value) {
    if (value is num) return value.toInt();
    return int.tryParse(value?.toString() ?? '') ?? 0;
  }

  String _toTitleCase(String input) {
    return input
        .split(' ')
        .where((word) => word.isNotEmpty)
        .map((word) => word[0].toUpperCase() + word.substring(1))
        .join(' ');
  }

  Widget _errorState(String error) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.error_outline, size: 55, color: Colors.red),
            const SizedBox(height: 12),
            const Text(
              'Unable to load workers',
              style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 8),
            Text(error, textAlign: TextAlign.center),
          ],
        ),
      ),
    );
  }

  Widget _emptyState(String dept) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              dept == 'All' ? Icons.person_outline : Icons.person_off_outlined,
              size: 64,
              color: context.palette.textMuted,
            ),
            const SizedBox(height: 16),
            Text(
              dept == 'All'
                  ? 'No worker registrations found'
                  : 'No workers in $dept department',
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.titleLarge?.copyWith(
                fontWeight: FontWeight.w800,
                color: context.palette.textPrimary,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

extension on String {
  String ifEmpty(String fallback) => isEmpty ? fallback : this;
}
