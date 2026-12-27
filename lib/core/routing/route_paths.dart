class RoutePaths {
  RoutePaths._();

  static const String splash = '/';
  static const String login = '/login';
  static const String register = '/register';
  static const String forgotPassword = '/forgot-password';
  static const String resetPassword = '/reset-password';

  // Shell / Tabs
  static const String home = '/home';
  static const String submitExpense = '/expenses/submit';
  static const String myExpenses = '/expenses/my';
  static const String approvalsQueue = '/approvals';
  static const String projects = '/projects';
  static const String projectsList = '/projects';
  static const String companySetup = '/admin/company';
  static const String reports = '/reports';
  static const String notifications = '/notifications';
  static const String profile = '/profile';
  static const String chatList = '/chat';
  static const String chatThreadPattern = '/chat/:id';

  // PFIS Specialized Routes
  static const String receiptCompliance = '/receipt-compliance';
  static const String monthlyEarningsDetail = '/earnings-detail';
  static const String portfolioValueDetail = '/portfolio-value-detail';
  static const String clientAnalysis = '/admin/client-analysis';
  static const String costEstimator = '/admin/cost-estimator';

  // Deep Link Sub-routes
  static const String expenseDetailPattern = '/expenses/:id';
  static const String editExpensePattern = '/expenses/:id/edit';
  static const String projectDetailPattern = '/projects/:id';
  static const String addProject = '/projects/new';
  static const String editProjectPattern = '/projects/:id/edit';
  static const String addRevenuePattern = '/projects/:id/revenues/new';
  static const String projectTeamPattern = '/projects/:id/team';
  static const String projectNotesPattern = '/projects/:id/notes';
  static const String taskDetail = '/tasks/:id';
  static const String tasks = '/tasks';
  static const String addTask = '/tasks/new';
  static const String companyDashboard = '/company-dashboard';
  static const String userManagement = '/admin/users';
  static const String addUser = '/admin/users/new';
  static const String editUser = '/admin/users/:id/edit';
  static const String categoryManagement = '/admin/categories';
  static const String auditLog = '/admin/audit-log';
  static const String notificationDetail = '/notifications/:id';
  static const String settings = '/settings';
  static const String employeeDetail = '/employees/:id';

  // Attendance & Geo-Location Tracking
  static const String attendanceDashboard = '/attendance';
  static const String monthlyAttendance = '/attendance/monthly';
  static const String employeeMonthlyAttendancePattern =
      '/attendance/monthly/:userId';
  static const String employeeAttendanceDayPattern =
      '/attendance/day/:userId/:date';
  static const String myAttendance = '/attendance/my';
  static const String attendanceSettings = '/admin/attendance-settings';
  static const String homeLocation = '/set-home-location';

  // Salary & Attendance Deductions
  static const String salaryDashboard = '/salary';
  static const String salaryDetailPattern = '/salary/:id';
  static const String mySalary = '/salary/my';
  static const String holidaysManagement = '/admin/holidays';

  // Leave Management & Requests
  static const String leaves = '/leaves';
  static const String leaveSettings = '/leaves/settings';
  static const String leaveDetailPattern = '/leaves/:id';
  static const String applyLeave = '/leaves/apply';

  // Storage & Document Retention
  static const String storageRetention = '/settings/storage-retention';

  // Canonical ERP Routes (00-layout through 05-procurement-chat-notifications-reports)
  static const String departments = '/departments';
  static const String salaryAllocation = '/hr/salary-allocation';
  static const String advances = '/hr/advances';
  static const String timesheets = '/hr/timesheets';
  static const String projectTracking = '/projects/tracking';
  static const String projectProfitability = '/projects/profitability';
  static const String equipment = '/admin/equipment';
  static const String surveyLogs = '/admin/survey-logs';
  static const String crm = '/admin/crm';
  static const String officeExpenses = '/finance/expenses';
  static const String vatTax = '/finance/vat-tax';
  static const String banking = '/finance/banking';
  static const String financeSummary = '/finance/summary';
  static const String procurement = '/procurement';

  static String salaryDetail(String id) => '/salary/$id';

  static String projectDetail(String id) => '/projects/$id';
  static String editProject(String id) => '/projects/$id/edit';
  static String addRevenue(String id) => '/projects/$id/revenues/new';
  static String projectTeam(String id) => '/projects/$id/team';
  static String projectNotes(String id) => '/projects/$id/notes';
  static String expenseDetail(String id) => '/expenses/$id';
  static String editExpense(String id) => '/expenses/$id/edit';
  static String employeeDetailPath(String id) => '/employees/$id';
  static String chatThread(String id) => '/chat/$id';
  static String leaveDetail(String id) => '/leaves/$id';
  static String employeeMonthlyAttendance(String userId) =>
      '/attendance/monthly/$userId';
  static String employeeAttendanceDay(String userId, String date) =>
      '/attendance/day/$userId/$date';
}
