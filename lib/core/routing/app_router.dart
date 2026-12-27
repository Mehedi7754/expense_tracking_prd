import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../models/leave_model.dart';
import '../../models/user_role.dart';
import '../../screens/admin/add_edit_user_screen.dart';
import '../../screens/admin/audit_log_screen.dart';
import '../../screens/admin/category_management_screen.dart';
import '../../screens/admin/client_analysis_screen.dart';
import '../../screens/admin/company_setup_screen.dart';
import '../../screens/admin/cost_estimator_screen.dart';
import '../../screens/admin/crm_clients_screen.dart';
import '../../screens/admin/equipment_lifecycle_screen.dart';
import '../../screens/admin/survey_logs_screen.dart';
import '../../screens/admin/user_management_screen.dart';
import '../../screens/approvals/approvals_queue_screen.dart';
import '../../screens/attendance/attendance_dashboard_screen.dart';
import '../../screens/attendance/attendance_settings_screen.dart';
import '../../screens/attendance/monthly_attendance_screen.dart';
import '../../screens/attendance/employee_monthly_attendance_screen.dart';
import '../../screens/attendance/employee_attendance_day_screen.dart';
import '../../screens/attendance/my_attendance_screen.dart';
import '../../screens/auth/forgot_password_screen.dart';
import '../../screens/auth/login_screen.dart';
import '../../screens/auth/reset_password_screen.dart';
import '../../screens/expenses/edit_expense_screen.dart';
import '../../screens/expenses/expense_detail_screen.dart';
import '../../screens/expenses/my_expenses_screen.dart';
import '../../screens/expenses/receipt_compliance_screen.dart';
import '../../screens/expenses/submit_expense_screen.dart';
import '../../screens/finance/banking_screen.dart';
import '../../screens/finance/financial_summary_screen.dart';
import '../../screens/finance/office_expenses_screen.dart';
import '../../screens/finance/vat_tax_screen.dart';
import '../../screens/home/monthly_earnings_detail_screen.dart';
import '../../screens/home/portfolio_value_detail_screen.dart';
import '../../screens/hr/departments_screen.dart';
import '../../screens/hr/employee_advances_screen.dart';
import '../../screens/hr/salary_allocation_screen.dart';
import '../../screens/hr/timesheets_screen.dart';
import '../../screens/main_shell_screen.dart';
import '../../screens/notifications/notification_detail_screen.dart';
import '../../screens/notifications/notifications_screen.dart';
import '../../screens/procurement/procurement_inventory_screen.dart';
import '../../screens/profile/employee_detail_screen.dart';
import '../../screens/profile/profile_screen.dart';
import '../../screens/profile/settings_screen.dart';
import '../../screens/projects/add_edit_project_screen.dart';
import '../../screens/projects/add_revenue_screen.dart';
import '../../screens/projects/project_detail_screen.dart';
import '../../screens/projects/project_notes_history_screen.dart';
import '../../screens/projects/project_profitability_screen.dart';
import '../../screens/projects/project_team_screen.dart';
import '../../screens/projects/project_tracking_screen.dart';
import '../../screens/projects/projects_list_screen.dart';
import '../../screens/reports/company_dashboard_screen.dart';
import '../../screens/reports/reports_screen.dart';
import '../../screens/salary/salary_dashboard_screen.dart';
import '../../screens/salary/salary_detail_screen.dart';
import '../../screens/salary/my_salary_screen.dart';
import '../../screens/salary/holidays_management_screen.dart';
import '../../screens/leaves/leave_management_screen.dart';
import '../../screens/leaves/leave_settings_screen.dart';
import '../../screens/leaves/leave_detail_screen.dart';
import '../../screens/leaves/apply_leave_screen.dart';
import '../../screens/chat/chat_list_screen.dart';
import '../../screens/chat/chat_thread_screen.dart';
import '../../screens/splash/splash_screen.dart';
import '../../screens/tasks/add_edit_task_screen.dart';
import '../../screens/tasks/task_detail_screen.dart';
import '../../screens/tasks/tasks_screen.dart';
import '../../state/auth_provider.dart';
import '../widgets/home_location_setup_modal.dart';
import 'route_paths.dart';

class RouterNotifier extends ChangeNotifier {
  final Ref _ref;

