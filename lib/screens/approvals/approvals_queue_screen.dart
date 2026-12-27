import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../core/constants/app_colors.dart';
import '../../core/routing/route_paths.dart';
import '../../core/utils/currency_formatter.dart';
import '../../core/widgets/erp_ui_widgets.dart';
import '../../models/admin_erp_models.dart';
import '../../models/expense_model.dart';
import '../../models/user_role.dart';
import '../../state/admin_erp_provider.dart';
import '../../state/auth_provider.dart';
import '../../state/company_config_provider.dart';
import '../../state/expense_provider.dart';

/// Unified Central Approvals & Authorization screen (`03-admin/slide-39,40`).
/// Enforces:
/// - 8 Category Filter Tabs
/// - 5 Decision Actions (`Approve`, `Reject` w/ reason, `Return for Correction`,
///   `Delegate`, `Mark Emergency`)
/// - Strict Self-Approval Prohibition
/// - Explicit `Approval ≠ Payment` separation
/// - Admin Approval Threshold Rules modal
class ApprovalsQueueScreen extends ConsumerStatefulWidget {
  const ApprovalsQueueScreen({super.key});

  @override
  ConsumerState<ApprovalsQueueScreen> createState() =>
      _ApprovalsQueueScreenState();
}

class _ApprovalsQueueScreenState extends ConsumerState<ApprovalsQueueScreen> {
  String _category = 'all';
  int _detailTab = 0;

