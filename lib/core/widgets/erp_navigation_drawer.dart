import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../models/user_model.dart';
import '../../models/user_role.dart';
import '../../state/auth_provider.dart';
import '../constants/app_colors.dart';
import '../routing/route_paths.dart';
import 'app_avatar.dart';
import 'role_badge.dart';

/// Strict 10-parent expandable mobile navigation drawer per 00-layout L2, L4, L5, L6.
/// Strictly omits:
/// - CRM (Clients & Billing) for non-Admin roles (L5)
/// - VAT & Tax for Employee / unauthorized roles (L6, 04-finance/slide-16)
/// - Master Documents Repository for non-Admin roles (02-project/slide-18)
/// - Expenditure & Profitability for non-Admin/Finance-Manager roles (P40-P43)
class ErpNavigationDrawer extends ConsumerWidget {
  final String currentRoute;

  const ErpNavigationDrawer({super.key, this.currentRoute = ''});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final user = ref.watch(authProvider.select((s) => s.currentUser));
    final role = user?.role ?? UserRole.projectMember;
    final isDark = AppColors.isDark(context);

    final sections = _buildSections(role, user);

    return Drawer(
      backgroundColor: AppColors.getSurface(context),
      width: (MediaQuery.sizeOf(context).width * 0.84).clamp(270.0, 340.0),
      child: SafeArea(
        child: Column(
          children: [
            // Brand + User header
            Container(
              width: double.infinity,
              padding: const EdgeInsets.fromLTRB(16, 16, 12, 14),
              decoration: BoxDecoration(
                color: isDark ? AppColors.darkSurfaceSubtle : AppColors.activePill,
                border: Border(
                  bottom: BorderSide(color: AppColors.getBorder(context)),
                ),
              ),
              child: Row(
                children: [
                  AppAvatar(
                    imageUrl: user?.avatarUrl,
                    name: user?.name ?? 'GW',
                    size: 44,
                    showBorder: true,
                    borderColor: AppColors.primary,
                    onTap: () {
                      Navigator.of(context).pop();
                      context.push(RoutePaths.profile);
                    },
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          user?.name ?? 'Geospatial Works',
                          softWrap: true,
                          style: TextStyle(
                            fontSize: 14.5,
                            fontWeight: FontWeight.w800,
                            color: AppColors.getTextPrimary(context),
                          ),
                        ),
                        if (user?.employeeCode != null &&
                            user!.employeeCode!.isNotEmpty)
                          Text(
                            user.employeeCode!,
                            style: TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w600,
                              color: AppColors.getPrimary(context),
                            ),
                          ),
                        const SizedBox(height: 4),
                        RoleBadge(role: role, compact: true),
                      ],
                    ),
                  ),
                  IconButton(
                    tooltip: 'Close menu',
                    onPressed: () => Navigator.of(context).pop(),
                    icon: const Icon(Icons.close_rounded, size: 20),
                  ),
                ],
              ),
            ),

            // 10-Parent canonical hierarchy
            Expanded(
              child: ListView(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                children:
                    sections.map((section) {
                      if (section.children.isEmpty && section.route != null) {
                        final selected = currentRoute == section.route;
                        return _DirectTile(
                          section: section,
                          selected: selected,
                          onTap: () => _navigate(context, section.route!),
                        );
                      }
                      final hasActiveChild = section.children.any(
                        (c) => c.route == currentRoute,
                      );
                      return _ExpandableSection(
                        section: section,
                        currentRoute: currentRoute,
                        initiallyExpanded: hasActiveChild,
                        onNavigate: (route) => _navigate(context, route),
                      );
                    }).toList(),
              ),
            ),