  RouterNotifier(this._ref) {
    _ref.listen<AuthState>(authProvider, (_, __) => notifyListeners());
  }

  String? redirect(BuildContext context, GoRouterState state) {
    final authState = _ref.read(authProvider);
    final loc = state.matchedLocation;
    final isAuthenticated = authState.isAuthenticated;
    final currentUser = authState.currentUser;
    final role = currentUser?.role ?? UserRole.projectMember;

    // Public auth routes
    final isAuthRoute =
        loc == RoutePaths.splash ||
        loc == RoutePaths.login ||
        loc == RoutePaths.register ||
        loc == RoutePaths.forgotPassword ||
        loc == RoutePaths.resetPassword;

    if (!isAuthenticated && !isAuthRoute) {
      return RoutePaths.login;
    }

    if (isAuthenticated &&
        (loc == RoutePaths.login || loc == RoutePaths.register)) {
      return RoutePaths.home;
    }

    // Role-Based Guards
    if (isAuthenticated) {
      if (loc == RoutePaths.leaveSettings && !role.isAdmin) {
        return RoutePaths.leaves;
      }

      // CRM is strictly Admin-only (00-layout L5)
      if (loc == RoutePaths.crm && !role.canAccessCrm) {
        return RoutePaths.home;
      }

      // VAT & Tax is strictly Admin / Finance Manager only (00-layout L6, F16)
      if (loc == RoutePaths.vatTax && !role.canAccessVatTax) {
        return RoutePaths.home;
      }

      // Project Expenditure & Profitability is Admin / Finance Manager only
      if (loc == RoutePaths.projectProfitability &&
          !role.canAccessProfitability) {
        return RoutePaths.home;
      }

      // Office Expenses is non-Employee only (Employees use My Expenses)
      if (loc == RoutePaths.officeExpenses && role == UserRole.projectMember) {
        return RoutePaths.myExpenses;
      }

      // Admin routes guard (allow employees to access My Equipment & My Survey Logs,
      // and allow managers to access User Management)
      final isRoleScopedUnderAdmin =
          loc == RoutePaths.equipment || loc == RoutePaths.surveyLogs;
      if (loc == RoutePaths.userManagement) {
        if (!role.canManageUsers) {
          return RoutePaths.home;
        }
      } else if (loc.startsWith('/admin') &&
          !isRoleScopedUnderAdmin &&
          !role.isAdmin) {
        return RoutePaths.home;
      }

      // Finance / Admin company dashboard guard
      if (loc == RoutePaths.companyDashboard && !role.isFinanceStaff) {
        return RoutePaths.home;
      }

      // Add project guard (Manager and Admin only)
      if (loc == RoutePaths.addProject &&
          role != UserRole.projectManager &&
          !role.isAdmin &&
          !role.isFinanceStaff) {
        return RoutePaths.home;
      }

      // Receipt Compliance guard (Auditors/Viewers restricted)
      if (loc == RoutePaths.receiptCompliance && role == UserRole.viewer) {
        return RoutePaths.home;
      }

      // Total Portfolio Financials guard (Employees restricted)
      if (loc == RoutePaths.portfolioValueDetail &&
          role == UserRole.projectMember) {
        return RoutePaths.home;
      }
    }

    return null;
  }
}

final routerNotifierProvider = Provider<RouterNotifier>(
  (ref) => RouterNotifier(ref),
);

