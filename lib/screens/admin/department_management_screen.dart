import 'package:flutter/material.dart';

import '../../services/demo_civic_store.dart';
import '../../theme/app_palette.dart';
import '../../widgets/theme_toggle_button.dart';

/// Admin manages issue categories and departments.
///
/// Changes stay in sync between incident categories and worker departments.
/// Built-in categories cannot be removed to preserve data integrity.
class DepartmentManagementScreen extends StatefulWidget {
  const DepartmentManagementScreen({super.key});

  @override
  State<DepartmentManagementScreen> createState() =>
      _DepartmentManagementScreenState();
}

class _DepartmentManagementScreenState extends State<DepartmentManagementScreen> {
  final _newCategory = TextEditingController();

  @override
  void dispose() {
    _newCategory.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final store = DemoCivicStore.instance;
    final categories = store.categories;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Departments & Categories'),
        actions: const [ThemeToggleButton()],
      ),
      body: Column(
        children: [
          _AddBar(
            controller: _newCategory,
            onAdd: () {
              final text = _newCategory.text.trim();
              if (text.isEmpty) return;
              final ok = store.addCategory(text);
              if (!mounted) return;
              if (ok) {
                _newCategory.clear();
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(content: Text('Added category: $text')),
                );
              } else {
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(
                    content: Text('Category already exists.'),
                  ),
                );
              }
            },
          ),
          Expanded(
            child: AnimatedBuilder(
              animation: DemoCivicStore.instance,
              builder: (context, _) {
                if (categories.isEmpty) {
                  return const _EmptyState();
                }
                return ListView.separated(
                  padding: const EdgeInsets.all(14),
                  itemCount: categories.length,
                  separatorBuilder: (_, __) => const SizedBox(height: 8),
                  itemBuilder: (context, index) =>
                      _CategoryTile(category: categories[index]),
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}

class _AddBar extends StatelessWidget {
  final TextEditingController controller;
  final VoidCallback onAdd;

  const _AddBar({required this.controller, required this.onAdd});

  @override
  Widget build(BuildContext context) {
    final colors = context.palette;
    return Card(
      margin: const EdgeInsets.all(0),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Row(
          children: [
            Expanded(
              child: TextField(
                controller: controller,
                decoration: InputDecoration(
                  hintText: 'New category or department',
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                    borderSide: BorderSide(color: colors.borderStrong),
                  ),
                ),
                onSubmitted: (_) => onAdd(),
              ),
            ),
            const SizedBox(width: 10),
            SizedBox(
              height: 48,
              child: ElevatedButton.icon(
                onPressed: onAdd,
                icon: const Icon(Icons.add),
                label: const Text('Add'),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _CategoryTile extends StatelessWidget {
  final String category;

  const _CategoryTile({required this.category});

  @override
  Widget build(BuildContext context) {
    final colors = context.palette;
    final isBuiltIn = DemoCivicStore.defaultCategories.contains(category);

    return Card(
      child: ListTile(
        leading: CircleAvatar(
          backgroundColor: colors.primaryContainer,
          child: Icon(Icons.category_outlined, color: colors.primary, size: 20),
        ),
        title: Text(
          category,
          style: const TextStyle(fontWeight: FontWeight.w600),
        ),
        subtitle: Text(
          isBuiltIn ? 'Built-in category' : 'Custom category',
          style: TextStyle(color: colors.textSecondary, fontSize: 12),
        ),
        trailing: isBuiltIn
            ? const Icon(Icons.lock_outline, size: 18)
            : IconButton(
                icon: const Icon(Icons.delete_outline, color: Colors.red),
                tooltip: 'Delete category',
                onPressed: () => _confirmDelete(context, category),
              ),
      ),
    );
  }

  Future<void> _confirmDelete(BuildContext context, String category) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Delete Category'),
        content: Text('Remove “$category”? Incidents using it will keep the category name.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    if (confirmed == true && context.mounted) {
      final ok = DemoCivicStore.instance.removeCategory(category);
      if (ok) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Removed category: $category')),
        );
      } else {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Built-in categories cannot be removed.'),
          ),
        );
      }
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
              Icon(Icons.category_outlined, size: 56, color: context.palette.primary),
              const SizedBox(height: 16),
              Text(
                'No categories yet',
                textAlign: TextAlign.center,
                style: Theme.of(context).textTheme.titleLarge?.copyWith(
                      fontWeight: FontWeight.w800,
                      color: context.palette.textPrimary,
                    ),
              ),
              const SizedBox(height: 8),
              Text(
                'Add categories/departments above. They are shared with worker department assignments.',
                textAlign: TextAlign.center,
                style: TextStyle(color: context.palette.textSecondary),
              ),
            ],
          ),
        ),
      );
}
