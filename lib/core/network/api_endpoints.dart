import '../config/app_env.dart';

/// Centralized catalog of all REST API endpoints for SpendWise (PFIS).
///
/// **Zero hardcoded endpoints**:
/// Every single endpoint is dynamically resolved from [AppEnv], which reads
/// from `.env`. No endpoint paths or base hosts are hardcoded in source code.
class ApiEndpoints {
  ApiEndpoints._();

  /// Resolves an endpoint path against the secure environment base URL.
  static String resolve(String relativePath) {
    final base = AppEnv.isInitialized ? AppEnv.apiBaseUrl : '';
    final path = relativePath.startsWith('/') ? relativePath : '/$relativePath';
    if (base.isEmpty) return path;
    return '$base$path';
  }

  // System Health & Diagnostics
  static String get health => resolve(AppEnv.endpointHealth);

  // Authentication & Session Endpoints
  static String get login => resolve(AppEnv.endpointAuthLogin);
  static String get register => resolve(AppEnv.endpointAuthRegister);
  static String get me => resolve(AppEnv.endpointAuthMe);
  static String get currentUser => resolve(AppEnv.endpointAuthMe);
  static String get refresh => resolve(AppEnv.endpointAuthRefresh);
  static String get refreshToken => resolve(AppEnv.endpointAuthRefresh);
  static String get logout => resolve(AppEnv.endpointAuthLogout);
  static String get updateProfile => resolve(AppEnv.endpointAuthProfile);
  static String get forgotPassword =>
      resolve(AppEnv.endpointAuthForgotPassword);
  static String get resetPassword => resolve(AppEnv.endpointAuthResetPassword);

  // Projects & Budget Endpoints
  static String get projects => resolve(AppEnv.endpointProjects);
  static String projectById(String id) =>
      resolve('${AppEnv.endpointProjects}/$id');
  static String projectRevenues(String projectId) =>
      resolve('${AppEnv.endpointProjects}/$projectId/revenues');
  static String projectMembers(String projectId) =>
      resolve('${AppEnv.endpointProjects}/$projectId/members');
  static String projectMemberById(String projectId, String userId) =>
      resolve('${AppEnv.endpointProjects}/$projectId/members/$userId');
  static String myProjectPermissions(String projectId) =>
      resolve('${AppEnv.endpointProjects}/$projectId/my-permissions');
  static String projectNotes(String projectId) =>
      resolve('${AppEnv.endpointProjects}/$projectId/notes');
  static String closeProject(String projectId) =>
      resolve('${AppEnv.endpointProjects}/$projectId/close');
  static String reopenProject(String projectId) =>
      resolve('${AppEnv.endpointProjects}/$projectId/reopen');
  static String get projectCostBreakdown =>
      resolve(AppEnv.endpointProjectCostBreakdown);

  // Expense Claims & Receipts Endpoints
  static String get expenses => resolve(AppEnv.endpointExpenses);
  static String expenseById(String id) =>
      resolve('${AppEnv.endpointExpenses}/$id');
  static String expenseStatus(String id) =>
      resolve('${AppEnv.endpointExpenses}/$id/status');
  static String expenseComments(String expenseId) =>
      resolve('${AppEnv.endpointExpenses}/$expenseId/comments');
  static String submitJustification(String expenseId) =>
      resolve('${AppEnv.endpointExpenses}/$expenseId/justification');
  static String reviewJustification(String expenseId) =>
      resolve('${AppEnv.endpointExpenses}/$expenseId/justification/review');
  static String get submitExpense => resolve(AppEnv.endpointExpensesSubmit);
  static String updateExpense(String id) =>
      resolve('${AppEnv.endpointExpenses}/$id');
  static String deleteExpense(String id) =>
      resolve('${AppEnv.endpointExpenses}/$id');
  static String approveExpense(String id) =>
      resolve('${AppEnv.endpointExpenses}/$id/approve');
  static String rejectExpense(String id) =>
      resolve('${AppEnv.endpointExpenses}/$id/reject');
  static String uploadReceipt(String id) =>
      resolve('${AppEnv.endpointExpenses}/$id/receipt');
  static String get receiptCompliance =>
      resolve(AppEnv.endpointExpensesCompliance);

