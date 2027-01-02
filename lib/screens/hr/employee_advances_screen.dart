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

/// Employee Advances screen (`01-home-hr/slide-49.jpg` & `slide-51.jpg`).
/// Preserves verbatim rule: "Advances are not final expenses until settled and
/// classified (e.g., project expense, field expense, or other approved category)."
class EmployeeAdvancesScreen extends ConsumerStatefulWidget {
  const EmployeeAdvancesScreen({super.key});

  @override
  ConsumerState<EmployeeAdvancesScreen> createState() =>
      _EmployeeAdvancesScreenState();
}

class _EmployeeAdvancesScreenState
    extends ConsumerState<EmployeeAdvancesScreen> {
  String _statusFilter = 'all';
  int _detailTab = 0;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _reload());
  }

  void _reload() {
    ref
        .read(employeeAdvanceProvider.notifier)
        .fetchAdvances(status: _statusFilter == 'all' ? null : _statusFilter);
  }

  @override
  Widget build(BuildContext context) {
    final user = ref.watch(authProvider.select((s) => s.currentUser));
    final role = user?.role ?? UserRole.projectMember;
    final isEmp = role == UserRole.projectMember;
    final canApprove = role.isAdmin || role.isFinanceStaff;
    final config = ref.watch(companyConfigProvider);
    final state = ref.watch(employeeAdvanceProvider);

    final visible =
        isEmp && user != null
            ? state.items.where((a) => a.userId == user.id).toList()
            : state.items;

    final pendingCount =
        visible.where((a) => a.status.toLowerCase() == 'pending').length;
    final approvedCount =
        visible.where((a) => a.status.toLowerCase() == 'approved').length;
    final settledSum = visible.fold<double>(
      0.0,
      (s, a) => s + a.settledAmount,
    );
    final outstandingSum = visible.fold<double>(
      0.0,
      (s, a) => s + a.outstandingAmount,
    );

    final selected =
        visible.isEmpty
            ? null
            : (visible.where((a) => a.id == state.selectedId).firstOrNull ??
                visible.first);

    return ErpModuleScaffold(
      title: 'Employee Advances',
      subtitle: 'HR & Employees',
      currentRoute: RoutePaths.advances,
      showHrQuickAction: true,
      bottomNavIndex: 1,
      floatingActionButton: FloatingActionButton.extended(
        backgroundColor: AppColors.primary,
        foregroundColor: Colors.white,
        onPressed: () => _openRequestAdvanceDialog(context),
        icon: const Icon(Icons.add_rounded),
        label: const Text('New Advance'),
      ),
      body: RefreshIndicator(
        onRefresh: () async => _reload(),
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 96),
          children: [
            // Verbatim client notice from 01-home-hr/slide-49.jpg
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: AppColors.statusPendingBg,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: AppColors.amberBorder),
              ),
              child: const Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Icon(
                    Icons.info_outline_rounded,
                    size: 18,
                    color: AppColors.statusPendingText,
                  ),
                  SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'Advances are not final expenses until settled and classified (e.g., project expense, field expense, or other approved category).',
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: AppColors.statusPendingText,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 12),

            ErpKpiGrid(
              cards:
                  isEmp
                      ? [
                        ErpKpiCard(
                          label: 'Active Advances',
                          value: '${visible.length}',
                          icon: Icons.request_quote_outlined,
                        ),
                        ErpKpiCard(
                          label: 'Settled Amount',
                          value: CurrencyFormatter.format(
                            settledSum,
                            currency: config.currencyCode,
                          ),
                          icon: Icons.check_circle_outline_rounded,
                          accentColor: AppColors.statusApprovedText,
                          iconBgColor: AppColors.statusApprovedBg,
                        ),
                        ErpKpiCard(
                          label: 'Outstanding Balance',
                          value: CurrencyFormatter.format(
                            outstandingSum,
                            currency: config.currencyCode,
                          ),
                          icon: Icons.pending_actions_outlined,
                          accentColor: AppColors.statusPendingText,
                          iconBgColor: AppColors.statusPendingBg,
                        ),
                      ]
                      : [
                        ErpKpiCard(
                          label: 'Total Advances',
                          value: '${visible.length}',
                          icon: Icons.request_quote_outlined,
                        ),
                        ErpKpiCard(
                          label: 'Pending Requests',
                          value: '$pendingCount',
                          icon: Icons.hourglass_bottom_rounded,
                          accentColor: AppColors.statusPendingText,
                          iconBgColor: AppColors.statusPendingBg,
                        ),
                        ErpKpiCard(
                          label: 'Approved Advances',
                          value: '$approvedCount',
                          icon: Icons.verified_outlined,
                          accentColor: AppColors.statusApprovedText,
                          iconBgColor: AppColors.statusApprovedBg,
                        ),
                        ErpKpiCard(
                          label: 'Outstanding Balance',
                          value: CurrencyFormatter.format(
                            outstandingSum,
                            currency: config.currencyCode,
                          ),
                          icon: Icons.account_balance_wallet_outlined,
                          accentColor: AppColors.statusRejectedText,
                          iconBgColor: AppColors.statusRejectedBg,
                        ),
                      ],
            ),
            const SizedBox(height: 10),

            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children:
                    ['all', 'pending', 'approved', 'settled', 'rejected'].map((
                      s,
                    ) {
                      final active = _statusFilter == s;
                      return Padding(
                        padding: const EdgeInsets.only(right: 8),
                        child: ChoiceChip(
                          selected: active,
                          label: Text(
                            s == 'all'
                                ? 'All'
                                : s[0].toUpperCase() + s.substring(1),
                          ),
                          onSelected: (_) {
                            setState(() => _statusFilter = s);
                            _reload();
                          },
                        ),
                      );
                    }).toList(),
              ),
            ),
            const SizedBox(height: 12),

            ErpStateWrapper(
              isLoading: state.isLoading,
              error: state.error,
              isEmpty: visible.isEmpty,
              onRetry: _reload,
              emptyTitle: 'No advance requests yet',
              emptySubtitle:
                  'Tap "New Advance" or connect to GET /api/v1/hr-workflows/advances.',
              emptyIcon: Icons.request_quote_outlined,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  ErpSectionCard(
                    title: 'Advance Requests (${visible.length})',
                    icon: Icons.list_alt_rounded,
                    child: Column(
                      children:
                          visible.map((adv) {
                            final isSelected = selected?.id == adv.id;
                            return Container(
                              margin: const EdgeInsets.only(bottom: 8),
                              decoration: BoxDecoration(
                                color:
                                    isSelected
                                        ? AppColors.selectedRow
                                        : AppColors.getSurface(context),
                                borderRadius: BorderRadius.circular(12),
                                border: Border.all(
                                  color:
                                      isSelected
                                          ? AppColors.primary
                                          : AppColors.getBorder(context),
                                ),
                              ),
                              child: ListTile(
                                onTap:
                                    () => ref
                                        .read(employeeAdvanceProvider.notifier)
                                        .selectAdvance(adv.id),
                                title: Text(
                                  '${adv.advanceCode.isNotEmpty ? adv.advanceCode : 'ADV'} — ${adv.purpose.isNotEmpty ? adv.purpose : 'Advance Request'}',
                                  softWrap: true,
                                  style: const TextStyle(
                                    fontSize: 13.5,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                                subtitle: Padding(
                                  padding: const EdgeInsets.only(top: 4),
                                  child: Text(
                                    '${adv.employeeName.isNotEmpty ? '${adv.employeeName} • ' : ''}Approved: ${CurrencyFormatter.format(adv.amount, currency: config.currencyCode)} • Remaining: ${CurrencyFormatter.format(adv.outstandingAmount, currency: config.currencyCode)}',
                                    softWrap: true,
                                    style: TextStyle(
                                      fontSize: 11.5,
                                      color: AppColors.getTextMuted(context),
                                    ),
                                  ),
                                ),
                                trailing: ErpStatusChip(label: adv.status),
                              ),
                            );
                          }).toList(),
                    ),
                  ),
                  if (selected != null) ...[
                    const SizedBox(height: 12),
                    _buildAdvanceDetail(
                      context,
                      selected,
                      currency: config.currencyCode,
                      canApprove: canApprove,
                      isSelf: user?.id == selected.userId,
                    ),
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildAdvanceDetail(
    BuildContext context,
    EmployeeAdvanceModel adv, {
    required String currency,
    required bool canApprove,
    required bool isSelf,
  }) {
    return ErpSectionCard(
      title:
          'Advance Details — ${adv.advanceCode.isNotEmpty ? adv.advanceCode : adv.id}',
      subtitle: adv.projectName.isNotEmpty ? adv.projectName : adv.department,
      icon: Icons.receipt_long_outlined,
      trailing: ErpStatusChip(label: adv.status),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          ErpPillTabBar(
            tabs: const [
              'Advance & Settlement',
              'Documents',
              'Approval Workflow',
              'History',
            ],
            selectedIndex: _detailTab,
            onChanged: (i) => setState(() => _detailTab = i),
          ),
          const SizedBox(height: 10),
          if (_detailTab == 0) ...[
            _kv('Purpose', adv.purpose),
            _kv(
              'Advance Amount',
              CurrencyFormatter.format(adv.amount, currency: currency),
            ),
            _kv(
              'Settled Amount',
              CurrencyFormatter.format(adv.settledAmount, currency: currency),
            ),
            _kv(
              'Outstanding Balance',
              CurrencyFormatter.format(
                adv.outstandingAmount,
                currency: currency,
              ),
            ),
            if (adv.dueDate.isNotEmpty) _kv('Due Date', adv.dueDate),
            const SizedBox(height: 12),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                if (canApprove &&
                    !isSelf &&
                    adv.status.toLowerCase() == 'pending') ...[
                  ElevatedButton.icon(
                    onPressed: () => _decide(adv, 'approved'),
                    icon: const Icon(Icons.check_rounded, size: 17),
                    label: const Text('Approve'),
                  ),
                  OutlinedButton.icon(
                    onPressed: () => _decide(adv, 'rejected'),
                    icon: const Icon(Icons.close_rounded, size: 17),
                    label: const Text('Reject'),
                  ),
                ],
                if (adv.outstandingAmount > 0 &&
                    adv.status.toLowerCase() == 'approved')
                  ElevatedButton.icon(
                    onPressed: () => _openSettlementDialog(context, adv),
                    icon: const Icon(Icons.fact_check_outlined, size: 17),
                    label: const Text('Settle Advance'),
                  ),
              ],
            ),
          ] else if (_detailTab == 1) ...[
            if (adv.documents.isEmpty)
              const Text('No supporting documents uploaded yet.')
            else
              ...adv.documents.map(
                (d) => ListTile(
                  dense: true,
                  leading: const Icon(Icons.insert_drive_file_outlined),
                  title: Text((d['name'] ?? d['url'] ?? 'Document').toString()),
                ),
              ),
          ] else if (_detailTab == 2) ...[
            const Text(
              'Workflow: Requested → Line Manager → Finance Approval → Settlement',
              style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600),
            ),
            const SizedBox(height: 8),
            ...adv.approvalTimeline.map(
              (t) => Padding(
                padding: const EdgeInsets.only(bottom: 6),
                child: Text(
                  '• ${t['stage'] ?? t['action'] ?? ''} — ${t['status'] ?? ''} (${t['actor'] ?? ''})',
                  style: const TextStyle(fontSize: 12),
                ),
              ),
            ),
          ] else ...[
            if (adv.settlements.isEmpty)
              const Text('No settlement history entries yet.')
            else
              ...adv.settlements.map(
                (s) => ListTile(
                  dense: true,
                  leading: const Icon(Icons.history_rounded),
                  title: Text(
                    (s['settlement_action'] ?? s['type'] ?? 'Settlement')
                        .toString(),
                  ),
                  subtitle: Text((s['remarks'] ?? '').toString()),
                  trailing: Text(
                    CurrencyFormatter.format(
                      double.tryParse('${s['amount'] ?? 0}') ?? 0,
                      currency: currency,
                    ),
                  ),
                ),
              ),
          ],
        ],
      ),
    );
  }

  Widget _kv(String k, String v) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 140,
            child: Text(
              k,
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w600,
                color: AppColors.getTextMuted(context),
              ),
            ),
          ),
          Expanded(
            child: Text(
              v.isNotEmpty ? v : '—',
              softWrap: true,
              style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600),
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _decide(EmployeeAdvanceModel adv, String decision) async {
    final ok = await ref
        .read(employeeAdvanceProvider.notifier)
        .decideAdvance(adv.id, {'status': decision});
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          ok ? 'Advance marked $decision.' : 'Action failed.',
        ),
      ),
    );
  }

  Future<void> _openRequestAdvanceDialog(BuildContext context) async {
    final projects = ref.read(projectProvider);
    final amountCtrl = TextEditingController();
    final purposeCtrl = TextEditingController();
    String? projectId = projects.isNotEmpty ? projects.first.id : null;
    DateTime dueDate = DateTime.now().add(const Duration(days: 14));

    await showDialog<void>(
      context: context,
      builder: (ctx) {
        return StatefulBuilder(
          builder: (ctx, setModalState) {
            return AlertDialog(
              title: const Text('Request Employee Advance'),
              content: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    DropdownButtonFormField<String?>(
                      initialValue: projectId,
                      decoration: const InputDecoration(labelText: 'Project'),
                      items: [
                        const DropdownMenuItem<String?>(
                          value: null,
                          child: Text('General / Office'),
                        ),
                        ...projects.map(
                          (p) => DropdownMenuItem<String?>(
                            value: p.id,
                            child: Text(p.name),
                          ),
                        ),
                      ],
                      onChanged: (v) => setModalState(() => projectId = v),
                    ),
                    const SizedBox(height: 10),
                    TextField(
                      controller: amountCtrl,
                      keyboardType: TextInputType.number,
                      decoration: const InputDecoration(
                        labelText: 'Requested Amount (৳)',
                      ),
                    ),
                    const SizedBox(height: 10),
                    TextField(
                      controller: purposeCtrl,
                      maxLines: 2,
                      decoration: const InputDecoration(labelText: 'Purpose'),
                    ),
                    const SizedBox(height: 10),
                    ListTile(
                      contentPadding: EdgeInsets.zero,
                      title: const Text('Settlement Due Date'),
                      subtitle: Text(DateFormat('dd MMM yyyy').format(dueDate)),
                      trailing: const Icon(Icons.calendar_today_rounded),
                      onTap: () async {
                        final picked = await showDatePicker(
                          context: ctx,
                          initialDate: dueDate,
                          firstDate: DateTime.now(),
                          lastDate: DateTime.now().add(
                            const Duration(days: 365),
                          ),
                        );
                        if (picked != null) {
                          setModalState(() => dueDate = picked);
                        }
                      },
                    ),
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
                    final amount = double.tryParse(amountCtrl.text.trim()) ?? 0;
                    if (amount <= 0 || purposeCtrl.text.trim().isEmpty) return;
                    final ok = await ref
                        .read(employeeAdvanceProvider.notifier)
                        .createAdvance({
                          'projectId': projectId,
                          'amount': amount,
                          'purpose': purposeCtrl.text.trim(),
                          'dueDate': DateFormat('yyyy-MM-dd').format(dueDate),
                        });
                    if (ctx.mounted) {
                      Navigator.of(ctx).pop();
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(
                          content: Text(
                            ok
                                ? 'Advance request submitted.'
                                : 'Could not submit advance request.',
                          ),
                        ),
                      );
                    }
                  },
                  child: const Text('Submit'),
                ),
              ],
            );
          },
        );
      },
    );
  }

  /// 4 canonical settlement outcomes (01-home-hr/slide-49, SRS FR-02.7).
  Future<void> _openSettlementDialog(
    BuildContext context,
    EmployeeAdvanceModel adv,
  ) async {
    String outcome = 'full_expense_settlement';
    final amountCtrl = TextEditingController(
      text: adv.outstandingAmount.toStringAsFixed(0),
    );
    final remarksCtrl = TextEditingController();

    const outcomes = [
      ('full_expense_settlement', 'Full Expense Settlement'),
      ('expense_plus_cash_refund', 'Expense + Cash Refund'),
      ('salary_deduction', 'Salary Deduction'),
      ('carry_forward_partial', 'Carry Forward / Partial'),
    ];

    await showDialog<void>(
      context: context,
      builder: (ctx) {
        return StatefulBuilder(
          builder: (ctx, setModalState) {
            return AlertDialog(
              title: const Text('Settle Advance'),
              content: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    ...outcomes.map(
                      (o) => RadioListTile<String>(
                        dense: true,
                        contentPadding: EdgeInsets.zero,
                        value: o.$1,
                        groupValue: outcome,
                        title: Text(o.$2, style: const TextStyle(fontSize: 13)),
                        onChanged: (v) {
                          if (v != null) setModalState(() => outcome = v);
                        },
                      ),
                    ),
                    const SizedBox(height: 8),
                    TextField(
                      controller: amountCtrl,
                      keyboardType: TextInputType.number,
                      decoration: const InputDecoration(
                        labelText: 'Settlement Amount (৳)',
                      ),
                    ),
                    const SizedBox(height: 8),
                    TextField(
                      controller: remarksCtrl,
                      maxLines: 2,
                      decoration: const InputDecoration(
                        labelText: 'Remarks / Voucher Reference',
                      ),
                    ),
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
                    final amt = double.tryParse(amountCtrl.text.trim()) ?? 0;
                    if (amt <= 0) return;
                    final ok = await ref
                        .read(employeeAdvanceProvider.notifier)
                        .settleAdvance(adv.id, {
                          'settlementAction': outcome,
                          'amount': amt,
                          'remarks': remarksCtrl.text.trim(),
                        });
                    if (ctx.mounted) {
                      Navigator.of(ctx).pop();
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(
                          content: Text(
                            ok
                                ? 'Settlement recorded.'
                                : 'Could not record settlement.',
                          ),
                        ),
                      );
                    }
                  },
                  child: const Text('Confirm'),
                ),
              ],
            );
          },
        );
      },
    );
  }
}
