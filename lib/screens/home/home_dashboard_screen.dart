import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../core/constants/app_colors.dart';
import '../../core/routing/route_paths.dart';
import '../../core/utils/currency_formatter.dart';
import '../../core/widgets/erp_ui_widgets.dart';
import '../../models/expense_model.dart';
import '../../models/notification_model.dart';
import '../../models/project_model.dart';
import '../../models/task_model.dart';
import '../../models/user_role.dart';
import '../../state/auth_provider.dart';
import '../../state/company_config_provider.dart';
import '../../state/executive_dashboard_provider.dart';
import '../../state/expense_provider.dart';
import '../../state/notification_provider.dart';
import '../../state/project_provider.dart';
import '../../state/task_provider.dart';
import '../../state/user_management_provider.dart';

/// Role-aware Home Dashboard strictly matching `01-home-hr/slide-6.jpg` and
/// `01-home-hr/slide-8.jpg`:
/// - Admin / Finance Manager / PM: 6 headline KPIs, Morning Daily Management
///   Summary, Attendance Split, Cross-Module Operational Alerts, Recent Projects
///   & Pending Approvals.
/// - Employee: Welcome + Attendance Check-In card, Personal KPIs, Quick Actions
///   grid, My Tasks & Deadlines, My Assigned Projects, Announcements preview.
class HomeDashboardScreen extends ConsumerStatefulWidget {
  const HomeDashboardScreen({super.key});

  @override
  ConsumerState<HomeDashboardScreen> createState() =>
      _HomeDashboardScreenState();
}

