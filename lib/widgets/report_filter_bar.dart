import 'package:flutter/material.dart';

import '../theme/app_palette.dart';
import 'status_filter_chips.dart';

/// One secondary filter group shown inside the filter sheet
/// (e.g. Category, Priority, Sort, Worker, Department).
class ReportFilterGroup {
  const ReportFilterGroup({
    required this.label,
    required this.options,
    required this.selected,
    required this.defaultValue,
  });

  final String label;
  final List<String> options;
  final String selected;

  /// Value that means "no filter" for this group ('All', or the default
  /// sort). Anything else counts as an active filter.
  final String defaultValue;

  bool get isActive => selected != defaultValue;
}

/// Clean admin filter bar (v14): search field + one status chip row +
/// a single "Filters" button. Secondary filters live in a bottom sheet
/// with Apply / Clear all, so the screen no longer looks crowded with
/// stacked chip rows. Active secondary filters show as removable chips
/// under the status row, and the Filters button carries a count badge.
class ReportFilterBar extends StatelessWidget {
  const ReportFilterBar({
    super.key,
    required this.searchController,
    required this.onSearchChanged,
    required this.searchHint,
    required this.status,
    required this.onStatusChanged,
    required this.groups,
    required this.onGroupsChanged,
  });

  final TextEditingController searchController;
  final ValueChanged<String> onSearchChanged;
  final String searchHint;
  final String status;
  final ValueChanged<String> onStatusChanged;
  final List<ReportFilterGroup> groups;

  /// Called with label -> selected value for every group, after Apply,
  /// Clear all, or removing one active chip.
  final ValueChanged<Map<String, String>> onGroupsChanged;

  int get _activeCount => groups.where((g) => g.isActive).length;

  Map<String, String> _currentSelections() => {
    for (final g in groups) g.label: g.selected,
  };

  Future<void> _openSheet(BuildContext context) async {
    final result = await showModalBottomSheet<Map<String, String>>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (_) => _FilterSheet(groups: groups),
    );
    if (result != null) onGroupsChanged(result);
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.palette;
    final active = groups.where((g) => g.isActive).toList();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Row(
          children: [
            Expanded(
              child: TextField(
                controller: searchController,
                onChanged: onSearchChanged,
                decoration: InputDecoration(
                  prefixIcon: const Icon(Icons.search),
                  hintText: searchHint,
                  suffixIcon: searchController.text.isEmpty
                      ? null
                      : IconButton(
                          icon: const Icon(Icons.clear),
                          onPressed: () {
                            searchController.clear();
                            onSearchChanged('');
                          },
                        ),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(16),
                    borderSide: BorderSide(color: colors.borderStrong),
                  ),
                ),
              ),
            ),
            const SizedBox(width: 10),
            Badge(
              isLabelVisible: _activeCount > 0,
              label: Text('$_activeCount'),
              child: FilledButton.icon(
                onPressed: () => _openSheet(context),
                icon: const Icon(Icons.tune, size: 18),
                label: const Text('Filters'),
                style: FilledButton.styleFrom(
                  minimumSize: const Size(0, 52),
                  padding: const EdgeInsets.symmetric(horizontal: 14),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(16),
                  ),
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 6),
        StatusFilterChips(
          options: StatusFilterChips.reportStatuses,
          selected: status,
          onSelected: onStatusChanged,
        ),
        if (active.isNotEmpty)
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 2, 12, 6),
            child: Wrap(
              spacing: 8,
              runSpacing: 6,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                for (final group in active)
                  InputChip(
                    label: Text('${group.label}: ${group.selected}'),
                    onDeleted: () {
                      final next = _currentSelections();
                      next[group.label] = group.defaultValue;
                      onGroupsChanged(next);
                    },
                  ),
                TextButton(
                  onPressed: () => onGroupsChanged({
                    for (final g in groups) g.label: g.defaultValue,
                  }),
                  child: const Text('Clear all'),
                ),
              ],
            ),
          ),
      ],
    );
  }
}

class _FilterSheet extends StatefulWidget {
  const _FilterSheet({required this.groups});

  final List<ReportFilterGroup> groups;

  @override
  State<_FilterSheet> createState() => _FilterSheetState();
}

class _FilterSheetState extends State<_FilterSheet> {
  late final Map<String, String> _selections = {
    for (final g in widget.groups) g.label: g.selected,
  };

  @override
  Widget build(BuildContext context) {
    final colors = context.palette;
    return SafeArea(
      child: Padding(
        padding: EdgeInsets.only(
          left: 20,
          right: 20,
          bottom: MediaQuery.of(context).viewInsets.bottom + 16,
        ),
        child: SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                'Filters',
                style: Theme.of(context).textTheme.titleLarge?.copyWith(
                  fontWeight: FontWeight.w800,
                  color: colors.textPrimary,
                ),
              ),
              for (final group in widget.groups) ...[
                const SizedBox(height: 18),
                Text(
                  group.label,
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w800,
                    letterSpacing: 0.8,
                    color: colors.primary,
                  ),
                ),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    for (final option in group.options)
                      ChoiceChip(
                        label: Text(option),
                        selected: _selections[group.label] == option,
                        onSelected: (_) =>
                            setState(() => _selections[group.label] = option),
                      ),
                  ],
                ),
              ],
              const SizedBox(height: 24),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton(
                      onPressed: () => setState(() {
                        for (final g in widget.groups) {
                          _selections[g.label] = g.defaultValue;
                        }
                      }),
                      style: OutlinedButton.styleFrom(
                        minimumSize: const Size(0, 52),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(16),
                        ),
                      ),
                      child: const Text('Clear all'),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    flex: 2,
                    child: FilledButton(
                      onPressed: () => Navigator.pop(context, _selections),
                      style: FilledButton.styleFrom(
                        minimumSize: const Size(0, 52),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(16),
                        ),
                      ),
                      child: const Text('Apply filters'),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
