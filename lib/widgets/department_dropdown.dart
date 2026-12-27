import 'package:flutter/material.dart';

import '../models/department.dart';
import '../services/firestore_service.dart';

/// Live department picker used by worker signup (email + social),
/// rejected-worker re-apply, and any other department choice.
///
/// Reads the Firestore `departments` collection, so a department an
/// Admin adds appears here without an app update. When the collection
/// is empty/offline it falls back to the six built-in departments, so
/// signup can never be blocked by department loading.
class DepartmentDropdown extends StatelessWidget {
  const DepartmentDropdown({
    super.key,
    required this.selectedDepartmentId,
    required this.onChanged,
    this.selectedDepartmentName,
    this.enabled = true,
    this.departmentsStream,
  });

  final String? selectedDepartmentId;

  /// Name to show if the selected department is no longer in the live
  /// list (deleted/renamed), so the field never renders blank/invalid.
  final String? selectedDepartmentName;
  final ValueChanged<CivicDepartment?> onChanged;
  final bool enabled;

  /// Test seam; production reads Firestore.
  final Stream<DepartmentCatalog>? departmentsStream;

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<DepartmentCatalog>(
      stream:
          departmentsStream ??
          FirestoreService.instance.streamDepartmentCatalog(),
      builder: (context, snapshot) {
        final catalog = snapshot.data ?? DepartmentCatalog.fallback;
        final departments = List<CivicDepartment>.of(catalog.departments);
        final selectedId = selectedDepartmentId == null
            ? null
            : canonicalDepartmentId(
                selectedDepartmentId,
                departments: departments,
              );
        if (selectedId != null &&
            selectedId.isNotEmpty &&
            !departments.any((d) => d.id == selectedId)) {
          departments.add(
            CivicDepartment(
              id: selectedId,
              name: selectedDepartmentName?.trim().isNotEmpty == true
                  ? selectedDepartmentName!.trim()
                  : departmentNameFor(selectedId),
              sortOrder: 999,
            ),
          );
        }
        return DropdownButtonFormField<String>(
          // Rebuild when the live list or selection changes so the
          // field always reflects the current value.
          key: ValueKey(
            '${selectedId ?? ''}|${departments.map((d) => d.id).join(',')}',
          ),
          initialValue: selectedId == null || selectedId.isEmpty
              ? null
              : selectedId,
          isExpanded: true,
          decoration: const InputDecoration(
            hintText: 'Choose your department',
            prefixIcon: Icon(Icons.apartment_outlined),
          ),
          items: departments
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
          onChanged: enabled
              ? (id) {
                  if (id == null) {
                    onChanged(null);
                    return;
                  }
                  onChanged(
                    departments.firstWhere(
                      (d) => d.id == id,
                      orElse: () =>
                          CivicDepartment(id: id, name: departmentNameFor(id)),
                    ),
                  );
                }
              : null,
        );
      },
    );
  }
}
