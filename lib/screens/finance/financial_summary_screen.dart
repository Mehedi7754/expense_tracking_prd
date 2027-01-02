import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import '../../core/constants/app_colors.dart';
import '../../core/routing/route_paths.dart';
import '../../core/utils/currency_formatter.dart';
import '../../core/widgets/erp_ui_widgets.dart';
import '../../models/user_role.dart';
import '../../state/auth_provider.dart';
import '../../state/company_config_provider.dart';
import '../../state/finance_erp_provider.dart';

/// Monthly Financial Summary (`04-finance/slide-29.jpg`).
class FinancialSummaryScreen extends ConsumerStatefulWidget {
  const FinancialSummaryScreen({super.key});

  @override
  ConsumerState<FinancialSummaryScreen> createState() =>
      _FinancialSummaryScreenState();
}

class _FinancialSummaryScreenState
    extends ConsumerState<FinancialSummaryScreen> {
  String _month = DateFormat('yyyy-MM').format(DateTime.now());
  int _tab = 0;

  static const _adminTabs = [
    'Income & Expense',
    'Payroll',
    'Invoices',
    'Advances',
    'Depreciation',
    'Reports',
  ];

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _reload());
  }

  void _reload() {
    final role =
        ref.read(authProvider).currentUser?.role ?? UserRole.projectMember;
    ref
        .read(financeSummaryProvider.notifier)
        .fetch(month: _month, employeeSelf: !role.isFinanceStaff);
  }

  void _shiftMonth(int delta) {
    final dt = DateFormat('yyyy-MM').parse(_month);
    setState(
      () => _month = DateFormat('yyyy-MM').format(
        DateTime(dt.year, dt.month + delta, 1),
      ),
    );
    _reload();
  }

  @override
  Widget build(BuildContext context) {
    final role =
        ref.watch(authProvider.select((s) => s.currentUser?.role)) ??
        UserRole.projectMember;
    final isAdminFinance = role.isFinanceStaff;
    final config = ref.watch(companyConfigProvider);
    final currency = config.currencyCode;
    final state = ref.watch(financeSummaryProvider);
    final d = state.data;
    final label = DateFormat(
      'MMMM yyyy',
    ).format(DateFormat('yyyy-MM').parse(_month));
    final isLocked = d.periodStatus.toLowerCase() == 'locked';

    return ErpModuleScaffold(
      title:
          isAdminFinance
              ? 'Monthly Financial Summary'
              : 'My Financial Summary',
      subtitle: 'Finance & Accounts • $label',
      currentRoute: RoutePaths.financeSummary,
      body: RefreshIndicator(
        onRefresh: () async => _reload(),
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 28),
          children: [
            Container(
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
                  Column(
                    children: [
                      Text(
                        label,
                        style: const TextStyle(
                          fontSize: 14.5,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      if (isAdminFinance)
                        ErpStatusChip(label: d.periodStatus.toUpperCase()),
                    ],
                  ),
                  IconButton(
                    onPressed: () => _shiftMonth(1),
                    icon: const Icon(Icons.chevron_right_rounded),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 12),

            if (isAdminFinance && role.canLockAccountingPeriod) ...[
              SizedBox(
                width: double.infinity,
                child: OutlinedButton.icon(
                  onPressed:
                      () => ref
                          .read(financeSummaryProvider.notifier)
                          .toggleLock(_month, unlock: isLocked),
                  icon: Icon(
                    isLocked ? Icons.lock_open_rounded : Icons.lock_outline_rounded,
                    size: 18,
                  ),
                  label: Text(
                    isLocked
                        ? 'Unlock Accounting Month'
                        : 'Lock Accounting Month',
                  ),
                ),
              ),
              const SizedBox(height: 12),
            ],

            if (!isAdminFinance)
              ErpKpiGrid(
                cards: [
                  ErpKpiCard(
                    label: 'My Project Cost (YTD)',
                    value: CurrencyFormatter.format(
                      d.myProjectCostYtd,
                      currency: currency,
                      compact: true,
                    ),
                    icon: Icons.folder_outlined,
                  ),
                  ErpKpiCard(
                    label: 'My Expenses',
                    value: CurrencyFormatter.format(
                      d.myExpenses,
                      currency: currency,
                      compact: true,
                    ),
                    icon: Icons.receipt_long_outlined,
                  ),
                  ErpKpiCard(
                    label: 'My Advances',
                    value: CurrencyFormatter.format(
                      d.myAdvances,
                      currency: currency,
                      compact: true,
                    ),
                    icon: Icons.request_quote_outlined,
                  ),
                  ErpKpiCard(
                    label: 'My Reimbursements',
                    value: CurrencyFormatter.format(
                      d.myReimbursements,
                      currency: currency,
                      compact: true,
                    ),
                    icon: Icons.payments_outlined,
                    accentColor: AppColors.statusApprovedText,
                    iconBgColor: AppColors.statusApprovedBg,
                  ),
                ],
              )
            else ...[
              ErpKpiGrid(
                cards: [
                  ErpKpiCard(
                    label: 'Gross Payroll',
                    value: CurrencyFormatter.format(
                      d.grossPayroll,
                      currency: currency,
                      compact: true,
                    ),
                    icon: Icons.payments_outlined,
                  ),
                  ErpKpiCard(
                    label: 'Net Payroll',
                    value: CurrencyFormatter.format(
                      d.netPayroll,
                      currency: currency,
                      compact: true,
                    ),
                    icon: Icons.account_balance_wallet_outlined,
                  ),
                  ErpKpiCard(
                    label: 'Total Expenses',
                    value: CurrencyFormatter.format(
                      d.totalExpenses,
                      currency: currency,
                      compact: true,
                    ),
                    icon: Icons.receipt_long_outlined,
                    accentColor: AppColors.statusRejectedText,
                    iconBgColor: AppColors.statusRejectedBg,
                  ),
                  ErpKpiCard(
                    label: 'Advances Outstanding',
                    value: CurrencyFormatter.format(
                      d.advancesOutstanding,
                      currency: currency,
                      compact: true,
                    ),
                    icon: Icons.request_quote_outlined,
                    accentColor: AppColors.statusPendingText,
                    iconBgColor: AppColors.statusPendingBg,
                  ),
                  ErpKpiCard(
                    label: 'Invoice Value',
                    value: CurrencyFormatter.format(
                      d.invoiceValue,
                      currency: currency,
                      compact: true,
                    ),
                    icon: Icons.receipt_outlined,
                    accentColor: AppColors.statusInfoText,
                    iconBgColor: AppColors.statusInfoBg,
                  ),
                  ErpKpiCard(
                    label: 'Invoice Receipts',
                    value: CurrencyFormatter.format(
                      d.cashReceipts,
                      currency: currency,
                      compact: true,
                    ),
                    icon: Icons.check_circle_outline_rounded,
                    accentColor: AppColors.statusApprovedText,
                    iconBgColor: AppColors.statusApprovedBg,
                  ),
                  ErpKpiCard(
                    label: 'Outstanding Receivables',
                    value: CurrencyFormatter.format(
                      d.outstandingReceivables,
                      currency: currency,
                      compact: true,
                    ),
                    icon: Icons.pending_actions_outlined,
                  ),
                  ErpKpiCard(
                    label: 'Monthly Depreciation',
                    value: CurrencyFormatter.format(
                      d.monthlyDepreciation,
                      currency: currency,
                      compact: true,
                    ),
                    subtitle:
                        'Annual: ${CurrencyFormatter.format(d.annualDepreciation, currency: currency, compact: true)}',
                    icon: Icons.trending_down_rounded,
                  ),
                ],
              ),
              const SizedBox(height: 10),
              ErpPillTabBar(
                tabs: _adminTabs,
                selectedIndex: _tab,
                onChanged: (i) => setState(() => _tab = i),
              ),
              const SizedBox(height: 10),
              ErpSectionCard(
                title:
                    _tab == 4 ? 'Depreciation by Category' : 'Expense Summary',
                icon: Icons.pie_chart_outline_rounded,
                child:
                    (_tab == 4
                            ? d.depreciationByCategory
                            : d.expenseBreakdown)
                        .isEmpty
                        ? const Text(
                          'Consolidated breakdown loads live from GET /api/v1/finance-summary.',
                        )
                        : Column(
                          children:
                              (_tab == 4
                                      ? d.depreciationByCategory
                                      : d.expenseBreakdown)
                                  .entries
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
              ),
            ],
          ],
        ),
      ),
    );
  }
}