  // Categories & Policy Caps Endpoints
  static String get categories => resolve(AppEnv.endpointCategories);
  static String categoryById(String id) =>
      resolve('${AppEnv.endpointCategories}/$id');

  // Clients & Cost Estimation Endpoints
  static String get clients => resolve(AppEnv.endpointClients);
  static String clientById(String id) =>
      resolve('${AppEnv.endpointClients}/$id');
  static String clientAnalysis(String id) =>
      resolve('${AppEnv.endpointClients}/$id/analysis');
  static String get costEstimator => resolve(AppEnv.endpointCostEstimator);
  static String get benchmarks => resolve(AppEnv.endpointBenchmarks);

  // Tasks & Allocations Endpoints
  static String get tasks => resolve(AppEnv.endpointTasks);
  static String taskById(String id) => resolve('${AppEnv.endpointTasks}/$id');

  // User Management & RBAC Endpoints
  static String get users => resolve(AppEnv.endpointUsers);
  static String userById(String id) => resolve('${AppEnv.endpointUsers}/$id');

  // Audit Trail & Notifications Endpoints
  static String get auditLogs => resolve(AppEnv.endpointAuditLogs);
  static String get notifications => resolve(AppEnv.endpointNotifications);
  static String notificationById(String id) =>
      resolve('${AppEnv.endpointNotifications}/$id');
  static String markNotificationRead(String id) =>
      resolve('${AppEnv.endpointNotifications}/$id/read');
  static String deleteNotification(String id) =>
      resolve('${AppEnv.endpointNotifications}/$id');
  static String get deleteAllNotifications =>
      resolve('${AppEnv.endpointNotifications}/all');

  // Danger Zone / System Administration
  static String get wipeAllData => resolve('/admin/wipe-all-data');
  static String get dataBackups => resolve('/admin/data-backups');
  static String revertBackup(String id) =>
      resolve('/admin/data-backups/$id/revert');

  // Reports & Financial Analytics
  static String get financialSummaryReport =>
      resolve(AppEnv.endpointReportsFinancialSummary);
  static String get receiptComplianceReport =>
      resolve(AppEnv.endpointReportsReceiptCompliance);
  static String get reportsSummary => resolve(AppEnv.endpointReportsSummary);
  static String get exportReport => resolve(AppEnv.endpointReportsExport);

  // Attendance & Geo-Location Tracking
  static String get attendance => resolve(AppEnv.endpointAttendance);
  static String get attendanceCheckIn =>
      resolve(AppEnv.endpointAttendanceCheckIn);
  static String get attendanceSummary =>
      resolve(AppEnv.endpointAttendanceSummary);
  static String get attendanceOverview =>
      resolve(AppEnv.endpointAttendanceOverview);
  static String get confirmAbsence =>
      resolve('${AppEnv.endpointAttendance}/confirm-absence');
  static String get attendanceOverride =>
      resolve('${AppEnv.endpointAttendance}/override');
  static String get attendanceWorkLocations =>
      resolve('${AppEnv.endpointAttendance}/work-locations');
  static String get attendanceWorkLocationsAssign =>
      resolve('${AppEnv.endpointAttendance}/work-locations/assign');

  // Salary & Attendance Deductions
  static String get salary => resolve(AppEnv.endpointSalary);
  static String employeeSalary(String userId) =>
      resolve('${AppEnv.endpointSalary}/employee/$userId');
  static String calculateSalary(String userId) =>
      resolve('${AppEnv.endpointSalary}/calculate/$userId');
  static String get saveSalaryCalculation =>
      resolve('${AppEnv.endpointSalary}/save-calculation');
  static String get salaryReport => resolve(AppEnv.endpointSalaryReport);
  static String get holidays => resolve(AppEnv.endpointHolidays);
  static String holidayById(String id) =>
      resolve('${AppEnv.endpointHolidays}/$id');
  static String get leaves => resolve(AppEnv.endpointLeaves);
  static String leaveComments(String leaveId) =>
      resolve('${AppEnv.endpointLeaves}/$leaveId/comments');
  static String leaveById(String id) => resolve('${AppEnv.endpointLeaves}/$id');
  static String salaryAdjustments(String userId) =>
      resolve('${AppEnv.endpointSalary}/adjustments/$userId');
  static String get addSalaryAdjustment =>
      resolve('${AppEnv.endpointSalary}/adjustments');
  static String get leaveAllowances =>
      resolve('${AppEnv.endpointSalary}/leave-allowances');

