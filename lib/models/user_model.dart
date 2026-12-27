import 'user_role.dart';

class UserModel {
  final String id;
  final String name;
  final String email;
  final UserRole role;
  final String department;
  final String? designation;
  final String? phone;
  final String? avatarUrl;
  final double? homeLatitude;
  final double? homeLongitude;
  final bool isActive;
  final bool isApproved;
  final List<String> assignedProjectIds;

  // Extended 16-attribute HR profile & dynamic RBAC permissions
  final String? employeeCode;
  final String? employmentType;
  final DateTime? joiningDate;
  final String? reportingToId;
  final String? reportingToName;
  final String? workLocation;
  final String? nidNumber;
  final String? emergencyContact;
  final String? bankName;
  final String? bankAccountNo;
  final String? tinNumber;
  final String? bloodGroup;
  final String? address;
  final DateTime? dateOfBirth;
  final List<String> expertise;
  final Map<String, dynamic> customPermissions;

  const UserModel({
    required this.id,
    required this.name,
    required this.email,
    required this.role,
    required this.department,
    this.designation,
    this.phone,
    this.avatarUrl,
    this.homeLatitude,
    this.homeLongitude,
    this.isActive = true,
    this.isApproved = true,
    this.assignedProjectIds = const [],
    this.employeeCode,
    this.employmentType,
    this.joiningDate,
    this.reportingToId,
    this.reportingToName,
    this.workLocation,
    this.nidNumber,
    this.emergencyContact,
    this.bankName,
    this.bankAccountNo,
    this.tinNumber,
    this.bloodGroup,
    this.address,
    this.dateOfBirth,
    this.expertise = const [],
    this.customPermissions = const {},
  });

  /// Checks a dynamic permission flag returned by the backend JSON
  /// (supports flat keys like `canAccessCrm` and dotted nested keys like `crm.view`).
  bool hasCustomPermission(String key, {bool fallback = false}) {
    if (customPermissions.isEmpty) return fallback;
    if (customPermissions.containsKey(key)) {
      final value = customPermissions[key];
      if (value is bool) return value;
      if (value is String) return value.toLowerCase() == 'true';
    }
    if (key.contains('.')) {
      dynamic cursor = customPermissions;
      for (final segment in key.split('.')) {
        if (cursor is Map<String, dynamic> && cursor.containsKey(segment)) {
          cursor = cursor[segment];
        } else {
          return fallback;
        }
      }
      if (cursor is bool) return cursor;
      if (cursor is String) return cursor.toLowerCase() == 'true';
    }
    return fallback;
  }

  UserModel copyWith({
    String? id,
    String? name,
    String? email,
    UserRole? role,
    String? department,
    String? designation,
    String? phone,
    String? avatarUrl,
    double? homeLatitude,
    double? homeLongitude,
    bool clearAvatarUrl = false,
    bool? isActive,
    bool? isApproved,
    List<String>? assignedProjectIds,
    String? employeeCode,
    String? employmentType,
    DateTime? joiningDate,
    String? reportingToId,
    String? reportingToName,
    String? workLocation,
    String? nidNumber,
    String? emergencyContact,
    String? bankName,
    String? bankAccountNo,
    String? tinNumber,
    String? bloodGroup,
    String? address,
    DateTime? dateOfBirth,
    List<String>? expertise,
    Map<String, dynamic>? customPermissions,
  }) {
    return UserModel(
      id: id ?? this.id,
      name: name ?? this.name,
      email: email ?? this.email,
      role: role ?? this.role,
      department: department ?? this.department,
      designation: designation ?? this.designation,
      phone: phone ?? this.phone,
      avatarUrl: clearAvatarUrl ? null : (avatarUrl ?? this.avatarUrl),
      homeLatitude: homeLatitude ?? this.homeLatitude,
      homeLongitude: homeLongitude ?? this.homeLongitude,
      isActive: isActive ?? this.isActive,
      isApproved: isApproved ?? this.isApproved,
      assignedProjectIds: assignedProjectIds ?? this.assignedProjectIds,
      employeeCode: employeeCode ?? this.employeeCode,
      employmentType: employmentType ?? this.employmentType,
      joiningDate: joiningDate ?? this.joiningDate,
      reportingToId: reportingToId ?? this.reportingToId,
      reportingToName: reportingToName ?? this.reportingToName,
      workLocation: workLocation ?? this.workLocation,
      nidNumber: nidNumber ?? this.nidNumber,
      emergencyContact: emergencyContact ?? this.emergencyContact,
      bankName: bankName ?? this.bankName,
      bankAccountNo: bankAccountNo ?? this.bankAccountNo,
      tinNumber: tinNumber ?? this.tinNumber,
      bloodGroup: bloodGroup ?? this.bloodGroup,
      address: address ?? this.address,
      dateOfBirth: dateOfBirth ?? this.dateOfBirth,
      expertise: expertise ?? this.expertise,
      customPermissions: customPermissions ?? this.customPermissions,
    );
  }

