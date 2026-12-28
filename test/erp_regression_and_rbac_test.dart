import 'dart:io';

import 'package:expense_tracking_prd/core/network/api_exceptions.dart';
import 'package:expense_tracking_prd/core/routing/erp_route_guards.dart';
import 'package:expense_tracking_prd/core/routing/route_paths.dart';
import 'package:expense_tracking_prd/core/utils/checkout_summary_validator.dart';
import 'package:expense_tracking_prd/core/utils/currency_formatter.dart';
import 'package:expense_tracking_prd/core/utils/date_formatter.dart';
import 'package:expense_tracking_prd/core/utils/fetch_cache_mixin.dart';
import 'package:expense_tracking_prd/models/admin_erp_models.dart';
import 'package:expense_tracking_prd/models/attendance_model.dart';
import 'package:expense_tracking_prd/models/chat_models.dart';
import 'package:expense_tracking_prd/models/company_config_model.dart';
import 'package:expense_tracking_prd/models/department_model.dart';
import 'package:expense_tracking_prd/models/executive_dashboard_model.dart';
import 'package:expense_tracking_prd/models/expense_model.dart';
import 'package:expense_tracking_prd/models/finance_erp_models.dart';
import 'package:expense_tracking_prd/models/hr_workflow_models.dart';
import 'package:expense_tracking_prd/models/leave_model.dart';
import 'package:expense_tracking_prd/models/notification_model.dart';
import 'package:expense_tracking_prd/models/operations_erp_models.dart';
import 'package:expense_tracking_prd/models/project_model.dart';
import 'package:expense_tracking_prd/models/project_tracking_models.dart';
import 'package:expense_tracking_prd/models/salary_model.dart';
import 'package:expense_tracking_prd/models/task_model.dart';
import 'package:expense_tracking_prd/models/user_role.dart';
import 'package:test/test.dart';

class _TestCache with FetchCacheMixin {
  int fetchCount = 0;

  Future<void> load({bool force = false, bool hasData = true, bool fail = false}) async {
    if (!shouldFetch(force: force, hasData: hasData)) return;
    markFetchStarted();
    fetchCount++;
    if (fail) {
      markFetchFailed();
      return;
    }
    markFetchCompleted();
  }
}