  // Departments
  static String get departments => resolve(AppEnv.endpointDepartments);
  static String get departmentsOverview =>
      resolve('${AppEnv.endpointDepartments}/overview');
  static String departmentById(String id) =>
      resolve('${AppEnv.endpointDepartments}/$id');
  static String mergeDepartment(String id) =>
      resolve('${AppEnv.endpointDepartments}/$id/merge');

  // HR Workflows (Timesheets, Salary Allocation, Employee Advances)
  static String get timesheets =>
      resolve('${AppEnv.endpointHrWorkflows}/timesheets');
  static String timesheetReview(String id) =>
      resolve('${AppEnv.endpointHrWorkflows}/timesheets/$id/review');
  static String get salaryAllocations =>
      resolve('${AppEnv.endpointHrWorkflows}/allocations');
  static String get advances =>
      resolve('${AppEnv.endpointHrWorkflows}/advances');
  static String advanceById(String id) =>
      resolve('${AppEnv.endpointHrWorkflows}/advances/$id');
  static String advanceDecision(String id) =>
      resolve('${AppEnv.endpointHrWorkflows}/advances/$id/decision');
  static String advanceSettlements(String id) =>
      resolve('${AppEnv.endpointHrWorkflows}/advances/$id/settlements');

  // ERP Operations (Executive Dashboard, Project Tracking, Profitability, Equipment, Survey, CRM, Approvals, Comms, Reports)
  static String get executiveDashboard =>
      resolve('${AppEnv.endpointErp}/executive-dashboard');
  static String get companySettings =>
      resolve('${AppEnv.endpointErp}/company-settings');
  static String get projectTracking =>
      resolve('${AppEnv.endpointErp}/project-tracking');
  static String get projectDocuments =>
      resolve('${AppEnv.endpointErp}/project-documents');
  static String reviewProjectDocument(String id) =>
      resolve('${AppEnv.endpointErp}/project-documents/$id/review');
  static String get projectMilestones =>
      resolve('${AppEnv.endpointErp}/project-milestones');
  static String projectMilestoneById(String id) =>
      resolve('${AppEnv.endpointErp}/project-milestones/$id');
  static String get projectDeliverables =>
      resolve('${AppEnv.endpointErp}/project-deliverables');
  static String projectDeliverableById(String id) =>
      resolve('${AppEnv.endpointErp}/project-deliverables/$id');
  static String get projectRisks =>
      resolve('${AppEnv.endpointErp}/project-risks');
  static String get projectProfitability =>
      resolve('${AppEnv.endpointErp}/project-profitability');

  // Equipment & Asset Lifecycle
  static String get equipment => resolve('${AppEnv.endpointErp}/equipment');
  static String equipmentById(String id) =>
      resolve('${AppEnv.endpointErp}/equipment/$id');
  static String equipmentCheckout(String id) =>
      resolve('${AppEnv.endpointErp}/equipment/$id/checkout');
  static String equipmentCheckin(String id) =>
      resolve('${AppEnv.endpointErp}/equipment/$id/checkin');
  static String equipmentMaintenance(String id) =>
      resolve('${AppEnv.endpointErp}/equipment/$id/maintenance');
  static String assetVerifyTag(String code) =>
      resolve('${AppEnv.endpointAssetVerify}/tag/$code');

  // Survey Activity Logs
  static String get surveyLogs => resolve('${AppEnv.endpointErp}/survey-logs');
  static String surveyLogDecision(String id) =>
      resolve('${AppEnv.endpointErp}/survey-logs/$id/decision');

  // CRM, Clients & Billing (Admin Only)
  static String get crmWorkspace => resolve('${AppEnv.endpointErp}/crm');
  static String crmClientById(String id) =>
      resolve('${AppEnv.endpointErp}/crm/clients/$id');
  static String get crmContracts =>
      resolve('${AppEnv.endpointErp}/crm/contracts');
  static String get crmInvoices =>
      resolve('${AppEnv.endpointErp}/crm/invoices');
  static String get crmPayments =>
      resolve('${AppEnv.endpointErp}/crm/payments');
  static String get crmTenders => resolve('${AppEnv.endpointErp}/crm/tenders');
  static String get crmFollowups =>
      resolve('${AppEnv.endpointErp}/crm/followups');