  static const _categories = [
    ('all', 'All Requests'),
    ('attendance', 'Attendance'),
    ('leave', 'Leave'),
    ('expense', 'Expenditure'),
    ('equipment', 'Equipment'),
    ('advance', 'Employee Advances'),
    ('payroll', 'Payroll'),
    ('emergency', 'Emergency'),
  ];

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _reload());
  }

  void _reload() {
    ref.read(centralApprovalsProvider.notifier).fetchApprovals();
    ref.read(expenseProvider.notifier).fetchExpenses(force: true);
  }

  @override
  Widget build(BuildContext context) {
    final user = ref.watch(authProvider.select((s) => s.currentUser));
    final role = user?.role ?? UserRole.projectMember;
    final isEmp = role == UserRole.projectMember;
    final config = ref.watch(companyConfigProvider);
    final currency = config.currencyCode;
    final central = ref.watch(centralApprovalsProvider);
    final expenses = ref.watch(expenseProvider);

    // Combine server central queue + any pending local expenses when server queue is empty
    final combined = <CentralApprovalItemModel>[
      ...central.items,
      if (central.items.isEmpty)
        ...expenses
            .where((e) => e.status == ExpenseStatus.pending)
            .map(
              (e) => CentralApprovalItemModel(
                id: e.id,
                moduleKey: 'expense',
                title: e.note.isNotEmpty ? e.note : e.categoryName,
                requesterId: e.employeeId,
                requesterName: e.employeeName,
                amount: e.amount,
                status: e.status.name,
                evidenceUrls: e.receiptPhotoUrls,
              ),
            ),
    ];

    final scoped =
        isEmp && user != null
            ? combined.where((i) => i.requesterId == user.id).toList()
            : combined;

    final filtered =
        _category == 'all'
            ? scoped
            : (_category == 'emergency'
                ? scoped.where((i) => i.isEmergency).toList()
                : scoped
                    .where((i) => i.moduleKey.toLowerCase().contains(_category))
                    .toList());

    final selected =
        filtered.isEmpty
            ? null
            : (filtered.where((i) => i.id == central.selectedId).firstOrNull ??
                filtered.first);

    return ErpModuleScaffold(
      title:
          isEmp ? 'My Approvals & Requests' : 'Approvals & Authorization',
      subtitle: 'Administration • Approval ≠ Payment',
      currentRoute: RoutePaths.approvalsQueue,
      extraActions: [
        if (role.isAdmin)
          IconButton(
            tooltip: 'Approval Threshold Rules',
            icon: const Icon(Icons.tune_rounded),
            onPressed: () => _openRulesSheet(context, central.rules),
          ),
      ],
      body: RefreshIndicator(
        onRefresh: () async => _reload(),
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 28),
          children: [
            ErpKpiGrid(
              cards:
                  isEmp
                      ? [
                        ErpKpiCard(
                          label: 'My Pending Approvals',
                          value:
                              '${scoped.where((i) => i.status == 'pending').length}',
                          icon: Icons.hourglass_bottom_rounded,
                        ),
                        ErpKpiCard(
                          label: 'Approved',
                          value:
                              '${scoped.where((i) => i.status == 'approved').length}',
                          icon: Icons.check_circle_outline_rounded,
                          accentColor: AppColors.statusApprovedText,
                          iconBgColor: AppColors.statusApprovedBg,
                        ),
                        ErpKpiCard(
                          label: 'Returned for Correction',
                          value:
                              '${scoped.where((i) => i.status.contains('return')).length}',
                          icon: Icons.undo_rounded,
                          accentColor: AppColors.statusPendingText,
                          iconBgColor: AppColors.statusPendingBg,
                        ),
                        ErpKpiCard(
                          label: 'Rejected',
                          value:
                              '${scoped.where((i) => i.status == 'rejected').length}',
                          icon: Icons.cancel_outlined,
                          accentColor: AppColors.statusRejectedText,
                          iconBgColor: AppColors.statusRejectedBg,
                        ),
                      ]
                      : [
                        ErpKpiCard(
                          label: 'Pending Requests',
                          value:
                              '${scoped.where((i) => i.status == 'pending').length}',
                          icon: Icons.hourglass_bottom_rounded,
                        ),
                        ErpKpiCard(
                          label: 'Approved Today',
                          value:
                              '${scoped.where((i) => i.status == 'approved').length}',
                          icon: Icons.verified_outlined,
                          accentColor: AppColors.statusApprovedText,
                          iconBgColor: AppColors.statusApprovedBg,
                        ),
                        ErpKpiCard(
                          label: 'Returned for Correction',
                          value:
                              '${scoped.where((i) => i.status.contains('return')).length}',
                          icon: Icons.undo_rounded,
                          accentColor: AppColors.statusPendingText,
                          iconBgColor: AppColors.statusPendingBg,
                        ),
                        ErpKpiCard(
                          label: 'Rejected',
                          value:
                              '${scoped.where((i) => i.status == 'rejected').length}',
                          icon: Icons.cancel_outlined,
                          accentColor: AppColors.statusRejectedText,
                          iconBgColor: AppColors.statusRejectedBg,
                        ),
                        ErpKpiCard(
                          label: 'Emergency Approvals',
                          value:
                              '${scoped.where((i) => i.isEmergency).length}',
                          icon: Icons.priority_high_rounded,
                          accentColor: AppColors.statusRejectedText,
                          iconBgColor: AppColors.statusRejectedBg,
                        ),
                        ErpKpiCard(
                          label: 'Delegated Approvals',
                          value:
                              '${scoped.where((i) => i.status.contains('delegat')).length}',
                          icon: Icons.swap_horiz_rounded,
                          accentColor: AppColors.statusInfoText,
                          iconBgColor: AppColors.statusInfoBg,
                        ),
                      ],
            ),
            const SizedBox(height: 10),

            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children:
                    _categories.map((c) {
                      return Padding(
                        padding: const EdgeInsets.only(right: 8),
                        child: ChoiceChip(
                          selected: _category == c.$1,
                          label: Text(c.$2),
                          onSelected: (_) => setState(() => _category = c.$1),
                        ),
                      );
                    }).toList(),
              ),
            ),
            const SizedBox(height: 12),

            ErpStateWrapper(
              isLoading: central.isLoading && combined.isEmpty,
              error: combined.isEmpty ? central.error : null,
              isEmpty: filtered.isEmpty,
              onRetry: _reload,
              emptyTitle: 'No approval requests in this queue',
              emptySubtitle:
                  'Requests load live from GET /api/v1/erp/approvals.',
              emptyIcon: Icons.fact_check_outlined,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  ErpSectionCard(
                    title: 'Approval Queue (${filtered.length})',
                    icon: Icons.inbox_rounded,
                    child: Column(
                      children:
                          filtered.map((item) {
                            final isSel = selected?.id == item.id;
                            return Container(
                              margin: const EdgeInsets.only(bottom: 8),
                              decoration: BoxDecoration(
                                color:
                                    isSel
                                        ? AppColors.selectedRow
                                        : AppColors.getSurface(context),
                                borderRadius: BorderRadius.circular(12),
                                border: Border.all(
                                  color:
                                      isSel
                                          ? AppColors.primary
                                          : AppColors.getBorder(context),
                                ),
                              ),
                              child: ListTile(
                                onTap:
                                    () => ref
                                        .read(centralApprovalsProvider.notifier)
                                        .select(item.id),
                                title: Text(
                                  item.title,
                                  softWrap: true,
                                  style: const TextStyle(
                                    fontWeight: FontWeight.w700,
                                    fontSize: 13.5,
                                  ),
                                ),
                                subtitle: Text(
                                  '${item.moduleKey.toUpperCase()} • ${item.requesterName}${item.amount > 0 ? ' • ${CurrencyFormatter.format(item.amount, currency: currency)}' : ''}',
                                ),
                                trailing: ErpStatusChip(label: item.status),
                              ),
                            );
                          }).toList(),
                    ),
                  ),
                  if (selected != null) ...[
                    const SizedBox(height: 12),
                    _buildInspector(
                      context,
                      selected,
                      currency: currency,
                      isEmp: isEmp,
                      isSelf: user?.id == selected.requesterId,
                      canDecide: !isEmp && role != UserRole.viewer,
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

  Widget _buildInspector(
    BuildContext context,
    CentralApprovalItemModel item, {
    required String currency,
    required bool isEmp,
    required bool isSelf,
    required bool canDecide,
  }) {
    return ErpSectionCard(
      title: 'Request Details — ${item.requestCode.isNotEmpty ? item.requestCode : item.moduleKey.toUpperCase()}',
      subtitle: 'Approval status: ${item.status} • Payment: ${item.paymentStatus}',
      icon: Icons.fact_check_outlined,
      trailing: ErpStatusChip(label: item.priority),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          ErpPillTabBar(
            tabs: const ['Overview', 'Evidence', 'Approval Flow', 'History'],
            selectedIndex: _detailTab,
            onChanged: (i) => setState(() => _detailTab = i),
          ),
          const SizedBox(height: 10),
          if (_detailTab == 0) ...[
            Text(
              'Requester: ${item.requesterName.isNotEmpty ? item.requesterName : '—'}',
              style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
            ),
            if (item.amount > 0)
              Text(
                'Amount: ${CurrencyFormatter.format(item.amount, currency: currency)}',
                style: const TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w700,
                ),
              ),
            const SizedBox(height: 6),
            const ErpStatusChip(
              label: 'Note: Approval authorizes liability — it does not mark cash/bank as paid.',
              tone: ErpStatusTone.info,
            ),
            if (canDecide) ...[
              const SizedBox(height: 12),
              if (isSelf)
                const Text(
                  'Self-Approval Blocked: You cannot approve your own submitted request.',
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    color: AppColors.crimson,
                  ),
                )
              else
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    ElevatedButton.icon(
                      onPressed: () => _executeDecision(context, item, 'approve'),
                      icon: const Icon(Icons.check_rounded, size: 17),
                      label: const Text('Approve'),
                    ),
                    OutlinedButton.icon(
                      onPressed: () => _executeDecision(context, item, 'reject'),
                      icon: const Icon(Icons.close_rounded, size: 17),
                      label: const Text('Reject'),
                    ),
                    OutlinedButton.icon(
                      onPressed:
                          () => _executeDecision(
                            context,
                            item,
                            'return_for_correction',
                          ),
                      icon: const Icon(Icons.undo_rounded, size: 17),
                      label: const Text('Return'),
                    ),
                    OutlinedButton.icon(
                      onPressed:
                          () => _executeDecision(context, item, 'delegate'),
                      icon: const Icon(Icons.swap_horiz_rounded, size: 17),
                      label: const Text('Delegate'),
                    ),
                    OutlinedButton.icon(
                      onPressed:
                          () =>
                              _executeDecision(context, item, 'mark_emergency'),
                      icon: const Icon(Icons.priority_high_rounded, size: 17),
                      label: const Text('Emergency'),
                    ),
                  ],
                ),
            ],
            if (item.moduleKey == 'expense') ...[
              const SizedBox(height: 8),
              TextButton.icon(
                onPressed:
                    () => context.push(RoutePaths.expenseDetail(item.id)),
                icon: const Icon(Icons.open_in_new_rounded, size: 16),
                label: const Text('Open Source Expense'),
              ),
            ],
          ] else if (_detailTab == 1) ...[
            if (item.evidenceUrls.isEmpty)
              const Text('No evidence attachments uploaded.')
            else
              ...item.evidenceUrls.map(
                (u) => ListTile(
                  dense: true,
                  leading: const Icon(Icons.attachment_rounded),
                  title: Text(u),
                ),
              ),
          ] else if (_detailTab == 2) ...[
            Text('Current Stage: ${item.currentStage}'),
            ...item.approvalFlow.map(
              (s) => Padding(
                padding: const EdgeInsets.only(top: 6),
                child: Text(
                  '• ${s['stage'] ?? ''} — ${s['role'] ?? ''} (${s['status'] ?? 'pending'})',
                ),
              ),
            ),
          ] else ...[
            if (item.history.isEmpty)
              const Text('No decision audit entries yet.')
            else
              ...item.history.map(
                (h) => ListTile(
                  dense: true,
                  contentPadding: EdgeInsets.zero,
                  title: Text((h['action'] ?? '').toString()),
                  subtitle: Text((h['remarks'] ?? '').toString()),
                ),
              ),
          ],
        ],
      ),
    );
  }

  Future<void> _executeDecision(
    BuildContext context,
    CentralApprovalItemModel item,
    String action,
  ) async {
    final remarksCtrl = TextEditingController();
    final needsRemarks =
        action == 'reject' ||
        action == 'return_for_correction' ||
        action == 'mark_emergency';
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('Confirm ${action.replaceAll('_', ' ')}'),
        content: TextField(
          controller: remarksCtrl,
          maxLines: 3,
          decoration: InputDecoration(
            labelText:
                needsRemarks ? 'Remarks / Reason (Required)' : 'Remarks',
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () {
              if (needsRemarks && remarksCtrl.text.trim().isEmpty) return;
              Navigator.of(ctx).pop(true);
            },
            child: const Text('Submit'),
          ),
        ],
      ),
    );
    if (confirmed != true) return;
    await ref.read(centralApprovalsProvider.notifier).decide({
      'moduleKey': item.moduleKey,
      'entityId': item.id,
      'action': action,
      'remarks': remarksCtrl.text.trim(),
    });
  }

  void _openRulesSheet(BuildContext context, List<ApprovalRuleModel> rules) {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppColors.getSurface(context),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) => Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Approval Threshold Rules',
              style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
            ),
            const SizedBox(height: 10),
            if (rules.isEmpty)
              const Text(
                'Threshold rules load dynamically from GET /api/v1/erp/approvals.',
              )
            else
              ...rules.map(
                (r) => ListTile(
                  dense: true,
                  contentPadding: EdgeInsets.zero,
                  title: Text('${r.moduleKey.toUpperCase()} — ${r.ruleName}'),
                  subtitle: Text(
                    'Min: ${r.minAmount} • Max: ${r.maxAmount ?? 'Unlimited'}',
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