final routerProvider = Provider<GoRouter>((ref) {
  final notifier = ref.watch(routerNotifierProvider);

  return GoRouter(
    initialLocation: RoutePaths.splash,
    refreshListenable: notifier,
    redirect: notifier.redirect,
    routes: [
      GoRoute(
        path: RoutePaths.splash,
        builder: (context, state) => const SplashScreen(),
      ),
      GoRoute(
        path: RoutePaths.login,
        builder: (context, state) => const LoginScreen(),
      ),
      GoRoute(
        path: RoutePaths.register,
        redirect: (context, state) => RoutePaths.login,
      ),
      GoRoute(
        path: RoutePaths.forgotPassword,
        builder: (context, state) => const ForgotPasswordScreen(),
      ),
      GoRoute(
        path: RoutePaths.resetPassword,
        builder: (context, state) {
          final email =
              state.uri.queryParameters['email'] ?? (state.extra as String?);
          return ResetPasswordScreen(initialEmail: email);
        },
      ),

      // Main Shell Screen (Canonical 00-layout L2: Home, Departments, Project, More)
      GoRoute(
        path: RoutePaths.home,
        builder: (context, state) => const MainShellScreen(),
      ),

      // Departments (01-home-hr/slide-19)
      GoRoute(
        path: RoutePaths.departments,
        builder: (context, state) =>
            const DepartmentsScreen(embeddedInShell: false),
      ),

      // HR Workflows (Salary Allocation, Employee Advances, Timesheets)
      GoRoute(
        path: RoutePaths.salaryAllocation,
        builder: (context, state) => const SalaryAllocationScreen(),
      ),
      GoRoute(
        path: RoutePaths.advances,
        builder: (context, state) => const EmployeeAdvancesScreen(),
      ),
      GoRoute(
        path: RoutePaths.timesheets,
        builder: (context, state) => const TimesheetsScreen(),
      ),

      // Expense Routes
      GoRoute(
        path: RoutePaths.submitExpense,
        builder: (context, state) => const SubmitExpenseScreen(),
      ),
      GoRoute(
        path: RoutePaths.myExpenses,
        builder: (context, state) => const MyExpensesScreen(),
      ),
      // Bug 9 Fix: Alias for /expenses/my-expenses so legacy links do not get trapped by /expenses/:id
      GoRoute(
        path: '/expenses/my-expenses',
        builder: (context, state) => const MyExpensesScreen(),
      ),
      GoRoute(
        path: RoutePaths.receiptCompliance,
        builder: (context, state) => const ReceiptComplianceScreen(),
      ),
      GoRoute(
        path: RoutePaths.monthlyEarningsDetail,
        builder: (context, state) => const MonthlyEarningsDetailScreen(),
      ),
      GoRoute(
        path: RoutePaths.portfolioValueDetail,
        builder: (context, state) => const PortfolioValueDetailScreen(),
      ),
      // Bug 4 Fix: /expenses/new must be registered BEFORE /expenses/:id
      // so GoRouter doesn't treat 'new' as an expense ID.
      GoRoute(
        path: '/expenses/new',
        builder: (context, state) => const SubmitExpenseScreen(),
      ),
      GoRoute(
        path: RoutePaths.expenseDetailPattern,
        builder: (context, state) {
          final id = state.pathParameters['id'] ?? '';
          return ExpenseDetailScreen(expenseId: id);
        },
      ),
      GoRoute(
        path: RoutePaths.editExpensePattern,
        builder: (context, state) {
          final id = state.pathParameters['id'] ?? '';
          return EditExpenseScreen(expenseId: id);
        },
      ),

      // Approvals Queue
      GoRoute(
        path: RoutePaths.approvalsQueue,
        builder: (context, state) => const ApprovalsQueueScreen(),
      ),

      // Projects
      GoRoute(
        path: RoutePaths.projects,
        builder: (context, state) => const ProjectsListScreen(),
      ),
      GoRoute(
        path: RoutePaths.projectTracking,
        builder: (context, state) => ProjectTrackingScreen(
          initialTab: state.uri.queryParameters['tab'],
          initialProjectId: state.uri.queryParameters['projectId'],
        ),
      ),
      GoRoute(
        path: RoutePaths.projectProfitability,
        builder: (context, state) => const ProjectProfitabilityScreen(),
      ),
      // Administration ERP Suites (Equipment, Survey Logs, Admin-Only CRM)
      GoRoute(
        path: RoutePaths.equipment,
        builder: (context, state) => const EquipmentLifecycleScreen(),
      ),
      GoRoute(
        path: RoutePaths.surveyLogs,
        builder: (context, state) => const SurveyLogsScreen(),
      ),
      GoRoute(
        path: RoutePaths.crm,
        builder: (context, state) => const CrmClientsScreen(),
      ),

      // Finance & Accounts Suite (Office Expenses, Admin VAT/Tax, Banking, Summary)
      GoRoute(
        path: RoutePaths.officeExpenses,
        builder: (context, state) => const OfficeExpensesScreen(),
      ),
      GoRoute(
        path: RoutePaths.vatTax,
        builder: (context, state) => const VatTaxScreen(),
      ),
      GoRoute(
        path: RoutePaths.banking,
        builder: (context, state) => const BankingScreen(),
      ),
      GoRoute(
        path: RoutePaths.financeSummary,
        builder: (context, state) => const FinancialSummaryScreen(),
      ),

      // Procurement & Store Inventory
      GoRoute(
        path: RoutePaths.procurement,
        builder: (context, state) => const ProcurementInventoryScreen(),
      ),
      GoRoute(
        path: RoutePaths.addProject,
        builder: (context, state) => const AddEditProjectScreen(),
      ),
      GoRoute(
        path: RoutePaths.projectDetailPattern,
        builder: (context, state) {
          final id = state.pathParameters['id'] ?? '';
          return ProjectDetailScreen(projectId: id);
        },
      ),
      GoRoute(
        path: RoutePaths.editProjectPattern,
        builder: (context, state) {
          final id = state.pathParameters['id'] ?? '';
          return AddEditProjectScreen(projectId: id);
        },
      ),
      GoRoute(
        path: RoutePaths.addRevenuePattern,
        builder: (context, state) {
          final id = state.pathParameters['id'] ?? '';
          return AddRevenueScreen(projectId: id);
        },
      ),
      // Bug 2 Fix: Singular /revenue/new alias so both singular and plural work seamlessly
      GoRoute(
        path: '/projects/:id/revenue/new',
        builder: (context, state) {
          final id = state.pathParameters['id'] ?? '';
          return AddRevenueScreen(projectId: id);
        },
      ),
      GoRoute(
        path: RoutePaths.projectTeamPattern,
        builder: (context, state) {
          final id = state.pathParameters['id'] ?? '';
          return ProjectTeamScreen(projectId: id);
        },
      ),
      GoRoute(
        path: RoutePaths.projectNotesPattern,
        builder: (context, state) {
          final id = state.pathParameters['id'] ?? '';
          return ProjectNotesHistoryScreen(projectId: id);
        },
      ),

      // PFIS Intelligence Routes
      GoRoute(
        path: RoutePaths.clientAnalysis,
        builder: (context, state) => const ClientAnalysisScreen(),
      ),
      GoRoute(
        path: RoutePaths.costEstimator,
        builder: (context, state) => const CostEstimatorScreen(),
      ),

      // Tasks
      GoRoute(
        path: RoutePaths.tasks,
        builder: (context, state) => const TasksScreen(),
      ),
      GoRoute(
        path: RoutePaths.addTask,
        builder: (context, state) {
          final projectId = state.uri.queryParameters['projectId'];
          final taskId = state.uri.queryParameters['taskId'];
          return AddEditTaskScreen(projectId: projectId, taskId: taskId);
        },
      ),
      GoRoute(
        path: RoutePaths.taskDetail,
        builder: (context, state) {
          final id = state.pathParameters['id'] ?? '';
          return TaskDetailScreen(taskId: id);
        },
      ),

      // Reports & Company Dashboard
      GoRoute(
        path: RoutePaths.reports,
        builder: (context, state) => const ReportsScreen(),
      ),
      GoRoute(
        path: RoutePaths.companyDashboard,
        builder: (context, state) => const CompanyDashboardScreen(),
      ),

      // Administration
      GoRoute(
        path: RoutePaths.companySetup,
        builder: (context, state) => const CompanySetupScreen(),
      ),
      GoRoute(
        path: RoutePaths.userManagement,
        builder: (context, state) {
          final filter = state.uri.queryParameters['filter'];
          return UserManagementScreen(initialFilter: filter);
        },
      ),
      GoRoute(
        path: RoutePaths.addUser,
        builder: (context, state) => const AddEditUserScreen(),
      ),
      GoRoute(
        path: RoutePaths.editUser,
        builder: (context, state) {
          final id = state.pathParameters['id'] ?? '';
          return AddEditUserScreen(userId: id);
        },
      ),
      GoRoute(
        path: RoutePaths.categoryManagement,
        builder: (context, state) => const CategoryManagementScreen(),
      ),
      GoRoute(
        path: RoutePaths.auditLog,
        builder: (context, state) => const AuditLogScreen(),
      ),

      // Notifications
      GoRoute(
        path: RoutePaths.notifications,
        builder: (context, state) => const NotificationsScreen(),
      ),
      GoRoute(
        path: RoutePaths.notificationDetail,
        builder: (context, state) {
          final id = state.pathParameters['id'] ?? '';
          return NotificationDetailScreen(notificationId: id);
        },
      ),

      // Profile & Settings
      GoRoute(
        path: RoutePaths.profile,
        builder: (context, state) => const ProfileScreen(),
      ),
      GoRoute(
        path: RoutePaths.settings,
        builder: (context, state) => const SettingsScreen(),
      ),
      GoRoute(
        path: RoutePaths.employeeDetail,
        builder: (context, state) {
          final id = state.pathParameters['id'] ?? '';
          return EmployeeDetailScreen(employeeId: id);
        },
      ),
      GoRoute(
        path: '/profile/employee/:id',
        builder: (context, state) {
          final id = state.pathParameters['id'] ?? '';
          return EmployeeDetailScreen(employeeId: id);
        },
      ),

      // Attendance & Geo-Location Tracking
      GoRoute(
        path: RoutePaths.attendanceDashboard,
        builder: (context, state) => const AttendanceDashboardScreen(),
      ),
      GoRoute(
        path: RoutePaths.myAttendance,
        builder: (context, state) => const MyAttendanceScreen(),
      ),
      GoRoute(
        path: RoutePaths.monthlyAttendance,
        builder: (context, state) => const MonthlyAttendanceScreen(),
      ),
      GoRoute(
        path: RoutePaths.employeeMonthlyAttendancePattern,
        builder:
            (context, state) => EmployeeMonthlyAttendanceScreen(
              userId: state.pathParameters['userId'] ?? '',
              initialMonth:
                  state.extra is DateTime ? state.extra as DateTime : null,
            ),
      ),
      GoRoute(
        path: RoutePaths.employeeAttendanceDayPattern,
        builder:
            (context, state) => EmployeeAttendanceDayScreen(
              userId: state.pathParameters['userId'] ?? '',
              date: state.pathParameters['date'] ?? '',
            ),
      ),
      GoRoute(
        path: RoutePaths.attendanceSettings,
        builder: (context, state) => const AttendanceSettingsScreen(),
      ),

      // Salary & Attendance Deductions
      GoRoute(
        path: RoutePaths.salaryDashboard,
        builder: (context, state) => const SalaryDashboardScreen(),
      ),
      GoRoute(
        path: RoutePaths.mySalary,
        builder: (context, state) => const MySalaryScreen(),
      ),
      GoRoute(
        path: RoutePaths.salaryDetailPattern,
        builder: (context, state) {
          final id = state.pathParameters['id'] ?? '';
          return SalaryDetailScreen(userId: id);
        },
      ),
      GoRoute(
        path: RoutePaths.holidaysManagement,
        builder: (context, state) => const HolidaysManagementScreen(),
      ),
      // Leave Management & Requests
      GoRoute(
        path: RoutePaths.leaves,
        builder: (context, state) => const LeaveManagementScreen(),
      ),
      GoRoute(
        path: RoutePaths.leaveSettings,
        builder: (context, state) => const LeaveSettingsScreen(),
      ),
      GoRoute(
        path: RoutePaths.applyLeave,
        builder: (context, state) => ApplyLeaveScreen(
          editingLeave:
              state.extra is LeaveRecordModel
                  ? state.extra as LeaveRecordModel
                  : null,
        ),
      ),
      GoRoute(
        path: RoutePaths.leaveDetailPattern,
        builder:
            (context, state) =>
                LeaveDetailScreen(leaveId: state.pathParameters['id'] ?? ''),
      ),

      // Real-Time Corporate Chat & Messenger
      GoRoute(
        path: RoutePaths.chatList,
        builder: (context, state) => const ChatListScreen(),
      ),
      GoRoute(
        path: RoutePaths.chatThreadPattern,
        builder: (context, state) {
          final id = state.pathParameters['id'] ?? '';
          return ChatThreadScreen(channelId: id);
        },
      ),
      GoRoute(
        path: RoutePaths.homeLocation,
        builder: (context, state) {
          final user = ref.read(authProvider).currentUser;
          if (user != null) {
            WidgetsBinding.instance.addPostFrameCallback((_) {
              HomeLocationSetupModal.show(context, user);
            });
          }
          return const MainShellScreen();
        },
      ),
    ],
  );
});