            // Logout footer
            Container(
              padding: const EdgeInsets.fromLTRB(12, 8, 12, 10),
              decoration: BoxDecoration(
                border: Border(
                  top: BorderSide(color: AppColors.getBorder(context)),
                ),
              ),
              child: ListTile(
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
                dense: true,
                leading: const Icon(
                  Icons.logout_rounded,
                  color: AppColors.crimson,
                  size: 20,
                ),
                title: const Text(
                  'Logout',
                  style: TextStyle(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w700,
                    color: AppColors.crimson,
                  ),
                ),
                onTap: () async {
                  Navigator.of(context).pop();
                  await ref.read(authProvider.notifier).logout();
                  if (context.mounted) {
                    context.go(RoutePaths.login);
                  }
                },
              ),
            ),
          ],
        ),
      ),
    );
  }

  void _navigate(BuildContext context, String route) {
    Navigator.of(context).pop();
    if (route == RoutePaths.home) {
      context.go(RoutePaths.home);
    } else if (route != currentRoute) {
      context.push(route);
    }
  }

  List<_DrawerSection> _buildSections(UserRole role, UserModel? user) {
    final isEmp = role == UserRole.projectMember;
    final canCrm =
        role.canAccessCrm ||
        (user?.hasCustomPermission('crm.view', fallback: false) ?? false);
    final canVat =
        role.canAccessVatTax ||
        (user?.hasCustomPermission('vat_tax.view', fallback: false) ?? false);
    final canDocsRepo =
        role.canAccessProjectDocumentsRepo ||
        (user?.hasCustomPermission('project_documents.admin', fallback: false) ??
            false);
    final canProfit =
        role.canAccessProfitability ||
        (user?.hasCustomPermission('profitability.view', fallback: false) ??
            false);

    return [
      // 1. Dashboard
      const _DrawerSection(
        title: 'Dashboard',
        icon: Icons.dashboard_outlined,
        route: RoutePaths.home,
      ),

      // 2. HR & Employees (MY HR for employee per L2)
      _DrawerSection(
        title: isEmp ? 'MY HR' : 'HR & Employees',
        icon: Icons.people_outline_rounded,
        children: [
          _DrawerChild(
            title:
                role.canManageUsers
                    ? 'Employees'
                    : 'My Profile',
            route:
                role.canManageUsers
                    ? RoutePaths.userManagement
                    : (user != null
                        ? RoutePaths.employeeDetailPath(user.id)
                        : RoutePaths.profile),
          ),
          _DrawerChild(
            title: isEmp ? 'My Department' : 'Departments',
            route: RoutePaths.departments,
          ),
          _DrawerChild(
            title: isEmp ? 'My Attendance' : 'Attendance',
            route:
                isEmp
                    ? RoutePaths.myAttendance
                    : RoutePaths.attendanceDashboard,
          ),
          _DrawerChild(
            title: isEmp ? 'Leave Requests' : 'Leave Management',
            route: RoutePaths.leaves,
          ),
          _DrawerChild(
            title: isEmp ? 'My Payroll' : 'Payroll & Benefits',
            route: isEmp ? RoutePaths.mySalary : RoutePaths.salaryDashboard,
          ),
          _DrawerChild(
            title: isEmp ? 'My Salary Allocation' : 'Salary Allocation',
            route: RoutePaths.salaryAllocation,
          ),
          _DrawerChild(
            title: isEmp ? 'My Advances' : 'Advances',
            route: RoutePaths.advances,
          ),
          _DrawerChild(
            title: isEmp ? 'My Timesheet' : 'Timesheet',
            route: RoutePaths.timesheets,
          ),
        ],
      ),

      // 3. Projects (role-scoped per 00-layout L4)
      _DrawerSection(
        title: 'Projects',
        icon: Icons.folder_outlined,
        children:
            isEmp
                ? const [
                  _DrawerChild(
                    title: 'My Projects',
                    route: RoutePaths.projects,
                  ),
                  _DrawerChild(
                    title: 'My Tasks and Progress',
                    route: RoutePaths.tasks,
                  ),
                  _DrawerChild(
                    title: 'Deliverable and Document',
                    route: '${RoutePaths.projectTracking}?tab=deliverables',
                  ),
                  _DrawerChild(
                    title: 'Cost and Expenditure',
                    route: RoutePaths.myExpenses,
                  ),
                ]
                : [
                  const _DrawerChild(
                    title: 'Projects & Assignments',
                    route: RoutePaths.projects,
                  ),
                  if (canDocsRepo)
                    const _DrawerChild(
                      title: 'Documents',
                      route: '${RoutePaths.projectTracking}?tab=documents',
                    ),
                  const _DrawerChild(
                    title: 'Project Tracking',
                    route: RoutePaths.projectTracking,
                  ),
                  const _DrawerChild(
                    title: 'Milestones & Deliverables',
                    route: '${RoutePaths.projectTracking}?tab=milestones',
                  ),
                  const _DrawerChild(
                    title: 'Project Costs',
                    route: RoutePaths.officeExpenses,
                  ),
                  if (canProfit)
                    const _DrawerChild(
                      title: 'Project Expenditure & Profitability',
                      route: RoutePaths.projectProfitability,
                    ),
                ],
      ),

      // 4. Administration (CRM strictly Admin-only per L5)
      _DrawerSection(
        title: 'Administration',
        icon: Icons.admin_panel_settings_outlined,
        children:
            isEmp
                ? const [
                  _DrawerChild(
                    title: 'My Equipment & Assets',
                    route: RoutePaths.equipment,
                  ),
                  _DrawerChild(
                    title: 'My Survey Logs',
                    route: RoutePaths.surveyLogs,
                  ),
                  _DrawerChild(
                    title: 'My Approvals & Requests',
                    route: RoutePaths.approvalsQueue,
                  ),
                ]
                : [
                  const _DrawerChild(
                    title: 'Equipment & Assets',
                    route: RoutePaths.equipment,
                  ),
                  const _DrawerChild(
                    title: 'Survey Logs',
                    route: RoutePaths.surveyLogs,
                  ),
                  if (canCrm)
                    const _DrawerChild(
                      title: 'CRM (Clients & Billing)',
                      route: RoutePaths.crm,
                    ),
                  const _DrawerChild(
                    title: 'Approvals',
                    route: RoutePaths.approvalsQueue,
                  ),
                ],
      ),

      // 5. Finance & Accounts (VAT & Tax omitted for Employee per L6)
      _DrawerSection(
        title: 'Finance & Accounts',
        icon: Icons.account_balance_wallet_outlined,
        children: [
          _DrawerChild(
            title: isEmp ? 'My Expenses' : 'Office Expense',
            route:
                isEmp ? RoutePaths.myExpenses : RoutePaths.officeExpenses,
          ),
          if (canVat)
            const _DrawerChild(
              title: 'VAT & Tax',
              route: RoutePaths.vatTax,
            ),
          _DrawerChild(
            title: isEmp ? 'My Banking' : 'Banking',
            route: RoutePaths.banking,
          ),
          _DrawerChild(
            title: isEmp ? 'My Financial Summary' : 'Financial Summary',
            route: RoutePaths.financeSummary,
          ),
        ],
      ),

      // 6. Procurement & Inventory
      const _DrawerSection(
        title: 'Procurement & Inventory',
        icon: Icons.inventory_2_outlined,
        route: RoutePaths.procurement,
      ),

      // 7. Chat & Collaboration
      const _DrawerSection(
        title: 'Chat & Collaboration',
        icon: Icons.chat_bubble_outline_rounded,
        route: RoutePaths.chatList,
      ),

      // 8. Notifications & Announcements (Single combined panel per X13)
      const _DrawerSection(
        title: 'Notifications & Announcements',
        icon: Icons.notifications_none_rounded,
        route: RoutePaths.notifications,
      ),

      // 9. Reports
      const _DrawerSection(
        title: 'Reports',
        icon: Icons.analytics_outlined,
        route: RoutePaths.reports,
      ),

      // 10. Settings
      const _DrawerSection(
        title: 'Settings',
        icon: Icons.settings_outlined,
        route: RoutePaths.settings,
      ),
    ];
  }
}