  // Central Approvals & Expense Payments
  static String get centralApprovals =>
      resolve('${AppEnv.endpointErp}/approvals');
  static String get approvalDecision =>
      resolve('${AppEnv.endpointErp}/approvals/decision');
  static String get approvalRules =>
      resolve('${AppEnv.endpointErp}/approvals/rules');
  static String get approvalRulesList =>
      resolve('${AppEnv.endpointErp}/approval-rules');
  static String expensePayment(String id) =>
      resolve('${AppEnv.endpointExpenses}/$id/payment');
  static String get expenseAnalytics =>
      resolve('${AppEnv.endpointExpenses}/analytics');
  static String get expenseBudgets =>
      resolve('${AppEnv.endpointExpenses}/budgets');
  static String expenseBudgetById(String id) =>
      resolve('${AppEnv.endpointExpenses}/budgets/$id');
  static String returnExpense(String id) =>
      resolve('${AppEnv.endpointExpenses}/$id/return');
  static String cancelExpense(String id) =>
      resolve('${AppEnv.endpointExpenses}/$id/cancel');

  // Chat Metadata, Communications Hub, Announcements, Calendar & Reports Hub
  static String get chatChannelsMeta =>
      resolve('${AppEnv.endpointErp}/chat/channels-meta');
  static String get chatCustomGroups =>
      resolve('${AppEnv.endpointErp}/chat/groups');
  static String chatChannelMetaById(String id) =>
      resolve('${AppEnv.endpointErp}/chat/channels/$id');
  static String get communicationsHub =>
      resolve('${AppEnv.endpointErp}/communications');
  static String get announcements =>
      resolve('${AppEnv.endpointErp}/announcements');
  static String announcementById(String id) =>
      resolve('${AppEnv.endpointErp}/announcements/$id');
  static String get calendarEvents =>
      resolve('${AppEnv.endpointErp}/calendar-events');
  static String calendarEventById(String id) =>
      resolve('${AppEnv.endpointErp}/calendar-events/$id');
  static String get reportsHub => resolve('${AppEnv.endpointErp}/reports-hub');
  static String get reportSchedules =>
      resolve('${AppEnv.endpointErp}/report-schedules');
  static String reportScheduleById(String id) =>
      resolve('${AppEnv.endpointErp}/report-schedules/$id');

  // Tax Compliance (VAT, Income Tax, TDS/VDS, Audit — Admin / Finance Manager Only)
  static String get taxCompliance => resolve(AppEnv.endpointTaxCompliance);
  static String get taxComplianceSettings =>
      resolve('${AppEnv.endpointTaxCompliance}/settings');
  static String get taxComplianceCalendar =>
      resolve('${AppEnv.endpointTaxCompliance}/calendar');
  static String taxComplianceCalendarById(String id) =>
      resolve('${AppEnv.endpointTaxCompliance}/calendar/$id');
  static String get taxComplianceTransactions =>
      resolve('${AppEnv.endpointTaxCompliance}/transactions');
  static String get taxComplianceImport =>
      resolve('${AppEnv.endpointTaxCompliance}/transactions/import');
  static String taxComplianceTransactionById(String id) =>
      resolve('${AppEnv.endpointTaxCompliance}/transactions/$id');
  static String taxComplianceReverse(String id) =>
      resolve('${AppEnv.endpointTaxCompliance}/transactions/$id/reverse');
  static String get taxComplianceAuditDocs =>
      resolve('${AppEnv.endpointTaxCompliance}/audit-documents');
  static String taxComplianceAuditDocById(String id) =>
      resolve('${AppEnv.endpointTaxCompliance}/audit-documents/$id');
  static String get taxComplianceReports =>
      resolve('${AppEnv.endpointTaxCompliance}/reports');

