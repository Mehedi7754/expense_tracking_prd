/// Dynamic department model mapped from `GET /api/v1/users/departments/overview`
/// and `GET /api/v1/users/departments`.
class DepartmentModel {
  final String id;
  final String name;
  final String? code;
  final String? description;
  final String? headUserId;
  final String? headName;
  final int memberCount;
  final int activeProjectsCount;
  final List<Map<String, dynamic>> members;
  final List<Map<String, dynamic>> projects;
  final Map<String, dynamic> metrics;

  const DepartmentModel({
    required this.id,
    required this.name,
    this.code,
    this.description,
    this.headUserId,
    this.headName,
    this.memberCount = 0,
    this.activeProjectsCount = 0,
    this.members = const [],
    this.projects = const [],
    this.metrics = const {},
  });

  factory DepartmentModel.fromJson(Map<String, dynamic> json) {
    final rawMembers = json['members'] ?? json['employees'];
    final membersList =
        rawMembers is List
            ? rawMembers
                .whereType<Map>()
                .map((m) => m.map((k, v) => MapEntry(k.toString(), v)))
                .toList()
            : const <Map<String, dynamic>>[];

    final rawProjects = json['projects'] ?? json['active_projects'];
    final projectsList =
        rawProjects is List
            ? rawProjects
                .whereType<Map>()
                .map((m) => m.map((k, v) => MapEntry(k.toString(), v)))
                .toList()
            : const <Map<String, dynamic>>[];

    final rawMetrics = json['metrics'];
    final metricsMap =
        rawMetrics is Map
            ? rawMetrics.map((k, v) => MapEntry(k.toString(), v))
            : const <String, dynamic>{};

    int asInt(dynamic v, int fallback) {
      if (v is int) return v;
      if (v is num) return v.toInt();
      return int.tryParse(v?.toString() ?? '') ?? fallback;
    }

    final name =
        (json['name'] ?? json['department_name'] ?? json['department'] ?? '')
            .toString();

    return DepartmentModel(
      id: (json['id'] ?? name).toString(),
      name: name,
      code: (json['code'] ?? json['department_code'])?.toString(),
      description: json['description']?.toString(),
      headUserId:
          (json['head_user_id'] ?? json['headUserId'] ?? json['head_id'])
              ?.toString(),
      headName:
          (json['head_name'] ?? json['headName'] ?? json['manager_name'])
              ?.toString(),
      memberCount: asInt(
        json['member_count'] ??
            json['memberCount'] ??
            json['employee_count'] ??
            json['employeeCount'],
        membersList.length,
      ),
      activeProjectsCount: asInt(
        json['active_projects_count'] ??
            json['activeProjectsCount'] ??
            json['project_count'] ??
            json['projectCount'],
        projectsList.length,
      ),
      members: membersList,
      projects: projectsList,
      metrics: metricsMap,
    );
  }

  Map<String, dynamic> toJson() => {
    'id': id,
    'name': name,
    if (code != null) 'code': code,
    if (description != null) 'description': description,
    if (headUserId != null) 'head_user_id': headUserId,
    if (headName != null) 'head_name': headName,
    'member_count': memberCount,
    'active_projects_count': activeProjectsCount,
    'members': members,
    'projects': projects,
    'metrics': metrics,
  };
}