class _DrawerSection {
  final String title;
  final IconData icon;
  final String? route;
  final List<_DrawerChild> children;

  const _DrawerSection({
    required this.title,
    required this.icon,
    this.route,
    this.children = const [],
  });
}

class _DrawerChild {
  final String title;
  final String route;

  const _DrawerChild({required this.title, required this.route});
}

class _DirectTile extends StatelessWidget {
  final _DrawerSection section;
  final bool selected;
  final VoidCallback onTap;

  const _DirectTile({
    required this.section,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final primary = AppColors.getPrimary(context);
    final isDark = AppColors.isDark(context);
    return Container(
      margin: const EdgeInsets.symmetric(vertical: 2),
      decoration: BoxDecoration(
        color:
            selected
                ? (isDark ? AppColors.darkIndigoLight : AppColors.activePill)
                : Colors.transparent,
        borderRadius: BorderRadius.circular(12),
      ),
      child: ListTile(
        dense: true,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        leading: Icon(
          section.icon,
          size: 20,
          color: selected ? primary : AppColors.getTextSecondary(context),
        ),
        title: Text(
          section.title,
          softWrap: true,
          style: TextStyle(
            fontSize: 13.5,
            fontWeight: selected ? FontWeight.w700 : FontWeight.w600,
            color: selected ? primary : AppColors.getTextPrimary(context),
          ),
        ),
        onTap: onTap,
      ),
    );
  }
}

class _ExpandableSection extends StatelessWidget {
  final _DrawerSection section;
  final String currentRoute;
  final bool initiallyExpanded;
  final ValueChanged<String> onNavigate;

