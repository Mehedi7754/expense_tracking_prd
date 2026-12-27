import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import '../../models/user_role.dart';
import '../constants/app_colors.dart';
import '../routing/route_paths.dart';

/// Pop-up submenu for the bottom bar `Project` tab per 00-layout/slide-4.jpg
/// and 02-project/slides-5,45,46.
class ErpProjectSubmenuSheet extends StatelessWidget {
  final UserRole role;

  const ErpProjectSubmenuSheet({super.key, required this.role});

  static Future<void> show(BuildContext context, UserRole role) {
    return showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => ErpProjectSubmenuSheet(role: role),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isEmp = role == UserRole.projectMember;
    final primary = AppColors.getPrimary(context);
    final isDark = AppColors.isDark(context);

    final items =
        isEmp
            ? const [
              _SubmenuItem(
                title: 'My Projects',
                subtitle: 'Assigned projects & summary',
                icon: Icons.folder_shared_outlined,
                route: RoutePaths.projects,
              ),
              _SubmenuItem(
                title: 'My Tasks and Progress',
                subtitle: 'Assigned tasks, milestones & blockers',
                icon: Icons.task_alt_rounded,
                route: RoutePaths.tasks,
              ),
              _SubmenuItem(
                title: 'Deliverable and Document',
                subtitle: 'My deliverables & permitted documents',
                icon: Icons.description_outlined,
                route: '${RoutePaths.projectTracking}?tab=deliverables',
              ),
              _SubmenuItem(
                title: 'Cost and Expenditure',
                subtitle: 'My budget, expenses & reimbursements',
                icon: Icons.receipt_long_outlined,
                route: RoutePaths.myExpenses,
              ),
            ]
            : [
              const _SubmenuItem(
                title: 'Projects & Assignments',
                subtitle: 'Project profiles, staffing & daily rates',
                icon: Icons.business_center_outlined,
                route: RoutePaths.projects,
              ),
              if (role.canAccessProjectDocumentsRepo)
                const _SubmenuItem(
                  title: 'Documents',
                  subtitle: 'Admin-only versioned repository & review queue',
                  icon: Icons.folder_copy_outlined,
                  route: '${RoutePaths.projectTracking}?tab=documents',
                ),
              const _SubmenuItem(
                title: 'Project Tracking',
                subtitle: 'Overview, health, risks & workstream tracking',
                icon: Icons.track_changes_rounded,
                route: RoutePaths.projectTracking,
              ),
              const _SubmenuItem(
                title: 'Milestones & Deliverables',
                subtitle: 'Gantt timeline, tasks & client deliverables',
                icon: Icons.flag_outlined,
                route: '${RoutePaths.projectTracking}?tab=milestones',
              ),
              const _SubmenuItem(
                title: 'Project Costs',
                subtitle: 'Budget vs actual & expenditure register',
                icon: Icons.account_balance_wallet_outlined,
                route: RoutePaths.officeExpenses,
              ),
              if (role.canAccessProfitability)
                const _SubmenuItem(
                  title: 'Project Expenditure & Profitability',
                  subtitle: 'VAT-safe net revenue, manpower cost & margin',
                  icon: Icons.trending_up_rounded,
                  route: RoutePaths.projectProfitability,
                ),
            ];

    return Container(
      constraints: BoxConstraints(
        maxHeight: MediaQuery.sizeOf(context).height * 0.72,
      ),
      decoration: BoxDecoration(
        color: AppColors.getSurface(context),
        borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
      ),
      padding: const EdgeInsets.fromLTRB(20, 12, 20, 24),
      child: SafeArea(
        top: false,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Center(
              child: Container(
                width: 38,
                height: 4,
                decoration: BoxDecoration(
                  color: AppColors.getBorder(context),
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
            ),
            const SizedBox(height: 14),
            Row(
              children: [
                Container(
                  width: 34,
                  height: 34,
                  decoration: BoxDecoration(
                    color:
                        isDark
                            ? AppColors.darkIndigoLight
                            : AppColors.activePill,
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Icon(Icons.folder_rounded, color: primary, size: 19),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        isEmp ? 'My Projects Menu' : 'Projects Menu',
                        style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w800,
                          color: AppColors.getTextPrimary(context),
                        ),
                      ),
                      Text(
                        isEmp
                            ? 'Scoped to your assigned projects'
                            : 'Full administrative project controls',
                        style: TextStyle(
                          fontSize: 11.5,
                          color: AppColors.getTextMuted(context),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 14),
            Flexible(
              child: ListView.separated(
                shrinkWrap: true,
                itemCount: items.length,
                separatorBuilder: (_, __) => Divider(
                  height: 1,
                  color: AppColors.getBorder(context),
                ),
                itemBuilder: (context, idx) {
                  final item = items[idx];
                  return ListTile(
                    contentPadding: const EdgeInsets.symmetric(
                      horizontal: 4,
                      vertical: 4,
                    ),
                    leading: Container(
                      width: 40,
                      height: 40,
                      decoration: BoxDecoration(
                        color:
                            isDark
                                ? AppColors.darkSurfaceSubtle
                                : AppColors.selectedRow,
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Icon(item.icon, color: primary, size: 20),
                    ),
                    title: Text(
                      item.title,
                      softWrap: true,
                      style: TextStyle(
                        fontSize: 13.5,
                        fontWeight: FontWeight.w700,
                        color: AppColors.getTextPrimary(context),
                      ),
                    ),
                    subtitle: Text(
                      item.subtitle,
                      softWrap: true,
                      style: TextStyle(
                        fontSize: 11.5,
                        color: AppColors.getTextMuted(context),
                      ),
                    ),
                    trailing: Icon(
                      Icons.chevron_right_rounded,
                      color: AppColors.getTextMuted(context),
                    ),
                    onTap: () {
                      Navigator.of(context).pop();
                      context.push(item.route);
                    },
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _SubmenuItem {
  final String title;
  final String subtitle;
  final IconData icon;
  final String route;

  const _SubmenuItem({
    required this.title,
    required this.subtitle,
    required this.icon,
    required this.route,
  });
}
