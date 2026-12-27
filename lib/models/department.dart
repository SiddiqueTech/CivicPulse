/// Canonical Civic Pulse departments.
///
/// Firestore `departments/{id}` is the source of truth from v21. The
/// document id is stable even when an Admin renames a department. Older
/// worker/report documents contain a mixture of ids and display names
/// (`water`, `Water`, `Water Supply`, `Roads`, ...), so every comparison
/// in the app goes through [canonicalDepartmentId] instead of comparing
/// raw strings.
class CivicDepartment {
  const CivicDepartment({
    required this.id,
    required this.name,
    this.description = '',
    this.isBuiltIn = false,
    this.isActive = true,
    this.aliases = const <String>[],
    this.sortOrder = 100,
  });

  final String id;
  final String name;
  final String description;
  final bool isBuiltIn;
  final bool isActive;
  final List<String> aliases;
  final int sortOrder;

  factory CivicDepartment.fromMap(String docId, Map<String, dynamic> data) {
    final rawId = (data['departmentId'] ?? data['id'] ?? docId).toString();
    final id = canonicalDepartmentId(rawId);
    final fallback = builtInDepartmentById(id);
    final rawAliases = data['aliases'];
    return CivicDepartment(
      id: id.isEmpty ? docId : id,
      name: (data['name'] ?? fallback?.name ?? docId).toString().trim(),
      description: (data['description'] ?? fallback?.description ?? '')
          .toString(),
      isBuiltIn: data['isBuiltIn'] == true || fallback != null,
      isActive: data['isActive'] != false,
      aliases: <String>{
        ...?fallback?.aliases,
        if (rawAliases is List)
          ...rawAliases.map((e) => e.toString()).where((e) => e.isNotEmpty),
      }.toList(),
      sortOrder: data['sortOrder'] is num
          ? (data['sortOrder'] as num).toInt()
          : (fallback?.sortOrder ?? 100),
    );
  }

  Map<String, dynamic> toMap() => <String, dynamic>{
    'departmentId': id,
    'name': name,
    'description': description,
    'isBuiltIn': isBuiltIn,
    'isActive': isActive,
    'aliases': aliases,
    'sortOrder': sortOrder,
  };

  CivicDepartment copyWith({
    String? name,
    String? description,
    List<String>? aliases,
  }) {
    return CivicDepartment(
      id: id,
      name: name ?? this.name,
      description: description ?? this.description,
      isBuiltIn: isBuiltIn,
      isActive: isActive,
      aliases: aliases ?? this.aliases,
      sortOrder: sortOrder,
    );
  }

  @override
  bool operator ==(Object other) =>
      other is CivicDepartment && other.id == id && other.name == name;

  @override
  int get hashCode => Object.hash(id, name);

  @override
  String toString() => 'CivicDepartment($id, $name)';
}

/// The six departments workers could already choose before v21. Their
/// names intentionally match the old signup dropdown exactly; ids are
/// the ids reports already use (`public_safety` is new but no old report
/// could contain it, and the old display name maps to it).
const List<CivicDepartment> builtInDepartments = <CivicDepartment>[
  CivicDepartment(
    id: 'water',
    name: 'Water',
    description: 'Water supply, leakage and drainage',
    isBuiltIn: true,
    aliases: ['Water Supply', 'Drainage'],
    sortOrder: 10,
  ),
  CivicDepartment(
    id: 'electricity',
    name: 'Electricity',
    description: 'Power supply and street lights',
    isBuiltIn: true,
    aliases: ['Electric', 'Street Lights', 'Streetlights'],
    sortOrder: 20,
  ),
  CivicDepartment(
    id: 'sanitation',
    name: 'Sanitation',
    description: 'Garbage and sanitation services',
    isBuiltIn: true,
    aliases: ['Garbage'],
    sortOrder: 30,
  ),
  CivicDepartment(
    id: 'roads',
    name: 'Roads & Infrastructure',
    description: 'Roads, public property and infrastructure',
    isBuiltIn: true,
    aliases: [
      'Roads',
      'Road Maintenance',
      'Roads and Infrastructure',
      'Public Property',
    ],
    sortOrder: 40,
  ),
  CivicDepartment(
    id: 'gas',
    name: 'Gas',
    description: 'Gas network and infrastructure',
    isBuiltIn: true,
    sortOrder: 50,
  ),
  CivicDepartment(
    id: 'public_safety',
    name: 'Public Safety',
    description: 'Public safety issues',
    isBuiltIn: true,
    sortOrder: 60,
  ),
];

CivicDepartment? builtInDepartmentById(String id) {
  for (final department in builtInDepartments) {
    if (department.id == id) return department;
  }
  return null;
}

/// Normalizes any department spelling to a comparable key:
/// `Roads & Infrastructure`, `roads-infrastructure` and
/// `Roads and Infrastructure` all become `roads_and_infrastructure`.
String normalizeDepartmentKey(String? value) {
  return (value ?? '')
      .trim()
      .toLowerCase()
      .replaceAll('&', ' and ')
      .replaceAll(RegExp(r'[^a-z0-9]+'), '_')
      .replaceAll(RegExp(r'_+'), '_')
      .replaceAll(RegExp(r'^_|_$'), '');
}

