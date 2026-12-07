
import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import '../../models/local_issue_report.dart';
import '../../services/firestore_service.dart';
import '../../widgets/theme_toggle_button.dart';

// Screen for accepting or rejecting an assigned task.
class AcceptRejectTaskScreenTemp extends StatefulWidget {
  final LocalIssueReport report;

  const AcceptRejectTaskScreenTemp({
    super.key,
    required this.report,
  });

  @override
  State<AcceptRejectTaskScreenTemp> createState() =>
      _AcceptRejectTaskScreenTempState();
}

class _AcceptRejectTaskScreenTempState
    extends State<AcceptRejectTaskScreenTemp> {
  final _reasonController = TextEditingController();

  @override
  void dispose() {
    _reasonController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final currentStatus = widget.report.status;

    // Check if the user can perform actions on this report
    final isAssigned =
        currentStatus == 'Assigned' || currentStatus == 'Accepted';
    final isInProgress = currentStatus == 'In progress';
    final isSubmittedForVerification =
        currentStatus == 'Submitted for verification';

    return Scaffold(
      appBar: AppBar(
        title: const Text('Task Status'),
        actions: const [ThemeToggleButton()],
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Status filter options
            Wrap(
              spacing: 8,
              children: [
                // Accepted chip
                FilterChip(
                  label: const Text('Accepted'),
                  selected: currentStatus == 'Accepted',
                  onSelected: (selected) {
                    if (selected && isAssigned) {
                      _acceptTask(context);
                    }
                  },
                  labelPadding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 8,
                  ),
                  backgroundColor: currentStatus == 'Accepted'
                      ? Colors.green[700]
                      : Colors.grey[200],
                  labelStyle: const TextStyle(color: Colors.white),
                ),

                // Rejected chip
                FilterChip(
                  label: const Text('Rejected'),
                  selected: currentStatus == 'Rejected',
                  onSelected: (selected) {
                    if (selected && isAssigned) {
                      _rejectTask(context, 'Rejected');
                    }
                  },
                  labelPadding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 8,
                  ),
                  backgroundColor: currentStatus == 'Rejected'
                      ? Colors.red[700]
                      : Colors.grey[200],
                  labelStyle: const TextStyle(color: Colors.white),
                ),
              ],
            ),

            if (isInProgress) ...const [
              Text(
                'This task is already in its final state (In progress).',
              ),
              SizedBox(height: 12),
              Text(
                'Admin verification is required to mark work as Resolved.',
              ),
            ],

            if (isSubmittedForVerification) ...const [
              Text(
                'This task is submitted for verification.',
              ),
              SizedBox(height: 12),
              Text(
                'Admin verification is required to complete the process.',
              ),
            ],
          ],
        ),
      ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: 0,
        onDestinationSelected: (i) {},
        destinations: const [
          NavigationDestination(
            icon: Icon(Icons.home_outlined),
            selectedIcon: Icon(Icons.home),
            label: 'Dashboard',
          ),
          NavigationDestination(
            icon: Icon(Icons.assignment_outlined),
            selectedIcon: Icon(Icons.assignment),
            label: 'Tasks',
          ),
          NavigationDestination(
            icon: Icon(Icons.person_outline),
            selectedIcon: Icon(Icons.person),
            label: 'Profile',
          ),
        ],
      ),
    );
  }

  void _acceptTask(BuildContext context) async {
    // Workers accept tasks by updating the report status to 'Accepted'.
    // Workers cannot create assignment documents.
    await FirestoreService.instance.updateReportStatus(
      reportId: widget.report.id,
      newStatus: 'Accepted',
      changedByUid: FirebaseAuth.instance.currentUser!.uid,
      changedByName: 'Worker',
    );

    if (!mounted) return;

    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text(
          'Task accepted. Status changed to Accepted.',
        ),
      ),
    );

    Navigator.pop(context);
  }

  void _rejectTask(BuildContext context, String reason) async {
    await FirestoreService.instance.updateReportStatus(
      reportId: widget.report.id,
      newStatus: 'Rejected',
      changedByUid: FirebaseAuth.instance.currentUser!.uid,
      changedByName: 'Worker',
    );

    if (!mounted) return;

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text('Task rejected: $reason'),
      ),
    );

    Navigator.pop(context);
  }
}
