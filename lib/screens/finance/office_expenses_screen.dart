import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../core/constants/app_colors.dart';
import '../../core/routing/route_paths.dart';
import '../../core/utils/currency_formatter.dart';
import '../../core/widgets/erp_ui_widgets.dart';
import '../../models/expense_model.dart';
import '../../state/auth_provider.dart';
import '../../state/company_config_provider.dart';
import '../../state/expense_provider.dart';
import '../../state/finance_erp_provider.dart';

/// Office & Administration Expenses (`04-finance` F1–F9).
/// Enforces 8 KPIs, 7 tabs, `Approval != Payment` tracking, and post-approval lock.
class OfficeExpensesScreen extends ConsumerStatefulWidget {
  const OfficeExpensesScreen({super.key});

  @override
  ConsumerState<OfficeExpensesScreen> createState() =>
      _OfficeExpensesScreenState();
}

class _OfficeExpensesScreenState extends ConsumerState<OfficeExpensesScreen> {
  int _tab = 0;
  String _period = 'monthly';

  static const _tabs = [
    'Overview',
    'Expense Records',
    'Add Expense',
    'Approvals',
    'Payments',
    'Budget vs Actual',
    'Reports',
  ];

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _reload());
  }

  void _reload() {
    ref.read(officeExpenseAnalyticsProvider.notifier).fetch(period: _period);
    ref.read(expenseProvider.notifier).fetchExpenses(force: true);
  }

  @override
  Widget build(BuildContext context) {
    final config = ref.watch(companyConfigProvider);
    final currency = config.currencyCode;
    final role = ref.watch(authProvider.select((s) => s.currentUser?.role));
    final analyticsState = ref.watch(officeExpenseAnalyticsProvider);
    final a = analyticsState.data;
    final expenses = ref.watch(expenseProvider);
    final canRecordPayment = role?.isFinanceStaff ?? false;

    final pendingExpenses =
        expenses.where((e) => e.status == ExpenseStatus.pending).toList();
    final approvedExpenses =
        expenses.where((e) => e.status == ExpenseStatus.approved).toList();

    return ErpModuleScaffold(
      title: 'Office & Admin Expenses',
      subtitle: 'Finance & Accounts • Approval ≠ Payment',
      currentRoute: RoutePaths.officeExpenses,
      floatingActionButton: FloatingActionButton.extended(
        backgroundColor: AppColors.primary,
        foregroundColor: Colors.white,
        onPressed: () => context.push(RoutePaths.submitExpense),
        icon: const Icon(Icons.add_rounded),
        label: const Text('Add Expense'),
      ),
      body: RefreshIndicator(
        onRefresh: () async => _reload(),
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 96),
          children: [
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children:
                    ['daily', 'weekly', 'monthly', 'yearly'].map((p) {
                      return Padding(
                        padding: const EdgeInsets.only(right: 8),
                        child: ChoiceChip(
                          selected: _period == p,
                          label: Text(p[0].toUpperCase() + p.substring(1)),
                          onSelected: (_) {
                            setState(() => _period = p);
                            _reload();
                          },
                        ),
                      );
                    }).toList(),
              ),
            ),
            const SizedBox(height: 10),

            ErpKpiGrid(
              cards: [
                ErpKpiCard(
                  label: 'Total Expenses',
                  value: CurrencyFormatter.format(
                    a.totalExpenses > 0
                        ? a.totalExpenses
                        : expenses.fold(0.0, (s, e) => s + e.amount),
                    currency: currency,
                    compact: true,
                  ),
                  icon: Icons.receipt_long_outlined,
                ),
                ErpKpiCard(
                  label: 'Office Overhead',
                  value: CurrencyFormatter.format(
                    a.officeOverhead,
                    currency: currency,
                    compact: true,
                  ),
                  icon: Icons.business_outlined,
                  accentColor: AppColors.statusInfoText,
                  iconBgColor: AppColors.statusInfoBg,
                ),
                ErpKpiCard(
                  label: 'Project Expenses',
                  value: CurrencyFormatter.format(
                    a.projectExpenses,
                    currency: currency,
                    compact: true,
                  ),
                  icon: Icons.folder_outlined,
                ),
                ErpKpiCard(
                  label: 'Total Input VAT',
                  value: CurrencyFormatter.format(
                    a.totalInputVat,
                    currency: currency,
                    compact: true,
                  ),
                  icon: Icons.percent_rounded,
                  accentColor: AppColors.statusPendingText,
                  iconBgColor: AppColors.statusPendingBg,
                ),
                ErpKpiCard(
                  label: 'Transactions',
                  value:
                      '${a.transactionsCount > 0 ? a.transactionsCount : expenses.length}',
                  icon: Icons.swap_vert_rounded,
                ),
                ErpKpiCard(
                  label: 'Pending Approval',
                  value:
                      '${a.pendingCount > 0 ? a.pendingCount : pendingExpenses.length}',
                  icon: Icons.hourglass_bottom_rounded,
                  accentColor: AppColors.statusPendingText,
                  iconBgColor: AppColors.statusPendingBg,
                ),
                ErpKpiCard(
                  label: 'Approved (Unpaid)',
                  value: '${a.approvedUnpaidCount}',
                  icon: Icons.verified_outlined,
                  accentColor: AppColors.statusInfoText,
                  iconBgColor: AppColors.statusInfoBg,
                ),
                ErpKpiCard(
                  label: 'Paid',
                  value: '${a.paidCount}',
                  icon: Icons.check_circle_outline_rounded,
                  accentColor: AppColors.statusApprovedText,
                  iconBgColor: AppColors.statusApprovedBg,
                ),
              ],
            ),
            const SizedBox(height: 10),
            ErpPillTabBar(
              tabs: _tabs,
              selectedIndex: _tab,
              onChanged: (i) => setState(() => _tab = i),
            ),
            const SizedBox(height: 10),

            if (_tab == 0)
              ErpSectionCard(
                title: 'Expense Breakdown by Category',
                icon: Icons.pie_chart_outline_rounded,
                child:
                    a.byCategory.isEmpty
                        ? const Text(
                          'Category analytics load live from GET /api/v1/expenses/analytics.',
                        )
                        : Column(
                          children:
                              a.byCategory.entries
                                  .map(
                                    (e) => ListTile(
                                      dense: true,
                                      contentPadding: EdgeInsets.zero,
                                      title: Text(e.key),
                                      trailing: Text(
                                        CurrencyFormatter.format(
                                          e.value,
                                          currency: currency,
                                        ),
                                        style: const TextStyle(
                                          fontWeight: FontWeight.w700,
                                        ),
                                      ),
                                    ),
                                  )
                                  .toList(),
                        ),
              )
            else if (_tab == 1 || _tab == 3)
              ErpSectionCard(
                title:
                    _tab == 3
                        ? 'Pending Approval (${pendingExpenses.length})'
                        : 'Expense Records (${expenses.length})',
                icon: Icons.list_alt_rounded,
                child:
                    (_tab == 3 ? pendingExpenses : expenses).isEmpty
                        ? const Text('No expenses found.')
                        : Column(
                          children:
                              (_tab == 3 ? pendingExpenses : expenses)
                                  .take(20)
                                  .map(
                                    (e) => ListTile(
                                      dense: true,
                                      contentPadding: EdgeInsets.zero,
                                      title: Text(e.note.isNotEmpty ? e.note : e.categoryName),
                                      subtitle: Text(
                                        '${e.categoryName} • ${e.employeeName}',
                                      ),
                                      trailing: Column(
                                        mainAxisAlignment:
                                            MainAxisAlignment.center,
                                        crossAxisAlignment:
                                            CrossAxisAlignment.end,
                                        children: [
                                          Text(
                                            CurrencyFormatter.format(
                                              e.amount,
                                              currency: currency,
                                            ),
                                            style: const TextStyle(
                                              fontWeight: FontWeight.w700,
                                              fontSize: 12,
                                            ),
                                          ),
                                          ErpStatusChip(label: e.status.name),
                                        ],
                                      ),
                                      onTap:
                                          () => context.push(
                                            RoutePaths.expenseDetail(e.id),
                                          ),
                                    ),
                                  )
                                  .toList(),
                        ),
              )
            else if (_tab == 2)
              ErpSectionCard(
                title: 'Add New Expense Claim',
                icon: Icons.add_box_outlined,
                child: ElevatedButton.icon(
                  onPressed: () => context.push(RoutePaths.submitExpense),
                  icon: const Icon(Icons.add_rounded),
                  label: const Text('Open Expense Entry Form'),
                ),
              )
            else if (_tab == 4)
              ErpSectionCard(
                title: 'Approved Expenses — Record Payment',
                subtitle: 'Approval authorizes liability; payment updates cash/bank.',
                icon: Icons.payments_outlined,
                child:
                    approvedExpenses.isEmpty
                        ? const Text('No approved expenses awaiting payment.')
                        : Column(
                          children:
                              approvedExpenses
                                  .map(
                                    (e) => ListTile(
                                      contentPadding: EdgeInsets.zero,
                                      title: Text(e.note.isNotEmpty ? e.note : e.categoryName),
                                      subtitle: Text(
                                        CurrencyFormatter.format(
                                          e.amount,
                                          currency: currency,
                                        ),
                                      ),
                                      trailing:
                                          canRecordPayment
                                              ? OutlinedButton(
                                                onPressed:
                                                    () => _openPaymentDialog(
                                                      context,
                                                      e,
                                                    ),
                                                child: const Text('Pay'),
                                              )
                                              : const ErpStatusChip(
                                                label: 'Approved',
                                              ),
                                    ),
                                  )
                                  .toList(),
                        ),
              )
            else if (_tab == 5)
              ErpSectionCard(
                title: 'Budget vs Actual (${a.budgets.length})',
                icon: Icons.bar_chart_rounded,
                child:
                    a.budgets.isEmpty
                        ? const Text(
                          'No category budgets configured yet (GET /api/v1/expenses/budgets).',
                        )
                        : Column(
                          children:
                              a.budgets
                                  .map(
                                    (b) => ListTile(
                                      dense: true,
                                      contentPadding: EdgeInsets.zero,
                                      title: Text(
                                        (b['category'] ?? b['name'] ?? 'Budget')
                                            .toString(),
                                      ),
                                      trailing: Text(
                                        CurrencyFormatter.format(
                                          double.tryParse(
                                                '${b['amount'] ?? b['limit'] ?? 0}',
                                              ) ??
                                              0,
                                          currency: currency,
                                        ),
                                      ),
                                    ),
                                  )
                                  .toList(),
                        ),
              )
            else
              ErpSectionCard(
                title: 'Expense Reports',
                icon: Icons.analytics_outlined,
                child: ElevatedButton.icon(
                  onPressed: () => context.push(RoutePaths.reports),
                  icon: const Icon(Icons.download_outlined),
                  label: const Text('Open Reports Center'),
                ),
              ),
          ],
        ),
      ),
    );
  }

  Future<void> _openPaymentDialog(
    BuildContext context,
    ExpenseModel expense,
  ) async {
    final refCtrl = TextEditingController();
    final amtCtrl = TextEditingController(
      text: expense.amount.toStringAsFixed(0),
    );
    await showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Record Disbursement Payment'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: amtCtrl,
              keyboardType: TextInputType.number,
              decoration: const InputDecoration(labelText: 'Paid Amount (৳)'),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: refCtrl,
              decoration: const InputDecoration(
                labelText: 'Bank / Voucher Reference',
              ),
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
              final amt = double.tryParse(amtCtrl.text.trim()) ?? 0;
              if (amt <= 0) return;
              await ref
                  .read(officeExpenseAnalyticsProvider.notifier)
                  .recordPayment(expense.id, {
                    'paidAmount': amt,
                    'paymentReference': refCtrl.text.trim(),
                    'paymentStatus':
                        amt >= expense.amount ? 'paid' : 'partial',
                  });
              if (ctx.mounted) Navigator.of(ctx).pop();
            },
            child: const Text('Record Payment'),
          ),
        ],
      ),
    );
  }
}