/// Stable document id for a new department name.
String slugifyDepartmentName(String name) => normalizeDepartmentKey(name);

const Map<String, String> _legacyDepartmentAliases = <String, String>{
  'water': 'water',
  'water_supply': 'water',
  'drainage': 'water',
  'electricity': 'electricity',
  'electric': 'electricity',
  'street_lights': 'electricity',
  'streetlights': 'electricity',
  'sanitation': 'sanitation',
  'garbage': 'sanitation',
  'roads': 'roads',
  'road_maintenance': 'roads',
  'roads_and_infrastructure': 'roads',
  'roads_infrastructure': 'roads',
  'public_property': 'roads',
  'gas': 'gas',
  'public_safety': 'public_safety',
};

/// Converts an id, display name or legacy alias to the canonical id.
/// Unknown (Admin-created) values slugify, so a worker saved before v21
/// with only a department name still matches that department's id.
String canonicalDepartmentId(
  String? value, {
  Iterable<CivicDepartment> departments = const <CivicDepartment>[],
}) {
  final key = normalizeDepartmentKey(value);
  if (key.isEmpty) return '';
  for (final department in departments) {
    if (normalizeDepartmentKey(department.id) == key ||
        normalizeDepartmentKey(department.name) == key ||
        department.aliases.any(
          (alias) => normalizeDepartmentKey(alias) == key,
        )) {
      return department.id;
    }
  }
  return _legacyDepartmentAliases[key] ?? key;
}

/// Display name for an id/name/alias, preferring the live Firestore
/// catalog (so renames show up) and falling back to the built-ins.
String departmentNameFor(
  String? value, {
  Iterable<CivicDepartment> departments = const <CivicDepartment>[],
}) {
  final id = canonicalDepartmentId(value, departments: departments);
  if (id.isEmpty) return '';
  for (final department in departments) {
    if (department.id == id) return department.name;
  }
  return builtInDepartmentById(id)?.name ?? (value ?? '').trim();
}

/// Canonical department id stored on a worker profile, whichever of the
/// three historical fields carries it.
String workerDepartmentId(
  Map<String, dynamic> worker, {
  Iterable<CivicDepartment> departments = const <CivicDepartment>[],
}) {
  for (final field in const ['departmentId', 'department', 'departmentName']) {
    final id = canonicalDepartmentId(
      worker[field]?.toString(),
      departments: departments,
    );
    if (id.isNotEmpty) return id;
  }
  return '';
}

bool workerBelongsToDepartment(
  Map<String, dynamic> worker,
  String departmentId, {
  Iterable<CivicDepartment> departments = const <CivicDepartment>[],
}) {
  final expected = canonicalDepartmentId(
    departmentId,
    departments: departments,
  );
  if (expected.isEmpty) return false;
  return workerDepartmentId(worker, departments: departments) == expected;
}

/// The nine citizen report categories (unchanged in v21).
const List<String> reportCategories = <String>[
  'Water Supply',
  'Electricity',
  'Gas',
  'Sanitation',
  'Road Maintenance',
  'Street Lights',
  'Drainage',
  'Public Property',
  'Other',
];

/// Category -> department routing. Every target is a built-in
/// department that always exists (seeded, and deletion of a routing
/// target is blocked), so a new report can never point at a department
/// that does not exist.
const Map<String, String> categoryDepartmentIds = <String, String>{
  'Water Supply': 'water',
  'Water': 'water',
  'Drainage': 'water',
  'Electricity': 'electricity',
  'Street Lights': 'electricity',
  'Streetlights': 'electricity',
  'Gas': 'gas',
  'Sanitation': 'sanitation',
  'Garbage': 'sanitation',
  'Road Maintenance': 'roads',
  'Roads': 'roads',
  'Roads & Infrastructure': 'roads',
  'Public Property': 'roads',
  // A legacy 'Public Safety' category still canonicalizes to
  // public_safety in departmentIdForCategory below, but it is not one
  // of the nine current categories, so that department stays deletable
  // when genuinely unused.
  // No dedicated department exists for miscellaneous reports; Water is
  // the historical default and Admin can re-route at assign time.
  'Other': 'water',
};

String departmentIdForCategory(String? category) {
  final trimmed = (category ?? '').trim();
  return categoryDepartmentIds[trimmed] ??
      canonicalDepartmentId(trimmed).ifEmpty('water');
}

/// Departments that citizen categories route to. Deleting one would
/// strand future reports, so deletion is blocked with a clear reason.
Set<String> get categoryTargetDepartmentIds =>
    categoryDepartmentIds.values.toSet();

/// Report categories routed to [departmentId] (for the Admin screen).
List<String> categoriesForDepartment(String departmentId) {
  return reportCategories
      .where((category) => departmentIdForCategory(category) == departmentId)
      .toList();
}