class _HomeDashboardScreenState extends ConsumerState<HomeDashboardScreen> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      ref.read(projectProvider.notifier).fetchProjects(force: true);
      ref.read(expenseProvider.notifier).fetchExpenses(force: true);
      ref.read(taskProvider.notifier).fetchTasks();
      final role = ref.read(authProvider).currentUser?.role;
      if (role != null && role != UserRole.projectMember) {
        ref.read(executiveDashboardProvider.notifier).fetchDashboard();
      }
    });
  }

  Future<void> _refresh() async {
    final role = ref.read(authProvider).currentUser?.role;
    await Future.wait([
      ref.read(projectProvider.notifier).fetchProjects(force: true),
      ref.read(expenseProvider.notifier).fetchExpenses(force: true),
      if (role != null && role != UserRole.projectMember)
        ref.read(executiveDashboardProvider.notifier).fetchDashboard(),
    ]);
  }

  @override
  Widget build(BuildContext context) {
    final user = ref.watch(authProvider.select((s) => s.currentUser));
    final role = user?.role ?? UserRole.projectMember;
    final isEmp = role == UserRole.projectMember;
    final isFinanceView = !role.isAdmin && role.isFinanceStaff;
    final config = ref.watch(companyConfigProvider);
    final projects = ref.watch(projectProvider);
    final expenses = ref.watch(expenseProvider);
    final users = ref.watch(userManagementProvider);
    final tasks = ref.watch(taskProvider);
    final notifications = ref.watch(notificationProvider);
    final execState = ref.watch(executiveDashboardProvider);
    final exec = execState.data;

    final visibleProjects =
        user == null
            ? projects
            : (role.canViewAllProjects
                ? projects
                : projects.where((p) => p.hasMember(user.id)).toList());

    final myTasks =
        user == null
            ? tasks
            : tasks
                .where(
                  (t) => t.isAssignedTo(user.id),
                )
                .toList();

    final pendingExpenses =
        expenses.where((e) => e.status == ExpenseStatus.pending).toList();
    final myPendingExpenses =
        user == null
            ? 0
            : pendingExpenses.where((e) => e.employeeId == user.id).length;

    final unreadNotifs =
        notifications.where((n) {
          if (n.isRead) return false;
          if (user != null && n.userId.isNotEmpty) return n.userId == user.id;
          return role.isAdminOrFinance;
        }).length;

    final now = DateTime.now();
    final monthlyExpenseFallback = expenses
        .where(
          (e) =>
              e.status == ExpenseStatus.approved &&
              e.date.year == now.year &&
              e.date.month == now.month,
        )
        .fold<double>(0.0, (s, e) => s + e.amount);

    return Scaffold(
      backgroundColor: AppColors.getBackground(context),
      appBar: ErpTopAppBar(
        title: 'Geospatial Works',
        subtitle:
            isEmp
                ? 'Employee Dashboard'
                : (isFinanceView
                    ? 'Finance & Accounts Dashboard'
                    : (role.isAdmin
                        ? 'Executive Dashboard'
                        : 'Project Manager Dashboard')),
        onMenuTap: () => Scaffold.maybeOf(context)?.openDrawer(),
        onSearchTap: () => _openGlobalSearch(context, role),
      ),
      body: RefreshIndicator(
        onRefresh: _refresh,
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.fromLTRB(16, 14, 16, 28),
          children:
              isEmp
                  ? _buildEmployeeView(
                    context,
                    userName: user?.name ?? 'Employee',
                    designation: user?.designation ?? '',
                    employeeCode: user?.employeeCode ?? '',
                    assignedProjectsCount: visibleProjects.length,
                    openTasksCount:
                        myTasks
                            .where(
                              (t) => t.status.name.toLowerCase() != 'completed',
                            )
                            .length,
                    myPendingExpenses: myPendingExpenses,
                    unreadNotifs: unreadNotifs,
                    myProjects: visibleProjects,
                    myTasks: myTasks,
                    notifications: notifications,
                  )
                  : (isFinanceView
                      ? _buildFinanceView(
                        context,
                        role: role,
                        userName: user?.name ?? 'Finance Manager',
                        currency: config.currencyCode,
                        activeProjects:
                            exec.isLoadedFromServer
                                ? exec.activeProjects
                                : visibleProjects
                                    .where(
                                      (p) => p.status == ProjectStatus.ongoing,
                                    )
                                    .length,
                        outstandingReceivables: exec.outstandingReceivables,
                        monthlyExpenses:
                            exec.isLoadedFromServer
                                ? exec.monthlyExpenses
                                : monthlyExpenseFallback,
                        pendingApprovals:
                            exec.isLoadedFromServer
                                ? exec.pendingApprovals
                                : pendingExpenses.length,
                        cashBankBalance: exec.cashBankBalance,
                        alerts: exec.alerts,
                        pendingExpenses: pendingExpenses,
                      )
                      : _buildAdminView(
                        context,
                        role: role,
                        currency: config.currencyCode,
                        totalEmployees:
                            exec.isLoadedFromServer
                                ? exec.totalEmployees
                                : users.length,
                        presentToday: exec.presentToday,
                        activeProjects:
                            exec.isLoadedFromServer
                                ? exec.activeProjects
                                : visibleProjects
                                    .where(
                                      (p) => p.status == ProjectStatus.ongoing,
                                    )
                                    .length,
                        outstandingReceivables: exec.outstandingReceivables,
                        monthlyExpenses:
                            exec.isLoadedFromServer
                                ? exec.monthlyExpenses
                                : monthlyExpenseFallback,
                        pendingApprovals:
                            exec.isLoadedFromServer
                                ? exec.pendingApprovals
                                : pendingExpenses.length,
                        cashBankBalance: exec.cashBankBalance,
                        dailySummary: exec.dailySummary,
                        attendanceSplit: exec.attendanceSplit,
                        alerts: exec.alerts,
                        projects: visibleProjects,
                        pendingExpenses: pendingExpenses,
                      )),
        ),
      ),
    );
  }

  List<Widget> _buildAdminView(
    BuildContext context, {
    required UserRole role,
    required String currency,
    required int totalEmployees,
    required int presentToday,
    required int activeProjects,
    required double outstandingReceivables,
    required double monthlyExpenses,
    required int pendingApprovals,
    required double cashBankBalance,
    required Map<String, dynamic> dailySummary,
    required Map<String, int> attendanceSplit,
    required Map<String, int> alerts,
    required List<ProjectModel> projects,
    required List<ExpenseModel> pendingExpenses,
  }) {
    return [
      // 6 Headline Executive KPIs (01-home-hr/slide-8.jpg)
      ErpKpiGrid(
        cards: [
          ErpKpiCard(
            label: 'Total Employees',
            value: '$totalEmployees',
            subtitle:
                presentToday > 0 ? '$presentToday present today' : null,
            icon: Icons.people_outline_rounded,
            onTap: () => context.push(RoutePaths.userManagement),
          ),
          ErpKpiCard(
            label: 'Active Projects',
            value: '$activeProjects',
            icon: Icons.folder_outlined,
            accentColor: AppColors.statusInfoText,
            iconBgColor: AppColors.statusInfoBg,
            onTap: () => context.push(RoutePaths.projects),
          ),
          ErpKpiCard(
            label: 'Outstanding Receivables',
            value: CurrencyFormatter.format(
              outstandingReceivables,
              currency: currency,
              compact: true,
            ),
            icon: Icons.receipt_outlined,
            accentColor: AppColors.statusPendingText,
            iconBgColor: AppColors.statusPendingBg,
            onTap:
                role.canAccessCrm ? () => context.push(RoutePaths.crm) : null,
          ),
          ErpKpiCard(
            label: 'Monthly Expenses',
            value: CurrencyFormatter.format(
              monthlyExpenses,
              currency: currency,
              compact: true,
            ),
            icon: Icons.trending_down_rounded,
            accentColor: AppColors.statusRejectedText,
            iconBgColor: AppColors.statusRejectedBg,
            onTap: () => context.push(RoutePaths.officeExpenses),
          ),
          ErpKpiCard(
            label: 'Pending Approvals',
            value: '$pendingApprovals',
            icon: Icons.fact_check_outlined,
            accentColor: AppColors.primary,
            onTap: () => context.push(RoutePaths.approvalsQueue),
          ),
          ErpKpiCard(
            label: 'Cash & Bank Balance',
            value: CurrencyFormatter.format(
              cashBankBalance,
              currency: currency,
              compact: true,
            ),
            icon: Icons.account_balance_outlined,
            accentColor: AppColors.statusApprovedText,
            iconBgColor: AppColors.statusApprovedBg,
            onTap: () => context.push(RoutePaths.banking),
          ),
        ],
      ),
      const SizedBox(height: 14),

      // Morning Daily Management Summary (01-home-hr/H1-H4)
      ErpSectionCard(
        title: 'Daily Management Summary',
        subtitle:
            (dailySummary['date'] ?? 'Automated morning digest').toString(),
        icon: Icons.wb_sunny_outlined,
        child:
            dailySummary.isEmpty
                ? Text(
                  'Summary populates live from GET /api/v1/erp/executive-dashboard once the backend is connected.',
                  style: TextStyle(
                    fontSize: 12.5,
                    color: AppColors.getTextMuted(context),
                  ),
                )
                : Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    if (dailySummary['headline'] != null)
                      Text(
                        dailySummary['headline'].toString(),
                        style: const TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 8,
                      runSpacing: 6,
                      children: [
                        if (dailySummary['attendanceExceptions'] != null)
                          ErpStatusChip(
                            label:
                                'Attendance Exceptions: ${dailySummary['attendanceExceptions']}',
                            tone: ErpStatusTone.pending,
                          ),
                        if (dailySummary['overdueTasks'] != null)
                          ErpStatusChip(
                            label:
                                'Overdue Tasks: ${dailySummary['overdueTasks']}',
                            tone: ErpStatusTone.rejected,
                          ),
                        if (dailySummary['pendingApprovalsOver48h'] != null)
                          ErpStatusChip(
                            label:
                                'Approvals >48h: ${dailySummary['pendingApprovalsOver48h']}',
                            tone: ErpStatusTone.info,
                          ),
                      ],
                    ),
                  ],
                ),
      ),
      const SizedBox(height: 14),

      // Workforce & Attendance Split
      ErpSectionCard(
        title: 'Workforce & Attendance',
        icon: Icons.how_to_reg_rounded,
        trailing: TextButton(
          onPressed: () => context.push(RoutePaths.attendanceDashboard),
          child: const Text('View All'),
        ),
        child: Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            ErpStatusChip(
              label: 'Office: ${attendanceSplit['office'] ?? 0}',
              tone: ErpStatusTone.approved,
            ),
            ErpStatusChip(
              label: 'Project Site: ${attendanceSplit['projectSite'] ?? 0}',
              tone: ErpStatusTone.info,
            ),
            ErpStatusChip(
              label: 'Leave: ${attendanceSplit['leave'] ?? 0}',
              tone: ErpStatusTone.pending,
            ),
            ErpStatusChip(
              label: 'Absent: ${attendanceSplit['absent'] ?? 0}',
              tone: ErpStatusTone.rejected,
            ),
          ],
        ),
      ),
      const SizedBox(height: 14),

      // Cross-Module Alerts (strictly RBAC filtered)
      ErpSectionCard(
        title: 'Operational Alerts',
        icon: Icons.notifications_active_outlined,
        child: Column(
          children: [
            if (role.canAccessCrm)
              _alertRow(
                context,
                'Overdue Client Payments',
                alerts['overdueInvoices'] ?? 0,
                RoutePaths.crm,
              ),
            if (role.canAccessCrm)
              _alertRow(
                context,
                'Contracts Nearing Expiry',
                alerts['expiringContracts'] ?? 0,
                RoutePaths.crm,
              ),
            if (role.canAccessVatTax)
              _alertRow(
                context,
                'VAT & Tax Deadlines',
                alerts['vatDeadlines'] ?? 0,
                RoutePaths.vatTax,
              ),
            _alertRow(
              context,
              'Equipment Maintenance Due',
              alerts['equipmentMaintenanceDue'] ?? 0,
              RoutePaths.equipment,
            ),
            _alertRow(
              context,
              'Low Stock Inventory Alerts',
              alerts['lowStockItems'] ?? 0,
              RoutePaths.procurement,
            ),
          ],
        ),
      ),
      const SizedBox(height: 14),

      // Recent Projects
      ErpSectionCard(
        title: 'Active Projects (${projects.length})',
        icon: Icons.folder_outlined,
        trailing: TextButton(
          onPressed: () => context.push(RoutePaths.projects),
          child: const Text('View All'),
        ),
        child:
            projects.isEmpty
                ? const Text('No projects loaded yet.')
                : Column(
                  children:
                      projects.take(5).map((p) {
                        return ListTile(
                          contentPadding: EdgeInsets.zero,
                          dense: true,
                          title: Text(
                            p.name,
                            style: const TextStyle(
                              fontWeight: FontWeight.w700,
                              fontSize: 13,
                            ),
                          ),
                          subtitle: Text(
                            '${p.projectId} • Progress ${p.progressPercentage.toStringAsFixed(0)}%',
                          ),
                          trailing: ErpStatusChip(label: p.status.name),
                          onTap:
                              () => context.push(
                                RoutePaths.projectDetail(p.id),
                              ),
                        );
                      }).toList(),
                ),
      ),
      const SizedBox(height: 14),

      // Pending Approvals Preview
      ErpSectionCard(
        title: 'Pending Approvals (${pendingExpenses.length})',
        icon: Icons.fact_check_outlined,
        trailing: TextButton(
          onPressed: () => context.push(RoutePaths.approvalsQueue),
          child: const Text('View All'),
        ),
        child:
            pendingExpenses.isEmpty
                ? const Text('No pending expense approvals right now.')
                : Column(
                  children:
                      pendingExpenses.take(4).map((e) {
                        return ListTile(
                          contentPadding: EdgeInsets.zero,
                          dense: true,
                          title: Text(e.note.isNotEmpty ? e.note : e.categoryName),
                          subtitle: Text(e.categoryName),
                          trailing: Text(
                            CurrencyFormatter.format(
                              e.amount,
                              currency: currency,
                            ),
                            style: const TextStyle(
                              fontWeight: FontWeight.w700,
                              fontSize: 12.5,
                            ),
                          ),
                          onTap:
                              () =>
                                  context.push(RoutePaths.expenseDetail(e.id)),
                        );
                      }).toList(),
                ),
      ),
    ];
  }

  List<Widget> _buildEmployeeView(
    BuildContext context, {
    required String userName,
    required String designation,
    required String employeeCode,
    required int assignedProjectsCount,
    required int openTasksCount,
    required int myPendingExpenses,
    required int unreadNotifs,
    required List<ProjectModel> myProjects,
    required List<TaskModel> myTasks,
    required List<NotificationModel> notifications,
  }) {
    return [
      // Welcome & Attendance Quick Card (01-home-hr/slide-6.jpg)
      Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          gradient: AppColors.heroGradient,
          borderRadius: BorderRadius.circular(18),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Welcome, $userName',
              style: const TextStyle(
                color: Colors.white,
                fontSize: 18,
                fontWeight: FontWeight.w800,
              ),
            ),
            const SizedBox(height: 3),
            Text(
              [
                if (designation.isNotEmpty) designation,
                if (employeeCode.isNotEmpty) employeeCode,
              ].join(' • '),
              style: const TextStyle(color: Color(0xFFEDE9FE), fontSize: 12.5),
            ),
            const SizedBox(height: 12),
            ElevatedButton.icon(
              style: ElevatedButton.styleFrom(
                backgroundColor: Colors.white,
                foregroundColor: AppColors.primary,
              ),
              onPressed: () => context.push(RoutePaths.myAttendance),
              icon: const Icon(Icons.fingerprint_rounded, size: 18),
              label: const Text('Attendance Check-In / Out'),
            ),
          ],
        ),
      ),
      const SizedBox(height: 14),

      ErpKpiGrid(
        cards: [
          ErpKpiCard(
            label: 'Assigned Projects',
            value: '$assignedProjectsCount',
            icon: Icons.folder_outlined,
            onTap: () => context.push(RoutePaths.projects),
          ),
          ErpKpiCard(
            label: 'Open Tasks',
            value: '$openTasksCount',
            icon: Icons.task_alt_rounded,
            accentColor: AppColors.statusInfoText,
            iconBgColor: AppColors.statusInfoBg,
            onTap: () => context.push(RoutePaths.tasks),
          ),
          ErpKpiCard(
            label: 'Pending Expenses',
            value: '$myPendingExpenses',
            icon: Icons.receipt_long_outlined,
            accentColor: AppColors.statusPendingText,
            iconBgColor: AppColors.statusPendingBg,
            onTap: () => context.push(RoutePaths.myExpenses),
          ),
          ErpKpiCard(
            label: 'Unread Alerts',
            value: '$unreadNotifs',
            icon: Icons.notifications_none_rounded,
            accentColor: AppColors.statusApprovedText,
            iconBgColor: AppColors.statusApprovedBg,
            onTap: () => context.push(RoutePaths.notifications),
          ),
        ],
      ),
      const SizedBox(height: 14),

      // Quick Actions Grid (01-home-hr/slide-6.jpg)
      ErpSectionCard(
        title: 'Quick Actions',
        icon: Icons.bolt_rounded,
        child: GridView.count(
          crossAxisCount: 3,
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          crossAxisSpacing: 8,
          mainAxisSpacing: 8,
          childAspectRatio: 1.12,
          children: [
            _quickTile(
              context,
              'Attendance',
              Icons.how_to_reg_rounded,
              RoutePaths.myAttendance,
            ),
            _quickTile(
              context,
              'Apply Leave',
              Icons.event_available_rounded,
              RoutePaths.applyLeave,
            ),
            _quickTile(
              context,
              'Submit Expense',
              Icons.receipt_long_outlined,
              RoutePaths.submitExpense,
            ),
            _quickTile(
              context,
              'Timesheet',
              Icons.schedule_rounded,
              RoutePaths.timesheets,
            ),
            _quickTile(
              context,
              'Payslip',
              Icons.payments_outlined,
              RoutePaths.mySalary,
            ),
            _quickTile(
              context,
              'Advances',
              Icons.request_quote_outlined,
              RoutePaths.advances,
            ),
          ],
        ),
      ),
      const SizedBox(height: 14),

      ErpSectionCard(
        title: 'My Tasks & Deadlines',
        icon: Icons.task_alt_rounded,
        trailing: TextButton(
          onPressed: () => context.push(RoutePaths.tasks),
          child: const Text('View All'),
        ),
        child:
            myTasks.isEmpty
                ? const Text('No tasks assigned yet.')
                : Column(
                  children:
                      myTasks.take(5).map((t) {
                        return ListTile(
                          contentPadding: EdgeInsets.zero,
                          dense: true,
                          title: Text(t.title),
                          subtitle: Text(
                            'Status: ${t.status.displayName} • Priority: ${t.priority}',
                          ),
                          onTap: () => context.push('/tasks/${t.id}'),
                        );
                      }).toList(),
                ),
      ),
      const SizedBox(height: 14),

      ErpSectionCard(
        title: 'My Assigned Projects (${myProjects.length})',
        icon: Icons.folder_outlined,
        trailing: TextButton(
          onPressed: () => context.push(RoutePaths.projects),
          child: const Text('View All'),
        ),
        child:
            myProjects.isEmpty
                ? const Text('No projects assigned yet.')
                : Column(
                  children:
                      myProjects.take(4).map((p) {
                        return ListTile(
                          contentPadding: EdgeInsets.zero,
                          dense: true,
                          title: Text(
                            p.name,
                            style: const TextStyle(
                              fontWeight: FontWeight.w700,
                              fontSize: 13,
                            ),
                          ),
                          subtitle: Text(
                            '${p.projectId} • Progress ${p.progressPercentage.toStringAsFixed(0)}%',
                          ),
                          trailing: ErpStatusChip(label: p.status.displayName),
                          onTap:
                              () => context.push(
                                RoutePaths.projectDetail(p.id),
                              ),
                        );
                      }).toList(),
                ),
      ),
      const SizedBox(height: 14),

      ErpSectionCard(
        title: 'Recent Notifications & Announcements',
        icon: Icons.campaign_outlined,
        trailing: TextButton(
          onPressed: () => context.push(RoutePaths.notifications),
          child: const Text('View All'),
        ),
        child:
            notifications.isEmpty
                ? const Text('No recent notifications.')
                : Column(
                  children:
                      notifications.take(4).map((n) {
                        return ListTile(
                          contentPadding: EdgeInsets.zero,
                          dense: true,
                          title: Text(n.title),
                          subtitle: Text(n.message),
                          onTap:
                              () => context.push(RoutePaths.notifications),
                        );
                      }).toList(),
                ),
      ),
    ];
  }

  List<Widget> _buildFinanceView(
    BuildContext context, {
    required UserRole role,
    required String userName,
    required String currency,
    required int activeProjects,
    required double outstandingReceivables,
    required double monthlyExpenses,
    required int pendingApprovals,
    required double cashBankBalance,
    required Map<String, int> alerts,
    required List<ExpenseModel> pendingExpenses,
  }) {
    return [
      Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          gradient: const LinearGradient(
            colors: [Color(0xFF0F766E), Color(0xFF5B21B6)],
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
          ),
          borderRadius: BorderRadius.circular(18),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Finance & Accounts Control Center',
              style: TextStyle(
                color: Colors.white,
                fontSize: 17,
                fontWeight: FontWeight.w800,
              ),
            ),
            const SizedBox(height: 3),
            Text(
              '$userName • ${role.displayName} • $currency / Asia/Dhaka',
              style: const TextStyle(color: Color(0xFFCCFBF1), fontSize: 12),
            ),
          ],
        ),
      ),
      const SizedBox(height: 14),
      ErpKpiGrid(
        cards: [
          ErpKpiCard(
            label: 'Cash & Bank Balance',
            value: CurrencyFormatter.format(
              cashBankBalance,
              currency: currency,
              compact: true,
            ),
            icon: Icons.account_balance_outlined,
            accentColor: AppColors.statusApprovedText,
            iconBgColor: AppColors.statusApprovedBg,
            onTap: () => context.push(RoutePaths.banking),
          ),
          ErpKpiCard(
            label: 'Monthly Expenses',
            value: CurrencyFormatter.format(
              monthlyExpenses,
              currency: currency,
              compact: true,
            ),
            icon: Icons.trending_down_rounded,
            accentColor: AppColors.statusRejectedText,
            iconBgColor: AppColors.statusRejectedBg,
            onTap: () => context.push(RoutePaths.officeExpenses),
          ),
          ErpKpiCard(
            label: 'Pending Approvals',
            value: '$pendingApprovals',
            icon: Icons.fact_check_outlined,
            accentColor: AppColors.primary,
            onTap: () => context.push(RoutePaths.approvalsQueue),
          ),
          ErpKpiCard(
            label: 'Outstanding Receivables',
            value: CurrencyFormatter.format(
              outstandingReceivables,
              currency: currency,
              compact: true,
            ),
            subtitle: 'Read-only (CRM is Admin-only)',
            icon: Icons.receipt_outlined,
            accentColor: AppColors.statusPendingText,
            iconBgColor: AppColors.statusPendingBg,
          ),
          ErpKpiCard(
            label: 'Active Projects',
            value: '$activeProjects',
            icon: Icons.folder_outlined,
            accentColor: AppColors.statusInfoText,
            iconBgColor: AppColors.statusInfoBg,
            onTap: () => context.push(RoutePaths.projects),
          ),
          if (role.canAccessProfitability)
            ErpKpiCard(
              label: 'Profitability',
              value: 'Open',
              subtitle: 'VAT-safe margin analysis',
              icon: Icons.analytics_outlined,
              onTap: () => context.push(RoutePaths.projectProfitability),
            ),
        ],
      ),
      const SizedBox(height: 14),
      ErpSectionCard(
        title: 'Finance Modules',
        icon: Icons.account_balance_wallet_outlined,
        child: GridView.count(
          crossAxisCount: 3,
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          crossAxisSpacing: 8,
          mainAxisSpacing: 8,
          childAspectRatio: 1.05,
          children: [
            _quickTile(
              context,
              'Office Expenses',
              Icons.receipt_long_outlined,
              RoutePaths.officeExpenses,
            ),
            if (role.canAccessVatTax)
              _quickTile(
                context,
                'VAT & Tax',
                Icons.balance_outlined,
                RoutePaths.vatTax,
              ),
            _quickTile(
              context,
              'Banking',
              Icons.account_balance_outlined,
              RoutePaths.banking,
            ),
            _quickTile(
              context,
              'Financial Summary',
              Icons.summarize_outlined,
              RoutePaths.financeSummary,
            ),
            if (role.canAccessProfitability)
              _quickTile(
                context,
                'Profitability',
                Icons.trending_up_rounded,
                RoutePaths.projectProfitability,
              ),
            _quickTile(
              context,
              'Approvals',
              Icons.fact_check_outlined,
              RoutePaths.approvalsQueue,
            ),
          ],
        ),
      ),
      const SizedBox(height: 14),
      ErpSectionCard(
        title: 'Finance & Tax Alerts',
        icon: Icons.notifications_active_outlined,
        child: Column(
          children: [
            if (role.canAccessVatTax)
              _alertRow(
                context,
                'VAT & Tax Deadlines',
                alerts['vatDeadlines'] ?? 0,
                RoutePaths.vatTax,
              ),
            _alertRow(
              context,
              'Pending Expense Approvals',
              pendingExpenses.length,
              RoutePaths.approvalsQueue,
            ),
            _alertRow(
              context,
              'Low Stock Inventory Alerts',
              alerts['lowStockItems'] ?? 0,
              RoutePaths.procurement,
            ),
          ],
        ),
      ),
      const SizedBox(height: 14),
      ErpSectionCard(
        title: 'Pending Expense Approvals (${pendingExpenses.length})',
        icon: Icons.fact_check_outlined,
        trailing: TextButton(
          onPressed: () => context.push(RoutePaths.approvalsQueue),
          child: const Text('View All'),
        ),
        child:
            pendingExpenses.isEmpty
                ? const Text('No pending expense approvals right now.')
                : Column(
                  children:
                      pendingExpenses.take(4).map((e) {
                        return ListTile(
                          contentPadding: EdgeInsets.zero,
                          dense: true,
                          title: Text(
                            e.note.isNotEmpty ? e.note : e.categoryName,
                          ),
                          subtitle: Text('${e.employeeName} • ${e.categoryName}'),
                          trailing: Text(
                            CurrencyFormatter.format(
                              e.amount,
                              currency: currency,
                            ),
                            style: const TextStyle(
                              fontWeight: FontWeight.w700,
                              fontSize: 12.5,
                            ),
                          ),
                          onTap:
                              () =>
                                  context.push(RoutePaths.expenseDetail(e.id)),
                        );
                      }).toList(),
                ),
      ),
    ];
  }

  Widget _quickTile(
    BuildContext context,
    String label,
    IconData icon,
    String route,
  ) {
    return Material(
      color: AppColors.selectedRow,
      borderRadius: BorderRadius.circular(12),
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: () => context.push(route),
        child: Container(
          padding: const EdgeInsets.all(6),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: AppColors.getBorder(context)),
          ),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(icon, color: AppColors.primary, size: 22),
              const SizedBox(height: 5),
              Text(
                label,
                textAlign: TextAlign.center,
                softWrap: true,
                style: TextStyle(
                  fontSize: 10.5,
                  fontWeight: FontWeight.w700,
                  color: AppColors.getTextPrimary(context),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _alertRow(
    BuildContext context,
    String label,
    int count,
    String route,
  ) {
    return ListTile(
      contentPadding: EdgeInsets.zero,
      dense: true,
      title: Text(
        label,
        style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
      ),
      trailing: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          ErpStatusChip(
            label: '$count',
            tone: count > 0 ? ErpStatusTone.pending : ErpStatusTone.approved,
          ),
          const SizedBox(width: 4),
          const Icon(Icons.chevron_right_rounded, size: 18),
        ],
      ),
      onTap: () => context.push(route),
    );
  }

  void _openGlobalSearch(BuildContext context, UserRole role) {
    final searchCtrl = TextEditingController();
    final users = ref.read(userManagementProvider);
    final projects = ref.read(projectProvider);
    final expenses = ref.read(expenseProvider);

    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppColors.getSurface(context),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) {
        return StatefulBuilder(
          builder: (ctx, setModalState) {
            final q = searchCtrl.text.trim().toLowerCase();
            final matchedProjects =
                q.isEmpty
                    ? projects.take(3).toList()
                    : projects
                        .where((p) => p.name.toLowerCase().contains(q))
                        .take(5)
                        .toList();
            final matchedUsers =
                role == UserRole.projectMember
                    ? const []
                    : (q.isEmpty
                        ? users.take(3).toList()
                        : users
                            .where((u) => u.name.toLowerCase().contains(q))
                            .take(5)
                            .toList());
            final matchedExpenses =
                q.isEmpty
                    ? expenses.take(3).toList()
                    : expenses
                        .where(
                          (e) =>
                              e.note.toLowerCase().contains(q) ||
                              e.categoryName.toLowerCase().contains(q),
                        )
                        .take(5)
                        .toList();

            return Padding(
              padding: EdgeInsets.fromLTRB(
                16,
                14,
                16,
                MediaQuery.viewInsetsOf(ctx).bottom + 20,
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  TextField(
                    controller: searchCtrl,
                    autofocus: true,
                    decoration: const InputDecoration(
                      hintText: 'Search projects, employees, expenses...',
                      prefixIcon: Icon(Icons.search_rounded),
                    ),
                    onChanged: (_) => setModalState(() {}),
                  ),
                  const SizedBox(height: 12),
                  Flexible(
                    child: ListView(
                      shrinkWrap: true,
                      children: [
                        ...matchedProjects.map(
                          (p) => ListTile(
                            dense: true,
                            leading: const Icon(Icons.folder_outlined),
                            title: Text(p.name),
                            subtitle: const Text('Project'),
                            onTap: () {
                              Navigator.of(ctx).pop();
                              context.push(RoutePaths.projectDetail(p.id));
                            },
                          ),
                        ),
                        ...matchedUsers.map(
                          (u) => ListTile(
                            dense: true,
                            leading: const Icon(Icons.person_outline_rounded),
                            title: Text(u.name),
                            subtitle: Text(u.department),
                            onTap: () {
                              Navigator.of(ctx).pop();
                              context.push(RoutePaths.employeeDetailPath(u.id));
                            },
                          ),
                        ),
                        ...matchedExpenses.map(
                          (e) => ListTile(
                            dense: true,
                            leading: const Icon(Icons.receipt_long_outlined),
                            title: Text(e.note.isNotEmpty ? e.note : e.categoryName),
                            subtitle: Text(e.categoryName),
                            onTap: () {
                              Navigator.of(ctx).pop();
                              context.push(RoutePaths.expenseDetail(e.id));
                            },
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            );
          },
        );
      },
    );
  }
}
