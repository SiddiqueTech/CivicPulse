import 'package:flutter/material.dart';

import '../../theme/app_palette.dart';
import '../../widgets/theme_toggle_button.dart';

/// Admin manages issue categories and departments.
class DepartmentManagementScreen extends StatefulWidget {
  const DepartmentManagementScreen({super.key});

  @override
  State<DepartmentManagementScreen> createState() =>
      _DepartmentManagementScreenState();
}

class _DepartmentManagementScreenState
    extends State<DepartmentManagementScreen> {
  final _newCategory = TextEditingController();

  static const _builtInCategories = <String>[
    'Water',
    'Electricity',
    'Sanitation',
    'Roads & Infrastructure',
    'Gas',
    'Drainage',
    'Streetlights',
    'Public Safety',
  ];

  @override
  void dispose() {
    _newCategory.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Departments & Categories'),
        actions: const [ThemeToggleButton()],
      ),
      body: Column(
        children: [
          _CategoryAddBar(controller: _newCategory, onAdd: _onAddCategory),
          Expanded(
            child: _CategoryList(
              categories: _builtInCategories,
              onDelete: (category) => _confirmDelete(context, category),
            ),
          ),
        ],
      ),
    );
  }

  void _onAddCategory(String text) {
    final category = text.trim();
    if (category.isEmpty) return;

    if (_builtInCategories.contains(category)) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('Category already exists.')));
      return;
    }

    ScaffoldMessenger.of(
      context,
    ).showSnackBar(SnackBar(content: Text('Added category: $category')));
    _newCategory.clear();
  }

  void _confirmDelete(BuildContext context, String category) {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Delete Category'),
        content: Text('Are you sure you want to delete "$category"?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () {
              Navigator.of(context).pop();
              _onDeleteCategory(context, category);
            },
            child: const Text('Delete'),
          ),
        ],
      ),
    );
  }

  void _onDeleteCategory(BuildContext context, String category) {
    if (_builtInCategories.contains(category)) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Built-in categories cannot be removed.')),
      );
      return;
    }

    ScaffoldMessenger.of(
      context,
    ).showSnackBar(SnackBar(content: Text('Removed category: $category')));
  }
}

class _CategoryAddBar extends StatelessWidget {
  final TextEditingController controller;
  final ValueChanged<String> onAdd;

  const _CategoryAddBar({required this.controller, required this.onAdd});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.all(16),
      child: Row(
        children: [
          Expanded(
            child: TextField(
              controller: controller,
              decoration: const InputDecoration(
                hintText: 'Enter new category name',
                prefixIcon: Icon(Icons.category_outlined),
              ),
            ),
          ),
          const SizedBox(width: 12),
          ElevatedButton.icon(
            onPressed: () => onAdd(controller.text),
            icon: const Icon(Icons.add),
            label: const Text('Add'),
          ),
        ],
      ),
    );
  }
}

class _CategoryTile extends StatelessWidget {
  final String category;
  final bool isBuiltIn;
  final void Function(String) onDelete;

  const _CategoryTile({
    required this.category,
    required this.isBuiltIn,
    required this.onDelete,
  });

  @override
  Widget build(BuildContext context) {
    final colors = context.palette;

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
                onPressed: () => onDelete(category),
              ),
      ),
    );
  }
}

class _CategoryList extends StatelessWidget {
  final List<String> categories;
  final void Function(String) onDelete;

  const _CategoryList({required this.categories, required this.onDelete});

  @override
  Widget build(BuildContext context) {
    return ListView.separated(
      padding: const EdgeInsets.all(14),
      itemCount: categories.length,
      separatorBuilder: (_, __) => const SizedBox(height: 8),
      itemBuilder: (context, index) {
        final cat = categories[index];
        final isBuiltIn = _DepartmentManagementScreenState._builtInCategories
            .contains(cat);
        return _CategoryTile(
          category: cat,
          isBuiltIn: isBuiltIn,
          onDelete: onDelete,
        );
      },
    );
  }
}
