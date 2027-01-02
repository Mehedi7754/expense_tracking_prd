enum UserRole {
  mainAdmin,
  admin,
  financeManager,
  finance,
  projectManager,
  projectMember,
  viewer;

  /// Active ERP roles supported across mobile and backend API.
  static const List<UserRole> activeRoles = [
    UserRole.mainAdmin,
    UserRole.admin,
    UserRole.financeManager,
    UserRole.finance,
    UserRole.projectManager,
    UserRole.projectMember,
  ];

  /// Roles permitted during registration: Project Member and Project Manager only
  static const List<UserRole> registrationRoles = [
    UserRole.projectMember,
    UserRole.projectManager,
  ];

  String get displayName {
    switch (this) {
      case UserRole.mainAdmin:
        return 'Super Admin';
      case UserRole.admin:
        return 'Administrator';
      case UserRole.financeManager:
        return 'Finance Manager';
      case UserRole.finance:
        return 'Finance / Accounts';
      case UserRole.projectManager:
        return 'Project Manager';
      case UserRole.projectMember:
        return 'Project Member';
      case UserRole.viewer:
        return 'Viewer (Read-Only)';
    }
  }

  /// Canonical backend role slug sent to/from NestJS API.
  String get apiValue {
    switch (this) {
      case UserRole.mainAdmin:
        return 'main_admin';
      case UserRole.admin:
        return 'admin';
      case UserRole.financeManager:
        return 'finance_manager';
      case UserRole.finance:
        return 'finance';
      case UserRole.projectManager:
        return 'project_manager';
      case UserRole.projectMember:
        return 'project_member';
      case UserRole.viewer:
        return 'viewer';
    }
  }

  // Canonical ERP RBAC helpers (SRS Section 2.2)
  bool get isSuperAdmin => this == UserRole.mainAdmin;
  bool get isAdmin => this == UserRole.mainAdmin || this == UserRole.admin;
  bool get isFinanceAdmin => isAdmin || this == UserRole.financeManager;
  bool get isFinanceStaff => isFinanceAdmin || this == UserRole.finance;
  bool get isEmployee => this == UserRole.projectMember;

  /// CRM, Clients & Billing: strictly main_admin & admin only (00-layout L5).
  bool get canAccessCrm => isAdmin;

  /// VAT & Tax: strictly main_admin, admin & authorized finance_manager (L6, F16).
  bool get canAccessVatTax => isFinanceAdmin;

  /// Master Project Document Repository: Admin-only (02-project P17/P18).
  bool get canAccessProjectDocumentsRepo => isAdmin;

  /// Project Expenditure & Profitability: Admin / Finance Manager only (P40-P43).
  bool get canAccessProfitability => isFinanceAdmin;

  /// Banking Admin Console: Admin & Finance staff.
  bool get canAccessBankingAdmin => isFinanceStaff;

  /// Lock / Unlock accounting month.
  bool get canLockAccountingPeriod =>
      isSuperAdmin || this == UserRole.financeManager;

  /// Publish official announcements & company events.
  bool get canPublishAnnouncements => isAdmin;

  bool get canViewAllProjects => isAdmin || isFinanceStaff;
  bool get isAdminOrFinance => isAdmin || isFinanceStaff;

  /// Only Manager (projectManager) and Employee (projectMember) are required to check in.
  bool get requiresAttendanceCheckIn =>
      this == UserRole.projectManager || this == UserRole.projectMember;
  bool get canManageAttendanceAndSalary =>
      isAdmin || this == UserRole.projectManager || isFinanceStaff;
  bool get canCreateProject => isAdmin || this == UserRole.projectManager;
  bool get canUpdateProjectProgress =>
      isAdmin || this == UserRole.projectManager;
  bool get canManageUsers => isAdmin || this == UserRole.projectManager;
  bool get canApproveMembers =>
      isAdmin || this == UserRole.projectManager || isFinanceStaff;
  bool get canApproveExpenses =>
      isAdmin ||
      this == UserRole.projectManager ||
      this == UserRole.financeManager;
  bool get canApproveJustifications =>
      isAdmin || this == UserRole.projectManager;
  bool get canEnterExpenses =>
      this == UserRole.projectMember ||
      this == UserRole.projectManager ||
      isAdmin ||
      isFinanceStaff;
  bool get isReadOnly => this == UserRole.viewer;

  static UserRole fromString(String role) {
    switch (role
        .toLowerCase()
        .replaceAll(' ', '')
        .replaceAll('/', '')
        .replaceAll('_', '')) {
      case 'superadmin':
      case 'mainadmin':
        return UserRole.mainAdmin;
      case 'admin':
      case 'administrator':
        return UserRole.admin;
      case 'financemanager':
        return UserRole.financeManager;
      case 'finance':
      case 'accounts':
      case 'accountsfinance':
        return UserRole.finance;
      case 'projectadmin':
      case 'projectmanager':
      case 'manager':
        return UserRole.projectManager;
      case 'viewer':
      case 'readonly':
        return UserRole.viewer;
      case 'projectmember':
      case 'member':
      case 'employee':
      default:
        return UserRole.projectMember;
    }
  }
}