  factory UserModel.fromJson(Map<String, dynamic> json) {
    List<String> parseStringList(dynamic raw) {
      if (raw is List) {
        return raw.map((e) => e.toString()).where((s) => s.isNotEmpty).toList();
      }
      if (raw is String && raw.trim().isNotEmpty) {
        return raw
            .split(',')
            .map((e) => e.trim())
            .where((s) => s.isNotEmpty)
            .toList();
      }
      return const [];
    }

    DateTime? parseDate(dynamic raw) {
      if (raw == null) return null;
      return DateTime.tryParse(raw.toString());
    }

    final rawPerms = json['custom_permissions'] ?? json['customPermissions'];
    final Map<String, dynamic> perms =
        rawPerms is Map<String, dynamic>
            ? Map<String, dynamic>.from(rawPerms)
            : rawPerms is Map
                ? rawPerms.map((k, v) => MapEntry(k.toString(), v))
                : const {};

    final roleStr = json['role']?.toString() ?? 'project_member';

    return UserModel(
      id: (json['id'] ?? '').toString(),
      name: (json['name'] ?? json['full_name'] ?? json['fullName'] ?? '')
          .toString(),
      email: (json['email'] ?? '').toString(),
      role: UserRole.fromString(roleStr),
      department: (json['department'] ?? '').toString(),
      designation: json['designation']?.toString(),
      phone: json['phone']?.toString(),
      avatarUrl: (json['avatar_url'] ?? json['avatarUrl'])?.toString(),
      homeLatitude: _asDouble(json['home_latitude'] ?? json['homeLatitude']),
      homeLongitude: _asDouble(json['home_longitude'] ?? json['homeLongitude']),
      isActive: json['is_active'] ?? json['isActive'] ?? true,
      isApproved: json['is_approved'] ??
          json['isApproved'] ??
          (json['is_active'] ?? json['isActive'] ?? true),
      assignedProjectIds: parseStringList(
        json['assigned_project_ids'] ?? json['assignedProjectIds'],
      ),
      employeeCode:
          (json['employee_code'] ?? json['employeeCode'])?.toString(),
      employmentType:
          (json['employment_type'] ?? json['employmentType'])?.toString(),
      joiningDate: parseDate(json['joining_date'] ?? json['joiningDate']),
      reportingToId:
          (json['reporting_to'] ?? json['reportingTo'] ?? json['reporting_to_id'])
              ?.toString(),
      reportingToName:
          (json['reporting_to_name'] ?? json['reportingToName'])?.toString(),
      workLocation:
          (json['work_location'] ?? json['workLocation'])?.toString(),
      nidNumber: (json['nid_number'] ?? json['nidNumber'])?.toString(),
      emergencyContact:
          (json['emergency_contact'] ?? json['emergencyContact'])?.toString(),
      bankName: (json['bank_name'] ?? json['bankName'])?.toString(),
      bankAccountNo:
          (json['bank_account_no'] ?? json['bankAccountNo'])?.toString(),
      tinNumber: (json['tin_number'] ?? json['tinNumber'])?.toString(),
      bloodGroup: (json['blood_group'] ?? json['bloodGroup'])?.toString(),
      address: json['address']?.toString(),
      dateOfBirth: parseDate(json['date_of_birth'] ?? json['dateOfBirth']),
      expertise: parseStringList(json['expertise'] ?? json['skills']),
      customPermissions: perms,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'name': name,
      'email': email,
      'role': role.apiValue,
      'department': department,
      if (designation != null) 'designation': designation,
      if (phone != null) 'phone': phone,
      if (avatarUrl != null) ...{
        'avatar_url': avatarUrl,
        'avatarUrl': avatarUrl,
      },
      if (homeLatitude != null) 'home_latitude': homeLatitude,
      if (homeLongitude != null) 'home_longitude': homeLongitude,
      'is_active': isActive,
      'is_approved': isApproved,
      'assigned_project_ids': assignedProjectIds,
      if (employeeCode != null) 'employee_code': employeeCode,
      if (employmentType != null) 'employment_type': employmentType,
      if (joiningDate != null) 'joining_date': joiningDate!.toIso8601String(),
      if (reportingToId != null) 'reporting_to': reportingToId,
      if (reportingToName != null) 'reporting_to_name': reportingToName,
      if (workLocation != null) 'work_location': workLocation,
      if (nidNumber != null) 'nid_number': nidNumber,
      if (emergencyContact != null) 'emergency_contact': emergencyContact,
      if (bankName != null) 'bank_name': bankName,
      if (bankAccountNo != null) 'bank_account_no': bankAccountNo,
      if (tinNumber != null) 'tin_number': tinNumber,
      if (bloodGroup != null) 'blood_group': bloodGroup,
      if (address != null) 'address': address,
      if (dateOfBirth != null)
        'date_of_birth': dateOfBirth!.toIso8601String(),
      if (expertise.isNotEmpty) 'expertise': expertise,
      if (customPermissions.isNotEmpty) 'custom_permissions': customPermissions,
    };
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is UserModel &&
          runtimeType == other.runtimeType &&
          (id.isNotEmpty ? id == other.id : email == other.email);

  @override
  int get hashCode => id.isNotEmpty ? id.hashCode : email.hashCode;
}

double? _asDouble(dynamic value) =>
    value is num ? value.toDouble() : double.tryParse(value?.toString() ?? '');
