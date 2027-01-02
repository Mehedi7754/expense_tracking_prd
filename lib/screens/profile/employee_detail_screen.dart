import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import '../../core/constants/app_colors.dart';
import '../../core/network/api_client.dart';
import '../../core/network/api_endpoints.dart';
import '../../core/routing/route_paths.dart';
import '../../core/utils/currency_formatter.dart';
import '../../core/widgets/app_avatar.dart';
import '../../core/widgets/erp_ui_widgets.dart';
import '../../core/widgets/role_badge.dart';
import '../../models/expense_model.dart';
import '../../models/user_model.dart';
import '../../state/auth_provider.dart';
import '../../state/company_config_provider.dart';
import '../../state/expense_provider.dart';
import '../../state/user_management_provider.dart';

/// Employee Profile Detail screen (`01-home-hr/slide-13.jpg` & `slide-14.jpg`).
/// Displays all 16 HR attributes dynamically across 5 tabs, supports Admin edit
/// and employee self-service basic info update request (`PATCH /auth/profile`).
class EmployeeDetailScreen extends ConsumerStatefulWidget {
  final String employeeId;

  const EmployeeDetailScreen({super.key, required this.employeeId});

  @override
  ConsumerState<EmployeeDetailScreen> createState() =>
      _EmployeeDetailScreenState();
}

class _EmployeeDetailScreenState extends ConsumerState<EmployeeDetailScreen> {
  int _activeTab = 0;

