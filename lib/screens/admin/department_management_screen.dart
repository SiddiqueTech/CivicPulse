import 'package:flutter/material.dart';

import '../../models/department.dart';
import '../../services/firestore_service.dart';
import '../../theme/app_palette.dart';
import '../../widgets/theme_toggle_button.dart';

/// Admin manages worker departments (Firestore `departments`).
///
/// From v21 this screen is real: Add saves to Firestore and the new
/// department immediately appears in worker signup, assign and
/// filters. Opening the screen once seeds the six built-in
/// departments (idempotent). Citizen report categories stay fixed;
/// each department shows which categories route to it, and a
/// department cannot be deleted while categories, workers or open
/// reports depend on it.
class DepartmentManagementScreen extends StatefulWidget {
  const DepartmentManagementScreen({super.key, this.departmentsStream});

  /// Test seam; production reads Firestore.
  final Stream<DepartmentCatalog>? departmentsStream;

  @override
  State<DepartmentManagementScreen> createState() =>
      _DepartmentManagementScreenState();
}

class _DepartmentManagementScreenState
    extends State<DepartmentManagementScreen> {
  final _newDepartment = TextEditingController();
  bool _busy = false;
  String? _seedError;

  @override
  void initState() {
    super.initState();
    // Production only: an injected stream (tests) must not seed.
    if (widget.departmentsStream == null) _seed();
  }

  @override
  void dispose() {
    _newDepartment.dispose();
    super.dispose();
  }

  Future<void> _seed() async {
    try {
      await FirestoreService.instance.ensureDepartmentsSeeded();
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _seedError =
            'Departments could not be loaded from the server. '
            'Check your connection and the latest Firestore rules, '
            'then reopen this screen.';
      });
    }
  }

  void _message(String text) {
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));
  }

  Future<void> _onAdd() async {
    final name = _newDepartment.text.trim();
    if (name.isEmpty || _busy) return;
    setState(() => _busy = true);
    try {
      final department = await FirestoreService.instance.addDepartment(
        name: name,
      );
      _newDepartment.clear();
      if (!mounted) return;
      _message(
        'Department "${department.name}" added. It now appears in '
        'worker signup, assign and filters.',
      );
    } catch (error) {
      if (!mounted) return;
      _message(FirestoreService.friendlyError(error));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _onEdit(CivicDepartment department) async {
    final nameController = TextEditingController(text: department.name);
    final descriptionController = TextEditingController(
      text: department.description,
    );
    final saved = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Edit Department'),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: nameController,
                textCapitalization: TextCapitalization.words,
                decoration: const InputDecoration(
                  labelText: 'Department name',
                  prefixIcon: Icon(Icons.apartment_outlined),
                ),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: descriptionController,
                decoration: const InputDecoration(
                  labelText: 'Description',
                  prefixIcon: Icon(Icons.notes_outlined),
                ),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: const Text('Save'),
          ),
        ],
      ),
    );
    if (saved != true || !mounted) return;
    setState(() => _busy = true);
    try {
      await FirestoreService.instance.updateDepartment(
        department: department,
        name: nameController.text,
        description: descriptionController.text,
      );
      if (!mounted) return;
      _message('Department updated.');
    } catch (error) {
      if (!mounted) return;
      _message(FirestoreService.friendlyError(error));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _onDelete(CivicDepartment department) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Delete Department'),
        content: Text(
          'Delete "${department.name}"? This is only allowed when no '
          'worker and no open report belongs to it.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    setState(() => _busy = true);
    try {
      await FirestoreService.instance.deleteDepartment(department);
      if (!mounted) return;
      _message('Department "${department.name}" deleted.');
    } catch (error) {
      if (!mounted) return;
      _message(FirestoreService.friendlyError(error));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.palette;
    return Scaffold(
      appBar: AppBar(
        title: const Text('Departments'),
        actions: const [ThemeToggleButton()],
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
            child: Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _newDepartment,
                    enabled: !_busy,
                    textCapitalization: TextCapitalization.words,
                    textInputAction: TextInputAction.done,
                    onSubmitted: (_) => _onAdd(),
                    decoration: const InputDecoration(
                      hintText: 'Enter new department name',
                      prefixIcon: Icon(Icons.apartment_outlined),
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                ElevatedButton.icon(
                  onPressed: _busy ? null : _onAdd,
                  icon: const Icon(Icons.add),
                  label: const Text('Add'),
                ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Text(
              'New departments appear in worker signup, assign and '
              'filters. Citizen report categories stay the same; each '
              'department below shows which categories route to it.',
              style: TextStyle(color: colors.textSecondary, fontSize: 12.5),
            ),
          ),
          if (_seedError != null)
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 10, 16, 0),
              child: Text(
                _seedError!,
                style: TextStyle(color: colors.error, fontSize: 12.5),
              ),
            ),
          const SizedBox(height: 8),
          Expanded(
            child: StreamBuilder<DepartmentCatalog>(
              stream:
                  widget.departmentsStream ??
                  FirestoreService.instance.streamDepartmentCatalog(),
              builder: (context, snapshot) {
                final catalog = snapshot.data ?? DepartmentCatalog.fallback;
                final departments = catalog.departments;
                if (departments.isEmpty) {
                  return const Center(
                    child: Padding(
                      padding: EdgeInsets.all(24),
                      child: Text(
                        'No departments yet. Add the first one above.',
                        textAlign: TextAlign.center,
                      ),
                    ),
                  );
                }
                return ListView.separated(
                  padding: const EdgeInsets.all(14),
                  itemCount: departments.length,
                  separatorBuilder: (_, __) => const SizedBox(height: 8),
                  itemBuilder: (context, index) {
                    final department = departments[index];
                    final categories = categoriesForDepartment(department.id);
                    final subtitle = <String>[
                      if (department.description.isNotEmpty)
                        department.description,
                      if (categories.isNotEmpty)
                        'Reports: ${categories.join(', ')}',
                    ].join('\n');
                    return Card(
                      child: ListTile(
                        leading: CircleAvatar(
                          backgroundColor: colors.primaryContainer,
                          child: Icon(
                            Icons.apartment_outlined,
                            color: colors.primary,
                            size: 20,
                          ),
                        ),
                        title: Row(
                          children: [
                            Flexible(
                              child: Text(
                                department.name,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ),
                            if (department.isBuiltIn) ...[
                              const SizedBox(width: 8),
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 7,
                                  vertical: 2,
                                ),
                                decoration: BoxDecoration(
                                  color: colors.primaryContainer,
                                  borderRadius: BorderRadius.circular(10),
                                ),
                                child: Text(
                                  'Built-in',
                                  style: TextStyle(
                                    color: colors.primary,
                                    fontSize: 10,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ),
                            ],
                          ],
                        ),
                        subtitle: subtitle.isEmpty ? null : Text(subtitle),
                        trailing: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            IconButton(
                              icon: const Icon(Icons.edit_outlined),
                              tooltip: 'Edit department',
                              onPressed: _busy
                                  ? null
                                  : () => _onEdit(department),
                            ),
                            IconButton(
                              icon: Icon(
                                Icons.delete_outline,
                                color: colors.error,
                              ),
                              tooltip: 'Delete department',
                              onPressed: _busy
                                  ? null
                                  : () => _onDelete(department),
                            ),
                          ],
                        ),
                      ),
                    );
                  },
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}
