import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import '../../models/user_role.dart';
import '../constants/app_colors.dart';
import '../routing/route_paths.dart';

/// Quick Action bottom sheet shown for the 5th bottom tab inside the HR &
/// Employees section (per 00-layout L3 recommendation).
class ErpHrQuickActionSheet extends StatelessWidget {
  final UserRole role;

  const ErpHrQuickActionSheet({super.key, required this.role});

  static Future<void> show(BuildContext context, UserRole role) {
    return showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => ErpHrQuickActionSheet(role: role),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isEmp = role == UserRole.projectMember;
    final primary = AppColors.getPrimary(context);
    final isDark = AppColors.isDark(context);

    final actions = <_HrAction>[
      _HrAction(
        label: 'Attendance Check-In / Out',
        icon: Icons.how_to_reg_rounded,
        route:
            isEmp ? RoutePaths.myAttendance : RoutePaths.attendanceDashboard,
      ),
      const _HrAction(
        label: 'Apply Leave',
        icon: Icons.event_available_rounded,
        route: RoutePaths.applyLeave,
      ),
      const _HrAction(
        label: 'Employee Advances',
        icon: Icons.request_quote_outlined,
        route: RoutePaths.advances,
      ),
      const _HrAction(
        label: 'Timesheet',
        icon: Icons.schedule_rounded,
        route: RoutePaths.timesheets,
      ),
      _HrAction(
        label: isEmp ? 'View Payslip' : 'Payroll & Benefits',
        icon: Icons.payments_outlined,
        route: isEmp ? RoutePaths.mySalary : RoutePaths.salaryDashboard,
      ),
      const _HrAction(
        label: 'Submit Expense',
        icon: Icons.receipt_long_outlined,
        route: RoutePaths.submitExpense,
      ),
      const _HrAction(
        label: 'Employee Directory',
        icon: Icons.people_outline_rounded,
        route: RoutePaths.userManagement,
      ),
      const _HrAction(
        label: 'Salary Allocation',
        icon: Icons.pie_chart_outline_rounded,
        route: RoutePaths.salaryAllocation,
      ),
    ];

    return Container(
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
                    color: primary,
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: const Icon(
                    Icons.bolt_rounded,
                    color: Colors.white,
                    size: 20,
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    'HR & Employee Quick Actions',
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w800,
                      color: AppColors.getTextPrimary(context),
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),
            GridView.builder(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              itemCount: actions.length,
              gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                crossAxisCount: 2,
                crossAxisSpacing: 10,
                mainAxisSpacing: 10,
                childAspectRatio: 2.35,
              ),
              itemBuilder: (context, i) {
                final action = actions[i];
                return Material(
                  color:
                      isDark
                          ? AppColors.darkSurfaceSubtle
                          : AppColors.selectedRow,
                  borderRadius: BorderRadius.circular(14),
                  child: InkWell(
                    borderRadius: BorderRadius.circular(14),
                    onTap: () {
                      Navigator.of(context).pop();
                      context.push(action.route);
                    },
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 8,
                      ),
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(
                          color: AppColors.getBorder(context),
                        ),
                      ),
                      child: Row(
                        children: [
                          Icon(action.icon, color: primary, size: 20),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              action.label,
                              softWrap: true,
                              style: TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w700,
                                color: AppColors.getTextPrimary(context),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                );
              },
            ),
          ],
        ),
      ),
    );
  }
}

class _HrAction {
  final String label;
  final IconData icon;
  final String route;

  const _HrAction({
    required this.label,
    required this.icon,
    required this.route,
  });
}