  @override
  Widget build(BuildContext context) {
    final currentUser = ref.watch(authProvider.select((s) => s.currentUser));
    final allUsers = ref.watch(userManagementProvider);
    final allExpenses = ref.watch(expenseProvider);
    final config = ref.watch(companyConfigProvider);

    final match = allUsers.where((u) => u.id == widget.employeeId).firstOrNull;
    final employee =
        match ??
        (currentUser?.id == widget.employeeId ? currentUser : null);

    if (employee == null) {
      return ErpModuleScaffold(
        title: 'Employee Profile',
        currentRoute: RoutePaths.employeeDetail,
        showHrQuickAction: true,
        showBackButton: true,
        body: const Center(child: Text('Employee not found')),
      );
    }

    final isSelf = currentUser?.id == employee.id;
    final isAdmin = currentUser?.role.isAdmin ?? false;
    final canViewConfidential = isSelf || isAdmin || (currentUser?.role.isFinanceStaff ?? false);

    final empExpenses =
        allExpenses.where((e) => e.employeeId == employee.id).toList();
    final approvedExpenses =
        empExpenses
            .where((e) => e.status == ExpenseStatus.approved)
            .toList();
    final totalSpend = approvedExpenses.fold<double>(
      0.0,
      (s, e) => s + e.amount,
    );

    final fmt = DateFormat('dd MMM yyyy');

    return ErpModuleScaffold(
      title: employee.name,
      subtitle: employee.employeeCode ?? 'HR & Employee Profile',
      currentRoute: RoutePaths.employeeDetail,
      showHrQuickAction: true,
      bottomNavIndex: 1,
      showBackButton: true,
      extraActions: [
        if (isAdmin)
          IconButton(
            tooltip: 'Edit Employee',
            icon: const Icon(Icons.edit_outlined),
            onPressed:
                () => context.push(
                  RoutePaths.editUser.replaceFirst(':id', employee.id),
                ),
          )
        else if (isSelf)
          IconButton(
            tooltip: 'Edit Basic Info',
            icon: const Icon(Icons.edit_outlined),
            onPressed: () => _openSelfEditDialog(context, employee),
          ),
      ],
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 14, 16, 32),
        children: [
          // Profile header
          ErpSectionCard(
            title: employee.name,
            subtitle: [
              if (employee.employeeCode != null &&
                  employee.employeeCode!.isNotEmpty)
                employee.employeeCode!,
              if (employee.designation != null &&
                  employee.designation!.isNotEmpty)
                employee.designation!,
              if (employee.department.isNotEmpty) employee.department,
            ].join(' • '),
            child: Row(
              children: [
                AppAvatar(
                  imageUrl: employee.avatarUrl,
                  name: employee.name,
                  size: 56,
                  showBorder: true,
                  borderColor: AppColors.primary,
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Wrap(
                        spacing: 8,
                        runSpacing: 6,
                        children: [
                          RoleBadge(role: employee.role, compact: true),
                          ErpStatusChip(
                            label: employee.isActive ? 'Active' : 'Inactive',
                          ),
                          if (employee.employmentType != null &&
                              employee.employmentType!.isNotEmpty)
                            ErpStatusChip(
                              label: employee.employmentType!,
                              tone: ErpStatusTone.info,
                            ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      Text(
                        employee.email,
                        style: TextStyle(
                          fontSize: 12.5,
                          color: AppColors.getTextSecondary(context),
                        ),
                      ),
                      if (isSelf) ...[
                        const SizedBox(height: 8),
                        OutlinedButton.icon(
                          onPressed:
                              () => _openSelfEditDialog(context, employee),
                          icon: const Icon(Icons.edit_outlined, size: 16),
                          label: const Text('Edit Basic Info'),
                        ),
                      ],
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 10),

          ErpPillTabBar(
            tabs: const [
              'Personal Info',
              'Employment & Job',
              'Compensation & Bank',
              'Documents & Expenses',
              'Attendance & Leave',
            ],
            selectedIndex: _activeTab,
            onChanged: (i) => setState(() => _activeTab = i),
          ),
          const SizedBox(height: 10),

          if (_activeTab == 0)
            ErpSectionCard(
              title: 'Personal Information',
              icon: Icons.person_outline_rounded,
              child: Column(
                children: [
                  _row(context, 'Full Name', employee.name),
                  _row(context, 'Employee ID', employee.employeeCode),
                  _row(context, 'Email', employee.email),
                  _row(context, 'Phone', employee.phone),
                  _row(
                    context,
                    'Emergency Contact',
                    canViewConfidential ? employee.emergencyContact : 'Restricted',
                  ),
                  _row(
                    context,
                    'NID Number',
                    canViewConfidential ? employee.nidNumber : 'Restricted',
                  ),
                  _row(context, 'Blood Group', employee.bloodGroup),
                  _row(
                    context,
                    'Date of Birth',
                    employee.dateOfBirth != null
                        ? fmt.format(employee.dateOfBirth!)
                        : null,
                  ),
                  _row(
                    context,
                    'Address',
                    canViewConfidential ? employee.address : 'Restricted',
                  ),
                ],
              ),
            )
          else if (_activeTab == 1)
            ErpSectionCard(
              title: 'Employment & Job Details',
              icon: Icons.badge_outlined,
              child: Column(
                children: [
                  _row(context, 'Department', employee.department),
                  _row(context, 'Designation', employee.designation),
                  _row(context, 'Employment Type', employee.employmentType),
                  _row(
                    context,
                    'Joining Date',
                    employee.joiningDate != null
                        ? fmt.format(employee.joiningDate!)
                        : null,
                  ),
                  _row(
                    context,
                    'Reporting Manager',
                    employee.reportingToName ?? employee.reportingToId,
                  ),
                  _row(context, 'Work Location', employee.workLocation),
                  _row(
                    context,
                    'Assigned Projects',
                    '${employee.assignedProjectIds.length}',
                  ),
                  _row(
                    context,
                    'Expertise / Skills',
                    employee.expertise.isEmpty
                        ? null
                        : employee.expertise.join(', '),
                  ),
                ],
              ),
            )
          else if (_activeTab == 2)
            ErpSectionCard(
              title: 'Compensation, Tax & Bank',
              icon: Icons.account_balance_outlined,
              child:
                  !canViewConfidential
                      ? const Text(
                        'Confidential HR/banking information is restricted.',
                      )
                      : Column(
                        children: [
                          _row(context, 'Bank Name', employee.bankName),
                          _row(context, 'Bank Account No.', employee.bankAccountNo),
                          _row(context, 'TIN Number', employee.tinNumber),
                          const SizedBox(height: 10),
                          Wrap(
                            spacing: 8,
                            runSpacing: 8,
                            children: [
                              OutlinedButton.icon(
                                onPressed:
                                    () => context.push(
                                      isSelf
                                          ? RoutePaths.mySalary
                                          : RoutePaths.salaryDetail(
                                            employee.id,
                                          ),
                                    ),
                                icon: const Icon(
                                  Icons.payments_outlined,
                                  size: 16,
                                ),
                                label: const Text('View Payroll'),
                              ),
                              OutlinedButton.icon(
                                onPressed:
                                    () => context.push(
                                      RoutePaths.salaryAllocation,
                                    ),
                                icon: const Icon(
                                  Icons.pie_chart_outline_rounded,
                                  size: 16,
                                ),
                                label: const Text('Salary Allocation'),
                              ),
                            ],
                          ),
                        ],
                      ),
            )
          else if (_activeTab == 3)
            Column(
              children: [
                ErpKpiGrid(
                  cards: [
                    ErpKpiCard(
                      label: 'Total Claims',
                      value: '${empExpenses.length}',
                      icon: Icons.receipt_long_outlined,
                    ),
                    ErpKpiCard(
                      label: 'Approved Spend',
                      value: CurrencyFormatter.format(
                        totalSpend,
                        currency: config.currencyCode,
                      ),
                      icon: Icons.verified_outlined,
                      accentColor: AppColors.statusApprovedText,
                      iconBgColor: AppColors.statusApprovedBg,
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                ErpSectionCard(
                  title: 'Recent Expense Claims (${empExpenses.length})',
                  icon: Icons.description_outlined,
                  child:
                      empExpenses.isEmpty
                          ? const Text('No expense claims recorded.')
                          : Column(
                            children:
                                empExpenses.take(10).map((e) {
                                  return ListTile(
                                    dense: true,
                                    contentPadding: EdgeInsets.zero,
                                    title: Text(e.categoryName),
                                    subtitle: Text(e.note.isNotEmpty ? e.note : e.projectName),
                                    trailing: Column(
                                      mainAxisAlignment:
                                          MainAxisAlignment.center,
                                      crossAxisAlignment:
                                          CrossAxisAlignment.end,
                                      children: [
                                        Text(
                                          CurrencyFormatter.format(
                                            e.amount,
                                            currency: config.currencyCode,
                                          ),
                                          style: const TextStyle(
                                            fontWeight: FontWeight.w700,
                                            fontSize: 12.5,
                                          ),
                                        ),
                                        Text(
                                          e.status.name,
                                          style: TextStyle(
                                            fontSize: 10.5,
                                            color: AppColors.getTextMuted(
                                              context,
                                            ),
                                          ),
                                        ),
                                      ],
                                    ),
                                    onTap:
                                        () => context.push(
                                          RoutePaths.expenseDetail(e.id),
                                        ),
                                  );
                                }).toList(),
                          ),
                ),
              ],
            )
          else
            ErpSectionCard(
              title: 'Attendance, Leaves & Timesheet',
              icon: Icons.calendar_month_outlined,
              child: Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  ElevatedButton.icon(
                    onPressed:
                        () => context.push(
                          RoutePaths.employeeMonthlyAttendance(employee.id),
                        ),
                    icon: const Icon(Icons.how_to_reg_rounded, size: 17),
                    label: const Text('Monthly Attendance'),
                  ),
                  OutlinedButton.icon(
                    onPressed: () => context.push(RoutePaths.leaves),
                    icon: const Icon(Icons.event_available_outlined, size: 17),
                    label: const Text('Leave History'),
                  ),
                  OutlinedButton.icon(
                    onPressed: () => context.push(RoutePaths.timesheets),
                    icon: const Icon(Icons.schedule_rounded, size: 17),
                    label: const Text('Timesheets'),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }

  Widget _row(BuildContext context, String label, String? value) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 135,
            child: Text(
              label,
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w600,
                color: AppColors.getTextMuted(context),
              ),
            ),
          ),
          Expanded(
            child: Text(
              value != null && value.trim().isNotEmpty ? value : '—',
              softWrap: true,
              style: TextStyle(
                fontSize: 12.5,
                fontWeight: FontWeight.w600,
                color: AppColors.getTextPrimary(context),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _openSelfEditDialog(
    BuildContext context,
    UserModel employee,
  ) async {
    final phoneCtrl = TextEditingController(text: employee.phone ?? '');
    final emergencyCtrl = TextEditingController(
      text: employee.emergencyContact ?? '',
    );
    final addressCtrl = TextEditingController(text: employee.address ?? '');

    await showDialog<void>(
      context: context,
      builder: (ctx) {
        return AlertDialog(
          title: const Text('Edit Basic Info'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: phoneCtrl,
                decoration: const InputDecoration(labelText: 'Phone Number'),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: emergencyCtrl,
                decoration: const InputDecoration(
                  labelText: 'Emergency Contact',
                ),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: addressCtrl,
                maxLines: 2,
                decoration: const InputDecoration(labelText: 'Address'),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(ctx).pop(),
              child: const Text('Cancel'),
            ),
            ElevatedButton(
              onPressed: () async {
                try {
                  await ref.read(apiClientProvider).patch(
                    ApiEndpoints.updateProfile,
                    body: {
                      'phone': phoneCtrl.text.trim(),
                      'emergencyContact': emergencyCtrl.text.trim(),
                      'address': addressCtrl.text.trim(),
                    },
                  );
                  if (ctx.mounted) {
                    Navigator.of(ctx).pop();
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(
                        content: Text('Profile update submitted.'),
                      ),
                    );
                  }
                } catch (e) {
                  if (ctx.mounted) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(content: Text('Update failed: $e')),
                    );
                  }
                }
              },
              child: const Text('Save'),
            ),
          ],
        );
      },
    );
  }
}