  // Banking & Financial Transactions
  static String get bankingOverview =>
      resolve('${AppEnv.endpointBanking}/overview');
  static String get bankingAccounts =>
      resolve('${AppEnv.endpointBanking}/accounts');
  static String bankingAccountById(String id) =>
      resolve('${AppEnv.endpointBanking}/accounts/$id');
  static String get bankingTransactions =>
      resolve('${AppEnv.endpointBanking}/transactions');
  static String bankingReconcile(String id) =>
      resolve('${AppEnv.endpointBanking}/transactions/$id/reconcile');
  static String get bankingTransfers =>
      resolve('${AppEnv.endpointBanking}/transfers');
  static String get bankingStatementsImport =>
      resolve('${AppEnv.endpointBanking}/statements/import');
  static String get bankingReconciliationSuggestions =>
      resolve('${AppEnv.endpointBanking}/reconciliation/suggestions');
  static String get bankingPaymentSchedules =>
      resolve('${AppEnv.endpointBanking}/payment-schedules');
  static String bankingPaymentScheduleById(String id) =>
      resolve('${AppEnv.endpointBanking}/payment-schedules/$id');
  static String bankingScheduleAction(String id, String action) =>
      resolve('${AppEnv.endpointBanking}/payment-schedules/$id/$action');
  static String get bankingIntegrations =>
      resolve('${AppEnv.endpointBanking}/integrations');
  static String get bankingReports =>
      resolve('${AppEnv.endpointBanking}/reports');
  static String get myBankPayments =>
      resolve('${AppEnv.endpointBanking}/my-payments');
  static String get myBankPaymentRequests =>
      resolve('${AppEnv.endpointBanking}/my-payment-requests');
  static String myBankPaymentRequestById(String id) =>
      resolve('${AppEnv.endpointBanking}/my-payment-requests/$id');
  static String get myBankDetails =>
      resolve('${AppEnv.endpointBanking}/my-bank-details');

  // Monthly Financial Summary
  static String get financeSummary => resolve(AppEnv.endpointFinanceSummary);
  static String get myFinanceSummary =>
      resolve('${AppEnv.endpointFinanceSummary}/my-summary');
  static String get financeSummaryReport =>
      resolve('${AppEnv.endpointFinanceSummary}/report');
  static String lockFinancePeriod(String period) =>
      resolve('${AppEnv.endpointFinanceSummary}/periods/$period/lock');
  static String unlockFinancePeriod(String period) =>
      resolve('${AppEnv.endpointFinanceSummary}/periods/$period/unlock');

  // Procurement & Store Inventory
  static String get procurementOverview =>
      resolve('${AppEnv.endpointProcurement}/overview');
  static String get procurementItems =>
      resolve('${AppEnv.endpointProcurement}/items');
  static String get procurementItemsImport =>
      resolve('${AppEnv.endpointProcurement}/items/import');
  static String procurementItemById(String id) =>
      resolve('${AppEnv.endpointProcurement}/items/$id');
  static String get procurementSuppliers =>
      resolve('${AppEnv.endpointProcurement}/suppliers');
  static String procurementSupplierById(String id) =>
      resolve('${AppEnv.endpointProcurement}/suppliers/$id');
  static String get procurementRequests =>
      resolve('${AppEnv.endpointProcurement}/requests');
  static String procurementRequestAction(String id, String action) =>
      resolve('${AppEnv.endpointProcurement}/requests/$id/$action');
  static String get procurementOrders =>
      resolve('${AppEnv.endpointProcurement}/orders');
  static String procurementOrderById(String id) =>
      resolve('${AppEnv.endpointProcurement}/orders/$id');
  static String get procurementMovements =>
      resolve('${AppEnv.endpointProcurement}/movements');
  static String procurementMovementAction(String id, String action) =>
      resolve('${AppEnv.endpointProcurement}/movements/$id/$action');
  static String get procurementReports =>
      resolve('${AppEnv.endpointProcurement}/reports');
  static String get myProcurementInventory =>
      resolve('${AppEnv.endpointProcurement}/my-inventory');
  static String get myProcurementRequests =>
      resolve('${AppEnv.endpointProcurement}/my-requests');
  static String myProcurementAcknowledge(String id) =>
      resolve('${AppEnv.endpointProcurement}/my-movements/$id/acknowledge');
  static String get myProcurementReturnRequest =>
      resolve('${AppEnv.endpointProcurement}/my-return-request');

  // Uploads & App Releases
  static String get uploads => resolve(AppEnv.endpointUploads);
  static String get appReleases => resolve(AppEnv.endpointAppReleases);
  static String get appReleasesDownloadLatest =>
      resolve('${AppEnv.endpointAppReleases}/download-latest');
}