  const _ExpandableSection({
    required this.section,
    required this.currentRoute,
    required this.initiallyExpanded,
    required this.onNavigate,
  });

  @override
  Widget build(BuildContext context) {
    final primary = AppColors.getPrimary(context);
    final isDark = AppColors.isDark(context);
    return Theme(
      data: Theme.of(context).copyWith(dividerColor: Colors.transparent),
      child: ExpansionTile(
        initiallyExpanded: initiallyExpanded,
        tilePadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 0),
        childrenPadding: const EdgeInsets.fromLTRB(20, 0, 8, 6),
        leading: Icon(
          section.icon,
          size: 20,
          color:
              initiallyExpanded
                  ? primary
                  : AppColors.getTextSecondary(context),
        ),
        title: Text(
          section.title,
          softWrap: true,
          style: TextStyle(
            fontSize: 13.5,
            fontWeight: initiallyExpanded ? FontWeight.w700 : FontWeight.w600,
            color:
                initiallyExpanded
                    ? primary
                    : AppColors.getTextPrimary(context),
          ),
        ),
        children:
            section.children.map((child) {
              final selected = currentRoute == child.route;
              return Container(
                margin: const EdgeInsets.symmetric(vertical: 1.5),
                decoration: BoxDecoration(
                  color:
                      selected
                          ? (isDark
                              ? AppColors.darkIndigoLight
                              : AppColors.activePill)
                          : Colors.transparent,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: ListTile(
                  dense: true,
                  visualDensity: const VisualDensity(vertical: -2),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(10),
                  ),
                  title: Text(
                    child.title,
                    softWrap: true,
                    style: TextStyle(
                      fontSize: 12.5,
                      fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                      color:
                          selected
                              ? primary
                              : AppColors.getTextSecondary(context),
                    ),
                  ),
                  trailing: Icon(
                    Icons.chevron_right_rounded,
                    size: 16,
                    color: AppColors.getTextMuted(context),
                  ),
                  onTap: () => onNavigate(child.route),
                ),
              );
            }).toList(),
      ),
    );
  }
}