/// Canonical department id for a report document. A stored id/name
/// wins; the category is only a fallback for legacy reports with no
/// department fields at all.
String reportDepartmentId(
  Map<String, dynamic> report, {
  Iterable<CivicDepartment> departments = const <CivicDepartment>[],
}) {
  for (final field in const ['departmentId', 'department', 'departmentName']) {
    final id = canonicalDepartmentId(
      report[field]?.toString(),
      departments: departments,
    );
    if (id.isNotEmpty) return id;
  }
  return departmentIdForCategory(report['category']?.toString());
}

/// Result of reading the `departments` collection.
class DepartmentCatalog {
  const DepartmentCatalog({
    required this.departments,
    required this.seeded,
    required this.fromFirestore,
  });

  final List<CivicDepartment> departments;

  /// True once the one-time seed marker exists. After that the live
  /// list is exact: a department Admin deleted stays deleted.
  final bool seeded;

  /// False for the offline/empty fallback list.
  final bool fromFirestore;

  static const DepartmentCatalog fallback = DepartmentCatalog(
    departments: builtInDepartments,
    seeded: false,
    fromFirestore: false,
  );
}

const String departmentSeedDocId = '_seed';
const int departmentSeedVersion = 1;

/// Pure catalog resolution, unit-tested without Firestore.
///
/// * No department documents -> built-in fallback (signup never breaks
///   before an Admin has opened the Departments screen once).
/// * Documents but no seed marker (e.g. the old partial seed) -> live
///   documents plus any built-ins not yet present.
/// * Seed marker present -> exactly the live documents, so Admin
///   deletions/renames are respected.
DepartmentCatalog resolveDepartmentCatalog(
  Iterable<({String id, Map<String, dynamic> data})> docs,
) {
  var seeded = false;
  final live = <CivicDepartment>[];
  final seenIds = <String>{};
  for (final doc in docs) {
    if (doc.id == departmentSeedDocId || doc.data['type'] == 'seed') {
      final version = doc.data['seededVersion'];
      seeded = version is num && version >= departmentSeedVersion;
      continue;
    }
    final department = CivicDepartment.fromMap(doc.id, doc.data);
    if (department.id.isEmpty || !department.isActive) continue;
    if (seenIds.add(department.id)) live.add(department);
  }
  if (live.isEmpty) return DepartmentCatalog.fallback;
  final departments =
      <CivicDepartment>[
        ...live,
        if (!seeded)
          ...builtInDepartments.where(
            (builtIn) => !seenIds.contains(builtIn.id),
          ),
      ]..sort((a, b) {
        final byOrder = a.sortOrder.compareTo(b.sortOrder);
        return byOrder != 0
            ? byOrder
            : a.name.toLowerCase().compareTo(b.name.toLowerCase());
      });
  return DepartmentCatalog(
    departments: departments,
    seeded: seeded,
    fromFirestore: true,
  );
}

/// Built-ins still missing from Firestore. Empty once seeded, which is
/// what makes seeding idempotent and deletions permanent.
List<CivicDepartment> departmentsToSeed({
  required Set<String> existingIds,
  required int seededVersion,
}) {
  if (seededVersion >= departmentSeedVersion) {
    return const <CivicDepartment>[];
  }
  return builtInDepartments
      .where((department) => !existingIds.contains(department.id))
      .toList();
}

/// Why [department] cannot be deleted, or null when deletion is safe.
///
/// Blocked when citizen categories route to it, when any worker belongs
/// to it, or when any open (not Resolved/Rejected) report belongs to
/// it. Resolved history alone does not block: statistics keep the
/// report's stored department id either way.
String? departmentDeleteBlockReason(
  CivicDepartment department, {
  required Iterable<Map<String, dynamic>> workers,
  required Iterable<Map<String, dynamic>> reports,
  Iterable<CivicDepartment> departments = const <CivicDepartment>[],
}) {
  if (categoryTargetDepartmentIds.contains(department.id)) {
    final categories = categoriesForDepartment(department.id);
    return '${department.name} cannot be deleted because '
        '${categories.isEmpty ? 'citizen reports' : categories.join(', ')} '
        'reports are routed to it.';
  }
  final workerCount = workers
      .where(
        (worker) =>
            workerDepartmentId(worker, departments: departments) ==
            department.id,
      )
      .length;
  if (workerCount > 0) {
    return '${department.name} cannot be deleted because '
        '$workerCount worker${workerCount == 1 ? '' : 's'} '
        '${workerCount == 1 ? 'belongs' : 'belong'} to it.';
  }
  final openReports = reports.where((report) {
    final status = (report['status'] ?? '').toString().trim().toLowerCase();
    if (status == 'resolved' || status == 'rejected') return false;
    return reportDepartmentId(report, departments: departments) ==
        department.id;
  }).length;
  if (openReports > 0) {
    return '${department.name} cannot be deleted because '
        '$openReports open report${openReports == 1 ? '' : 's'} '
        '${openReports == 1 ? 'belongs' : 'belong'} to it.';
  }
  return null;
}

extension on String {
  String ifEmpty(String fallback) => isEmpty ? fallback : this;
}
