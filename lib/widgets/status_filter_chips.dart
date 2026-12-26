import 'package:flutter/material.dart';

/// Horizontal, scrollable status filter chips — the same pattern the
/// citizen report search uses — shared by the Admin All Incidents and
/// Work Progress screens so filters never stack vertically.
class StatusFilterChips extends StatelessWidget {
  const StatusFilterChips({
    super.key,
    required this.options,
    required this.selected,
    required this.onSelected,
  });

  /// Chip labels in display order (first is usually 'All').
  final List<String> options;
  final String selected;
  final ValueChanged<String> onSelected;

  /// Canonical report statuses offered as admin filters.
  static const List<String> reportStatuses = <String>[
    'All',
    'Reported',
    'Verified',
    'Assigned',
    'Accepted',
    'In progress',
    'Submitted for verification',
    'Resolved',
    'Rejected',
  ];

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 48,
      child: ListView(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 12),
        children: options.map((status) {
          return Padding(
            padding: const EdgeInsets.symmetric(horizontal: 4),
            child: ChoiceChip(
              label: Text(status),
              selected: selected == status,
              onSelected: (_) => onSelected(status),
            ),
          );
        }).toList(),
      ),
    );
  }
}
