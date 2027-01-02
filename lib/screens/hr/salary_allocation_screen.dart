import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import '../../core/constants/app_colors.dart';
import '../../core/routing/route_paths.dart';
import '../../core/utils/currency_formatter.dart';
import '../../core/widgets/erp_ui_widgets.dart';
import '../../models/hr_workflow_models.dart';
import '../../models/user_role.dart';
import '../../state/auth_provider.dart';
import '../../state/company_config_provider.dart';
import '../../state/hr_workflow_provider.dart';
import '../../state/project_provider.dart';
import '../../state/user_management_provider.dart';

/// Project Salary Allocation screen (`01-home-hr/slide-43.jpg` & `slide-45.jpg`).
/// Uses 5-tab bottom bar (`showHrQuickAction: true`).
class SalaryAllocationScreen extends ConsumerStatefulWidget {
  const SalaryAllocationScreen({super.key});

  @override
  ConsumerState<SalaryAllocationScreen> createState() =>
      _SalaryAllocationScreenState();
}

class _SalaryAllocationScreenState
    extends ConsumerState<SalaryAllocationScreen> {
  String _selectedMonth = DateFormat('yyyy-MM').format(DateTime.now());
  int _activeTab = 0;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _reload());
  }

  void _reload() {
    final user = ref.read(authProvider).currentUser;
    final isEmp = user?.role == UserRole.projectMember;
    ref
        .read(salaryAllocationProvider.notifier)
        .fetchAllocations(
          month: _selectedMonth,
          userId: isEmp ? user?.id : null,
        );
  }

  void _shiftMonth(int delta) {
    final parsed = DateFormat('yyyy-MM').parse(_selectedMonth);
    final next = DateTime(parsed.year, parsed.month + delta, 1);
    setState(() => _selectedMonth = DateFormat('yyyy-MM').format(next));
    _reload();
  }

  @override
  Widget build(BuildContext context) {
    final user = ref.watch(authProvider.select((s) => s.currentUser));
    final role = user?.role ?? UserRole.projectMember;
    final isEmp = role == UserRole.projectMember;
    final config = ref.watch(companyConfigProvider);
    final state = ref.watch(salaryAllocationProvider);
    final monthLabel = DateFormat(
      'MMMM yyyy',
    ).format(DateFormat('yyyy-MM').parse(_selectedMonth));

    final items =
        isEmp && user != null
            ? state.items.where((a) => a.userId == user.id).toList()
            : state.items;
    final byUser = <String, List<SalaryAllocationModel>>{};
    for (final a in items) {
      byUser.putIfAbsent(a.userId, () => []).add(a);
    }

    final totalProjectCost = items
        .where((a) => (a.projectId ?? '').isNotEmpty)
        .fold<double>(0.0, (s, a) => s + a.allocatedAmount);
    final totalAllocated = items.fold<double>(
      0.0,
      (s, a) => s + a.allocatedAmount,
    );
    final validationErrors =
        byUser.entries.where((e) {
          final pctSum = e.value.fold<double>(
            0.0,
            (s, a) => s + a.allocationPct,
          );
          return (pctSum - 100.0).abs() > 0.01;
        }).length;

    return ErpModuleScaffold(
      title: 'Salary Allocation',
      subtitle: 'HR & Employees • $monthLabel',
      currentRoute: RoutePaths.salaryAllocation,
      showHrQuickAction: true,
      bottomNavIndex: 1,
      extraActions: [
        if (!isEmp)
          IconButton(
            tooltip: 'Add Allocation',
            icon: const Icon(Icons.add_circle_outline_rounded),
            onPressed: () => _openAddAllocationDialog(context, byUser),
          ),
      ],
      body: RefreshIndicator(
        onRefresh: () async => _reload(),
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 28),
          children: [
            _monthSelector(monthLabel),
            const SizedBox(height: 12),

            if (isEmp) ...[
              ErpKpiGrid(
                cards: [
                  ErpKpiCard(
                    label: 'Total Allocated Salary',
                    value: CurrencyFormatter.format(
                      totalAllocated,
                      currency: config.currencyCode,
                    ),
                    icon: Icons.account_balance_wallet_outlined,
                  ),
                  ErpKpiCard(
                    label: 'Allocation Completed',
                    value:
                        '${items.fold<double>(0.0, (s, a) => s + a.allocationPct).toStringAsFixed(0)}%',
                    icon: Icons.pie_chart_outline_rounded,
                    accentColor: AppColors.statusApprovedText,
                    iconBgColor: AppColors.statusApprovedBg,
                  ),
                ],
              ),
              const SizedBox(height: 12),
            ] else ...[
              ErpKpiGrid(
                cards: [
                  ErpKpiCard(
                    label: 'Allocated Employees',
                    value: '${byUser.length}',
                    icon: Icons.people_outline_rounded,
                  ),
                  ErpKpiCard(
                    label: 'Project Salary Cost',
                    value: CurrencyFormatter.format(
                      totalProjectCost,
                      currency: config.currencyCode,
                    ),
                    icon: Icons.work_outline_rounded,
                    accentColor: AppColors.statusInfoText,
                    iconBgColor: AppColors.statusInfoBg,
                  ),
                  ErpKpiCard(
                    label: 'Total Allocated',
                    value: CurrencyFormatter.format(
                      totalAllocated,
                      currency: config.currencyCode,
                    ),
                    icon: Icons.payments_outlined,
                    accentColor: AppColors.statusApprovedText,
                    iconBgColor: AppColors.statusApprovedBg,
                  ),
                  ErpKpiCard(
                    label: 'Validation Errors',
                    value: '$validationErrors',
                    subtitle: 'Total ≠ 100%',
                    icon: Icons.warning_amber_rounded,
                    accentColor:
                        validationErrors > 0
                            ? AppColors.statusRejectedText
                            : AppColors.statusApprovedText,
                    iconBgColor:
                        validationErrors > 0
                            ? AppColors.statusRejectedBg
                            : AppColors.statusApprovedBg,
                  ),
                ],
              ),
              const SizedBox(height: 10),
              ErpPillTabBar(
                tabs: const [
                  'Project Allocation',
                  'Allocation History',
                  'Budget vs Actual',
                  'Reports',
                ],
                selectedIndex: _activeTab,
                onChanged: (i) => setState(() => _activeTab = i),
              ),
              const SizedBox(height: 8),
            ],

            ErpStateWrapper(
              isLoading: state.isLoading,
              error: state.error,
              isEmpty: items.isEmpty,
              onRetry: _reload,
              emptyTitle: 'No salary allocations for $monthLabel',
              emptySubtitle:
                  'Allocations load live from GET /api/v1/hr-workflows/allocations.',
              emptyIcon: Icons.pie_chart_outline_rounded,
              child:
                  isEmp
                      ? _buildEmployeeBreakdown(items, config.currencyCode)
                      : _buildAdminRegister(
                        items,
                        byUser,
                        config.currencyCode,
                      ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _monthSelector(String monthLabel) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: AppColors.getSurface(context),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppColors.getBorder(context)),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          IconButton(
            onPressed: () => _shiftMonth(-1),
            icon: const Icon(Icons.chevron_left_rounded),
          ),
          Text(
            monthLabel,
            style: TextStyle(
              fontSize: 14.5,
              fontWeight: FontWeight.w700,
              color: AppColors.getTextPrimary(context),
            ),
          ),
          IconButton(
            onPressed: () => _shiftMonth(1),
            icon: const Icon(Icons.chevron_right_rounded),
          ),
        ],
      ),
    );
  }

  Widget _buildEmployeeBreakdown(
    List<SalaryAllocationModel> items,
    String currency,
  ) {
    return ErpSectionCard(
      title: 'Project & Office Allocation',
      subtitle: 'Approved monthly distribution',
      icon: Icons.pie_chart_outline_rounded,
      child: Column(
        children:
            items.map((a) {
              return Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Expanded(
                          child: Text(
                            a.projectName,
                            softWrap: true,
                            style: const TextStyle(
                              fontWeight: FontWeight.w700,
                              fontSize: 13.5,
                            ),
                          ),
                        ),
                        Text(
                          '${a.allocationPct.toStringAsFixed(1)}% • ${CurrencyFormatter.format(a.allocatedAmount, currency: currency)}',
                          style: const TextStyle(
                            fontWeight: FontWeight.w700,
                            fontSize: 12.5,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    ClipRRect(
                      borderRadius: BorderRadius.circular(6),
                      child: LinearProgressIndicator(
                        value: (a.allocationPct / 100).clamp(0.0, 1.0),
                        minHeight: 7,
                        backgroundColor: AppColors.activePill,
                        color: AppColors.primary,
                      ),
                    ),
                  ],
                ),
              );
            }).toList(),
      ),
    );
  }

  Widget _buildAdminRegister(
    List<SalaryAllocationModel> items,
    Map<String, List<SalaryAllocationModel>> byUser,
    String currency,
  ) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        ErpSectionCard(
          title: 'Salary Allocation Register (${items.length})',
          subtitle:
              'Per employee monthly total must equal exactly 100% (no over-allocation).',
          icon: Icons.table_rows_outlined,
          trailing: TextButton.icon(
            onPressed: () => _openAddAllocationDialog(context, byUser),
            icon: const Icon(Icons.add_rounded, size: 16),
            label: const Text('Add'),
          ),
          child: Column(
            children:
                byUser.entries.map((entry) {
                  final list = entry.value;
                  final first = list.first;
                  final sumPct = list.fold<double>(
                    0.0,
                    (s, a) => s + a.allocationPct,
                  );
                  final isValid = (sumPct - 100.0).abs() <= 0.01;
                  return Container(
                    margin: const EdgeInsets.only(bottom: 10),
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: AppColors.getSurface(context),
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(
                        color:
                            isValid
                                ? AppColors.getBorder(context)
                                : AppColors.crimsonBorder,
                      ),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Expanded(
                              child: Text(
                                '${first.employeeName.isNotEmpty ? first.employeeName : first.userId}${first.employeeCode.isNotEmpty ? ' (${first.employeeCode})' : ''}',
                                softWrap: true,
                                style: const TextStyle(
                                  fontWeight: FontWeight.w700,
                                  fontSize: 13.5,
                                ),
                              ),
                            ),
                            ErpStatusChip(
                              label:
                                  isValid
                                      ? 'Balanced 100%'
                                      : '${sumPct.toStringAsFixed(1)}% Error',
                              tone:
                                  isValid
                                      ? ErpStatusTone.approved
                                      : ErpStatusTone.rejected,
                            ),
                          ],
                        ),
                        const SizedBox(height: 8),
                        ...list.map(
                          (a) => Padding(
                            padding: const EdgeInsets.only(bottom: 4),
                            child: Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                Expanded(
                                  child: Text(
                                    '${a.projectName} (${a.workingDays.toStringAsFixed(0)}d)',
                                    softWrap: true,
                                    style: TextStyle(
                                      fontSize: 12,
                                      color: AppColors.getTextSecondary(
                                        context,
                                      ),
                                    ),
                                  ),
                                ),
                                Text(
                                  '${a.allocationPct.toStringAsFixed(1)}% • ${CurrencyFormatter.format(a.allocatedAmount, currency: currency)}',
                                  style: const TextStyle(
                                    fontSize: 12,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ],
                    ),
                  );
                }).toList(),
          ),
        ),
      ],
    );
  }

  Future<void> _openAddAllocationDialog(
    BuildContext context,
    Map<String, List<SalaryAllocationModel>> byUser,
  ) async {
    final users = ref.read(userManagementProvider);
    final projects = ref.read(projectProvider);
    if (users.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('No employees loaded yet. Connect backend first.'),
        ),
      );
      return;
    }

    String selectedUserId = users.first.id;
    String? selectedProjectId = projects.isNotEmpty ? projects.first.id : null;
    final pctCtrl = TextEditingController();
    final daysCtrl = TextEditingController();
    final noteCtrl = TextEditingController();
    String? validationMsg;

    await showDialog<void>(
      context: context,
      builder: (ctx) {
        return StatefulBuilder(
          builder: (ctx, setModalState) {
            return AlertDialog(
              title: const Text('Add Salary Allocation'),
              content: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    DropdownButtonFormField<String>(
                      initialValue: selectedUserId,
                      decoration: const InputDecoration(labelText: 'Employee'),
                      items:
                          users
                              .map(
                                (u) => DropdownMenuItem(
                                  value: u.id,
                                  child: Text(u.name),
                                ),
                              )
                              .toList(),
                      onChanged: (v) {
                        if (v != null) setModalState(() => selectedUserId = v);
                      },
                    ),
                    const SizedBox(height: 10),
                    DropdownButtonFormField<String?>(
                      initialValue: selectedProjectId,
                      decoration: const InputDecoration(
                        labelText: 'Project / Cost Center',
                      ),
                      items: [
                        const DropdownMenuItem<String?>(
                          value: null,
                          child: Text('Office Administration'),
                        ),
                        ...projects.map(
                          (p) => DropdownMenuItem<String?>(
                            value: p.id,
                            child: Text(p.name),
                          ),
                        ),
                      ],
                      onChanged:
                          (v) => setModalState(() => selectedProjectId = v),
                    ),
                    const SizedBox(height: 10),
                    TextField(
                      controller: pctCtrl,
                      keyboardType: TextInputType.number,
                      decoration: const InputDecoration(
                        labelText: 'Allocation Percentage (%)',
                      ),
                    ),
                    const SizedBox(height: 10),
                    TextField(
                      controller: daysCtrl,
                      keyboardType: TextInputType.number,
                      decoration: const InputDecoration(
                        labelText: 'Working Days (optional)',
                      ),
                    ),
                    const SizedBox(height: 10),
                    TextField(
                      controller: noteCtrl,
                      decoration: const InputDecoration(labelText: 'Notes'),
                    ),
                    if (validationMsg != null) ...[
                      const SizedBox(height: 8),
                      Text(
                        validationMsg!,
                        style: const TextStyle(
                          color: AppColors.crimson,
                          fontSize: 12,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.of(ctx).pop(),
                  child: const Text('Cancel'),
                ),
                ElevatedButton(
                  onPressed: () async {
                    final pct = double.tryParse(pctCtrl.text.trim()) ?? 0;
                    if (pct <= 0 || pct > 100) {
                      setModalState(
                        () =>
                            validationMsg =
                                'Percentage must be between 1 and 100.',
                      );
                      return;
                    }
                    final existingPct = (byUser[selectedUserId] ?? [])
                        .fold<double>(0.0, (s, a) => s + a.allocationPct);
                    if (existingPct + pct > 100.01) {
                      setModalState(
                        () =>
                            validationMsg =
                                'Over-allocation blocked: existing ${existingPct.toStringAsFixed(1)}% + ${pct.toStringAsFixed(1)}% exceeds 100%.',
                      );
                      return;
                    }
                    final ok = await ref
                        .read(salaryAllocationProvider.notifier)
                        .saveAllocation({
                          'userId': selectedUserId,
                          'projectId': selectedProjectId,
                          'month': _selectedMonth,
                          'allocationPct': pct,
                          'workingDays':
                              double.tryParse(daysCtrl.text.trim()) ?? 0,
                          'notes': noteCtrl.text.trim(),
                        }, reloadMonth: _selectedMonth);
                    if (ctx.mounted) {
                      Navigator.of(ctx).pop();
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(
                          content: Text(
                            ok
                                ? 'Allocation saved.'
                                : 'Could not save allocation.',
                          ),
                        ),
                      );
                    }
                  },
                  child: const Text('Save'),
                ),
              ],
            );
          },
        );
      },
    );
  }
}