void main() {
  group('7-Role × Route RBAC Security Regression Matrix', () {
    test('redirects unauthenticated users from every protected route to /login', () {
      const protectedRoutes = [
        RoutePaths.home,
        RoutePaths.departments,
        RoutePaths.projects,
        RoutePaths.projectTracking,
        RoutePaths.projectProfitability,
        RoutePaths.crm,
        RoutePaths.equipment,
        RoutePaths.surveyLogs,
        RoutePaths.officeExpenses,
        RoutePaths.myExpenses,
        RoutePaths.vatTax,
        RoutePaths.banking,
        RoutePaths.financeSummary,
        RoutePaths.procurement,
        RoutePaths.approvalsQueue,
        RoutePaths.reports,
        RoutePaths.userManagement,
        RoutePaths.leaveSettings,
        RoutePaths.holidaysManagement,
        RoutePaths.attendanceSettings,
        RoutePaths.addProject,
        RoutePaths.salaryAllocation,
        RoutePaths.advances,
        RoutePaths.timesheets,
      ];

      for (final route in protectedRoutes) {
        expect(
          ErpRouteGuards.evaluateRedirect(
            isAuthenticated: false,
            location: route,
            role: UserRole.projectMember,
          ),
          RoutePaths.login,
          reason: 'Expected unauthenticated access to $route to redirect to /login',
        );
      }
    });

    test('allows unauthenticated users on public auth routes and redirects authed users off /login & /register', () {
      for (final route in ErpRouteGuards.publicAuthRoutes) {
        expect(
          ErpRouteGuards.evaluateRedirect(
            isAuthenticated: false,
            location: route,
            role: UserRole.projectMember,
          ),
          isNull,
          reason: 'Public auth route $route should be reachable when logged out',
        );
      }

      for (final route in [RoutePaths.login, RoutePaths.register]) {
        expect(
          ErpRouteGuards.evaluateRedirect(
            isAuthenticated: true,
            location: route,
            role: UserRole.mainAdmin,
          ),
          RoutePaths.home,
        );
      }
    });

    test('enforces strict role matrix across all 7 roles and sensitive ERP routes', () {
      // route -> expected redirect per role (null == allowed)
      final matrix = <String, Map<UserRole, String?>>{
        RoutePaths.crm: {
          UserRole.mainAdmin: null,
          UserRole.admin: null,
          UserRole.financeManager: RoutePaths.home,
          UserRole.finance: RoutePaths.home,
          UserRole.projectManager: RoutePaths.home,
          UserRole.projectMember: RoutePaths.home,
          UserRole.viewer: RoutePaths.home,
        },
        RoutePaths.vatTax: {
          UserRole.mainAdmin: null,
          UserRole.admin: null,
          UserRole.financeManager: null,
          UserRole.finance: RoutePaths.home,
          UserRole.projectManager: RoutePaths.home,
          UserRole.projectMember: RoutePaths.home,
          UserRole.viewer: RoutePaths.home,
        },
        RoutePaths.projectProfitability: {
          UserRole.mainAdmin: null,
          UserRole.admin: null,
          UserRole.financeManager: null,
          UserRole.finance: RoutePaths.home,
          UserRole.projectManager: RoutePaths.home,
          UserRole.projectMember: RoutePaths.home,
          UserRole.viewer: RoutePaths.home,
        },
        RoutePaths.officeExpenses: {
          UserRole.mainAdmin: null,
          UserRole.admin: null,
          UserRole.financeManager: null,
          UserRole.finance: null,
          UserRole.projectManager: null,
          UserRole.projectMember: RoutePaths.myExpenses,
          UserRole.viewer: null,
        },
        RoutePaths.equipment: {
          for (final role in UserRole.values) role: null,
        },
        RoutePaths.surveyLogs: {
          for (final role in UserRole.values) role: null,
        },
        RoutePaths.userManagement: {
          for (final role in UserRole.values)
            role: role.canManageUsers ? null : RoutePaths.home,
        },
        RoutePaths.leaveSettings: {
          for (final role in UserRole.values)
            role: role.isAdmin ? null : RoutePaths.leaves,
        },
        RoutePaths.holidaysManagement: {
          for (final role in UserRole.values)
            role: role.isAdmin ? null : RoutePaths.home,
        },
        RoutePaths.attendanceSettings: {
          for (final role in UserRole.values)
            role: role.isAdmin ? null : RoutePaths.home,
        },
        RoutePaths.addProject: {
          for (final role in UserRole.values)
            role:
                (role == UserRole.projectManager ||
                        role.isAdmin ||
                        role.isFinanceStaff)
                    ? null
                    : RoutePaths.home,
        },
      };

      for (final routeEntry in matrix.entries) {
        final route = routeEntry.key;
        for (final roleEntry in routeEntry.value.entries) {
          final role = roleEntry.key;
          final expected = roleEntry.value;
          final actual = ErpRouteGuards.evaluateRedirect(
            isAuthenticated: true,
            location: route,
            role: role,
          );
          expect(
            actual,
            expected,
            reason: 'Role ${role.name} visiting $route expected $expected, got $actual',
          );
        }
      }
    });
  });

  group('Core Domain Model Regression Tests', () {
    test('ExpenseModel computes tax/VAT totalCost and filters viewable receipt URLs', () {
      final exp = ExpenseModel.fromJson({
        'id': 'exp-1',
        'employee_id': 'u-1',
        'employee_name': 'Field Engineer',
        'project_id': 'p-1',
        'project_name': 'Padma Survey',
        'amount': 1050,
        'base_cost': 1000,
        'tax_rate': 5,
        'tax_amount': 50,
        'currency': 'BDT',
        'category_id': 'cat-1',
        'category_name': 'Equipment Rental',
        'category_icon': 'build',
        'note': 'Total station tripod',
        'status': 'approved',
        'receipt_photo_urls': [
          'https://cdn.example.com/r1.jpg',
          'invalid-local-path.jpg',
        ],
        'created_at': '2026-12-20T10:00:00.000Z',
      });

      expect(exp.baseCost, 1000.0);
      expect(exp.taxRate, 5.0);
      expect(exp.taxAmount, 50.0);
      expect(exp.totalCost, closeTo(1050.0, 0.001));
      expect(exp.status, ExpenseStatus.approved);
      expect(exp.receiptPhotoUrls, ['https://cdn.example.com/r1.jpg']);
      expect(exp.hasReceipt, isTrue);
    });

    test('ProjectModel maps progressStage thresholds and calculates tax deductions', () {
      ProjectModel mk(double pct, {String taxStatus = 'included'}) => ProjectModel.fromJson({
        'id': 'p-1',
        'project_id': 'GW-01',
        'name': 'River Survey',
        'client': 'BWDB',
        'gross_project_value': 1000000,
        'tax_status': taxStatus,
        'tax_rate': 0.15,
        'income_tax_rate': 0.05,
        'progress_percentage': pct,
      });

      expect(mk(0).progressStage, ProjectProgressStage.notStarted);
      expect(mk(45).progressStage, ProjectProgressStage.inProgress);
      expect(mk(75).progressStage, ProjectProgressStage.nearCompletion);
      expect(mk(100).progressStage, ProjectProgressStage.completed);

      final taxed = mk(50, taxStatus: 'included');
      expect(taxed.calculatedVat, closeTo(150000.0, 0.01));
      expect(taxed.calculatedIncomeTax, closeTo(50000.0, 0.01));
      expect(taxed.calculatedTax, closeTo(200000.0, 0.01));
    });

    test('TaskModel parses todo status and multiple assignees', () {
      final task = TaskModel.fromJson({
        'id': 't-1',
        'project_id': 'p-1',
        'title': 'Cross-section verification',
        'description': 'Verify BM-04',
        'assignee_id': 'u-1',
        'assignee_name': 'Lead',
        'assignees': [
          {'id': 'u-1', 'name': 'Lead'},
          {'id': 'u-2', 'name': 'Surveyor'},
        ],
        'due_date': '2026-12-30',
        'status': 'todo',
        'priority': 'high',
      });

      expect(task.status, TaskStatus.todo);
      expect(task.isAssignedTo('u-1'), isTrue);
      expect(task.isAssignedTo('u-2'), isTrue);
      expect(task.isAssignedTo('u-99'), isFalse);
      expect(task.assigneeNames, ['Lead', 'Surveyor']);
    });

    test('AttendanceRecordModel & EmployeeDailyAttendance handle coordinates and empty location safely', () {
      final southWest = AttendanceRecordModel.fromJson({
        'id': 'att-1',
        'userId': 'u-1',
        'date': '2026-12-20',
        'sessionType': 'morning',
        'loginTime': '2026-12-20T03:00:00.000Z',
        'latitude': -33.8688,
        'longitude': -118.2437,
        'workMode': 'field',
        'notes': '[Work Mode: Field] Site: Mawa Bank',
      });
      expect(southWest.hasValidLocation, isTrue);
      expect(southWest.formattedCoordinates, '33.8688° S, 118.2437° W');
      expect(southWest.isFieldDuty, isTrue);
      expect(southWest.fieldSite, 'Mawa Bank');

      const empty = EmployeeDailyAttendance(
        userId: 'u-1',
        userName: 'No Check-In',
        userEmail: 'u1@example.com',
        department: 'Survey',
        designation: 'Officer',
        role: 'Project Member',
        date: '2026-12-20',
        status: 'weekend',
      );
      expect(empty.hasLocationRecords, isFalse);
      expect(empty.locationSummary, 'No check-in location recorded');
    });

    test('SalaryCalculationModel computes present/absent equivalents', () {
      final sal = SalaryCalculationModel.fromJson({
        'userId': 'u-1',
        'userName': 'Engineer',
        'month': 12,
        'year': 2026,
        'monthlyBaseSalary': 66000,
        'configuredPayableWorkingDays': 22,
        'dailySalaryRate': 3000,
        'presentDays': 18,
        'halfDays': 2,
        'paidLeaveDays': 1,
        'unpaidLeaveDays': 1,
        'missingLoginDays': 0,
        'confirmedAbsentDays': 0,
        'totalAbsenceDeductions': 6000,
        'finalPayableSalary': 60000,
      });

      expect(sal.totalPresentEquivalent, 20.0);
      expect(sal.totalAbsentEquivalent, 2.0);
      expect(sal.finalPayableSalary, 60000.0);
    });

    test('LeaveRecordModel computes totalDays, pending status and unpaid flag', () {
      final leave = LeaveRecordModel.fromJson({
        'id': 'lv-1',
        'userId': 'u-1',
        'startDate': '2026-12-20',
        'endDate': '2026-12-22',
        'leaveType': 'unpaid',
        'reason': 'Family work',
        'isApproved': false,
        'status': 'pending',
      });

      expect(leave.totalDays, 3);
      expect(leave.isPending, isTrue);
      expect(leave.isPaid, isFalse);
      expect(leave.statusText, 'Pending approval');
    });

    test('ChatChannelModel, ChatMessageModel & NotificationModel serialize cleanly', () {
      final channel = ChatChannelModel.fromJson({
        'id': 'ch-1',
        'type': 'project',
        'projectName': 'Padma Survey',
        'unreadCount': 4,
        'lastMessage': {
          'id': 'm-0',
          'content': 'Uploaded RINEX data',
          'senderId': 'u-2',
          'senderName': 'Lead',
          'createdAt': '2026-12-20T10:00:00.000Z',
        },
      });
      expect(channel.isProject, isTrue);
      expect(channel.title, 'Padma Survey');
      expect(channel.unreadCount, 4);

      final msg = ChatMessageModel.fromJson({
        'id': 'm-1',
        'channelId': 'ch-1',
        'senderId': 'u-1',
        'senderName': 'Me',
        'content': 'Attached report',
        'fileUrl': 'https://cdn.example.com/report.pdf',
        'fileName': 'report.pdf',
      }, currentUserId: 'u-1');
      expect(msg.isMe, isTrue);
      expect(msg.hasFile, isTrue);

      final notif = NotificationModel.fromJson({
        'id': 'n-1',
        'userId': 'u-1',
        'title': 'Expense Approved',
        'message': 'Tripod rental approved',
        'type': 'expense_approved',
        'isRead': false,
      });
      expect(notif.type, NotificationType.expenseApproved);
      expect(notif.isRead, isFalse);
      expect(notif.copyWith(isRead: true).isRead, isTrue);
    });
  });

  group('Utilities, Caching & Exception Regression Tests', () {
    test('CurrencyFormatter formats BDT with Taka symbol and compact Indian units', () {
      expect(CurrencyFormatter.format(125000, currency: 'BDT'), '৳1,25,000');
      expect(CurrencyFormatter.format(1500000, currency: 'BDT', compact: true), '৳15L');
      expect(CurrencyFormatter.format(20000000, currency: 'BDT', compact: true), '৳2Cr');
      expect(CurrencyFormatter.format(4500, currency: 'BDT', compact: true), '৳4.5K');
      expect(CurrencyFormatter.formatPercentage(94.56, decimals: 1), '94.6%');
      expect(CurrencyFormatter.format(500), isNot(contains('₹')));
    });

    test('DateFormatter produces consistent short, dmy, monthYear and relative strings', () {
      final dt = DateTime(2026, 12, 28, 14, 30);
      expect(DateFormatter.formatShort(dt), 'Dec 28, 2026');
      expect(DateFormatter.formatDayMonthYear(dt), '28/12/2026');
      expect(DateFormatter.formatMonthYear(dt), 'December 2026');
      expect(DateFormatter.formatRelative(DateTime.now().subtract(const Duration(seconds: 15))), 'Just now');
      expect(DateFormatter.formatRelative(DateTime.now().subtract(const Duration(days: 1))), 'Yesterday');
    });

    test('FetchCacheMixin deduplicates in-flight calls, respects TTL, force, invalidation and failure', () async {
      final cache = _TestCache();

      // First fetch executes
      await cache.load(hasData: false);
      expect(cache.fetchCount, 1);

      // Within TTL with data -> skipped
      await cache.load(hasData: true);
      expect(cache.fetchCount, 1);

      // Force bypasses TTL
      await cache.load(force: true, hasData: true);
      expect(cache.fetchCount, 2);

      // Invalidate forces next fetch
      cache.invalidateCache();
      await cache.load(hasData: true);
      expect(cache.fetchCount, 3);

      // In-flight guard blocks concurrent call
      cache.markFetchStarted();
      expect(cache.shouldFetch(force: true, hasData: false), isFalse);
      cache.markFetchFailed();
      expect(cache.isFetching, isFalse);
      await cache.load(fail: true, hasData: false);
      expect(cache.isFetching, isFalse);
    });

    test('ApiException hierarchy maps HTTP status codes and messages properly', () {
      expect(const NetworkException().statusCode, isNull);
      expect(const UnauthorizedException().statusCode, 401);
      expect(const ForbiddenException().statusCode, 403);
      expect(const NotFoundException().statusCode, 404);
      expect(const ValidationException('bad input').statusCode, 422);
      expect(const ValidationException('bad', statusCode: 400).statusCode, 400);
      expect(const ServerException().statusCode, 500);
      expect(const ApiTimeoutException().statusCode, 408);
      expect(const ServerException('boom').toString(), contains('500'));
    });

    test('CheckoutSummaryValidator enforces mandatory 1-2 sentences (EN + BN)', () {
      expect(CheckoutSummaryValidator.validate(''), isNotNull);
      expect(CheckoutSummaryValidator.validate('Done.'), isNotNull);
      expect(CheckoutSummaryValidator.validate('A. B. C.'), isNotNull);
      expect(CheckoutSummaryValidator.validate('Completed GPS survey at Mawa site.'), isNull);
      expect(CheckoutSummaryValidator.validate('আজকের জরিপ কাজ শেষ হয়েছে। রিপোর্ট আপলোড করা হয়েছে।'), isNull);
    });
  });

  group('Defensive Empty-JSON & Clean Codebase Static-Contract Regression Tests', () {
    test('all ERP model fromJson parsers survive empty {} JSON without throwing', () {
      expect(() => CompanyConfigModel.fromJson(const {}), returnsNormally);
      expect(() => ExecutiveDashboardModel.fromJson(const {}), returnsNormally);
      expect(() => ProjectTrackingBundle.fromJson(const {}), returnsNormally);
      expect(() => ProjectProfitabilityModel.fromJson(const {}), returnsNormally);
      expect(() => EquipmentAssetModel.fromJson(const {}), returnsNormally);
      expect(() => SurveyLogModel.fromJson(const {}), returnsNormally);
      expect(() => CrmWorkspaceModel.fromJson(const {}), returnsNormally);
      expect(() => CentralApprovalItemModel.fromJson(const {}), returnsNormally);
      expect(() => ExpenseAnalyticsModel.fromJson(const {}), returnsNormally);
      expect(() => TaxComplianceWorkspaceModel.fromJson(const {}), returnsNormally);
      expect(() => BankingWorkspaceModel.fromJson(const {}), returnsNormally);
      expect(() => MonthlyFinancialSummaryModel.fromJson(const {}), returnsNormally);
      expect(() => ProcurementWorkspaceModel.fromJson(const {}), returnsNormally);
      expect(() => CommunicationsHubModel.fromJson(const {}), returnsNormally);
      expect(() => ReportsHubModel.fromJson(const {}), returnsNormally);
      expect(() => DepartmentModel.fromJson(const {}), returnsNormally);
      expect(() => SalaryAllocationModel.fromJson(const {}), returnsNormally);
      expect(() => EmployeeAdvanceModel.fromJson(const {}), returnsNormally);
      expect(() => TimesheetModel.fromJson(const {}), returnsNormally);
    });

    test('lib/ contains zero rupee glyphs and zero references to purged legacy UI classes', () {
      const bannedLegacySymbols = [
        'AppBottomNavBar',
        'CurvedDockBar',
        'QuickAccessDockMenu',
        'CompanyHubScreen',
        'ClientAnalysisScreen',
        'CostEstimatorScreen',
        'CompanyDashboardScreen',
        'MinimalAreaChart',
        'ReceiptComplianceScreen',
        'MonthlyEarningsDetailScreen',
        'PortfolioValueDetailScreen',
      ];

      final dartFiles =
          Directory('lib')
              .listSync(recursive: true)
              .whereType<File>()
              .where((f) => f.path.endsWith('.dart'))
              .toList();
      expect(dartFiles, isNotEmpty);

      for (final file in dartFiles) {
        final content = file.readAsStringSync();
        expect(
          content.contains('₹'),
          isFalse,
          reason: 'Forbidden rupee symbol found in ${file.path} (must use BDT / ৳)',
        );
        for (final symbol in bannedLegacySymbols) {
          expect(
            content.contains(symbol),
            isFalse,
            reason: 'Purged legacy symbol "$symbol" still referenced in ${file.path}',
          );
        }
      }
    });

    test('all purged dead lib/ files and legacy integration_test/ remain deleted', () {
      const purgedPaths = [
        'lib/core/widgets/app_bottom_nav_bar.dart',
        'lib/core/widgets/curved_dock_bar.dart',
        'lib/core/widgets/quick_access_dock_menu.dart',
        'lib/core/widgets/minimal_area_chart.dart',
        'lib/core/widgets/chart_widget.dart',
        'lib/core/widgets/budget_progress_bar.dart',
        'lib/core/widgets/date_range_picker_widget.dart',
        'lib/core/widgets/error_state_widget.dart',
        'lib/core/widgets/project_card.dart',
        'lib/core/widgets/stat_card.dart',
        'lib/core/services/background_receipt_uploader.dart',
        'lib/core/utils/report_filters.dart',
        'lib/screens/admin/company_hub_screen.dart',
        'lib/screens/admin/company_setup_screen.dart',
        'lib/screens/admin/category_management_screen.dart',
        'lib/screens/admin/audit_log_screen.dart',
        'lib/screens/admin/client_analysis_screen.dart',
        'lib/screens/admin/cost_estimator_screen.dart',
        'lib/screens/auth/register_screen.dart',
        'lib/screens/expenses/receipt_compliance_screen.dart',
        'lib/screens/home/monthly_earnings_detail_screen.dart',
        'lib/screens/home/portfolio_value_detail_screen.dart',
        'lib/screens/reports/company_dashboard_screen.dart',
        'lib/models/audit_log_model.dart',
        'lib/models/historical_project_model.dart',
        'lib/repositories/audit_log_repository.dart',
        'lib/repositories/client_repository.dart',
        'lib/state/audit_log_provider.dart',
        'lib/state/client_provider.dart',
        'lib/state/estimator_provider.dart',
        'integration_test/app_test.dart',
      ];
      for (final path in purgedPaths) {
        expect(
          File(path).existsSync(),
          isFalse,
          reason: 'Legacy dead file should stay deleted: $path',
        );
      }
    });
  });
}
