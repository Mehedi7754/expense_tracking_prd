import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/constants/app_colors.dart';
import '../../core/routing/route_paths.dart';
import '../../core/utils/currency_formatter.dart';
import '../../core/widgets/erp_ui_widgets.dart';
import '../../models/user_role.dart';
import '../../state/auth_provider.dart';
import '../../state/company_config_provider.dart';
import '../../state/finance_erp_provider.dart';

/// Banking & Financial Transactions (`04-finance/slide-23.jpg`).
/// Security Invariant: NEVER collect or store banking passwords, PINs, or OTPs.
class BankingScreen extends ConsumerStatefulWidget {
  const BankingScreen({super.key});

  @override
  ConsumerState<BankingScreen> createState() => _BankingScreenState();
}

class _BankingScreenState extends ConsumerState<BankingScreen> {
  int _tab = 0;

  static const _adminTabs = [
    'Overview',
    'Bank Accounts',
    'Statements',
    'Payments',
    'Reconciliation',
    'Salary Payment',
    'DPS & Provident Fund',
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
        .read(bankingProvider.notifier)
        .fetch(employeeSelf: !role.canAccessBankingAdmin);
  }

  @override
  Widget build(BuildContext context) {
    final role =
        ref.watch(authProvider.select((s) => s.currentUser?.role)) ??
        UserRole.projectMember;
    final isAdminBanking = role.canAccessBankingAdmin;
    final config = ref.watch(companyConfigProvider);
    final currency = config.currencyCode;
    final state = ref.watch(bankingProvider);
    final d = state.data;

    return ErpModuleScaffold(
      title:
          isAdminBanking
              ? 'Banking & Financial Transactions'
              : 'My Banking & Payments',
      subtitle: 'Finance & Accounts',
      currentRoute: RoutePaths.banking,
      floatingActionButton: FloatingActionButton.extended(
        backgroundColor: AppColors.primary,
        foregroundColor: Colors.white,
        onPressed:
            () =>
                isAdminBanking
                    ? _openAddAccountDialog(context)
                    : _openPaymentRequestDialog(context),
        icon: const Icon(Icons.add_rounded),
        label: Text(isAdminBanking ? 'Add Account' : 'Payment Request'),
      ),
      body: RefreshIndicator(
        onRefresh: () async => _reload(),
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 96),
          children: [
            if (!isAdminBanking) ...[
              ErpKpiGrid(
                cards: [
                  ErpKpiCard(
                    label: 'My Payment Requests',
                    value: '${d.myPayments.length}',
                    icon: Icons.payments_outlined,
                  ),
                  ErpKpiCard(
                    label: 'Approved',
                    value:
                        '${d.myPayments.where((p) => (p['status'] ?? '') == 'approved').length}',
                    icon: Icons.verified_outlined,
                    accentColor: AppColors.statusApprovedText,
                    iconBgColor: AppColors.statusApprovedBg,
                  ),
                  ErpKpiCard(
                    label: 'Pending Review',
                    value:
                        '${d.myPayments.where((p) => (p['status'] ?? '') == 'pending').length}',
                    icon: Icons.hourglass_bottom_rounded,
                    accentColor: AppColors.statusPendingText,
                    iconBgColor: AppColors.statusPendingBg,
                  ),
                  ErpKpiCard(
                    label: 'Paid',
                    value:
                        '${d.myPayments.where((p) => (p['status'] ?? '') == 'paid').length}',
                    icon: Icons.check_circle_outline_rounded,
                    accentColor: AppColors.statusApprovedText,
                    iconBgColor: AppColors.statusApprovedBg,
                  ),
                ],
              ),
              const SizedBox(height: 12),
              ErpSectionCard(
                title: 'My Bank Details',
                icon: Icons.account_balance_outlined,
                trailing: TextButton(
                  onPressed: () => _openUpdateBankDetailsDialog(context),
                  child: const Text('Update'),
                ),
                child: Text(
                  d.myBankDetails.isEmpty
                      ? 'No bank details on file yet. Tap Update to submit.'
                      : '${d.myBankDetails['bankName'] ?? d.myBankDetails['bank_name'] ?? ''} • ${d.myBankDetails['accountNumber'] ?? d.myBankDetails['account_number'] ?? ''}',
                ),
              ),
              const SizedBox(height: 12),
              ErpSectionCard(
                title: 'My Payment Requests (${d.myPayments.length})',
                icon: Icons.list_alt_rounded,
                child:
                    d.myPayments.isEmpty
                        ? const Text('No payment requests yet.')
                        : Column(
                          children:
                              d.myPayments
                                  .map(
                                    (p) => ListTile(
                                      dense: true,
                                      contentPadding: EdgeInsets.zero,
                                      title: Text(
                                        (p['purpose'] ?? p['title'] ?? 'Payment')
                                            .toString(),
                                      ),
                                      trailing: ErpStatusChip(
                                        label:
                                            (p['status'] ?? 'pending')
                                                .toString(),
                                      ),
                                    ),
                                  )
                                  .toList(),
                        ),
              ),
            ] else ...[
              ErpKpiGrid(
                cards: [
                  ErpKpiCard(
                    label: 'Total Bank Balance',
                    value: CurrencyFormatter.format(
                      d.totalBalance,
                      currency: currency,
                      compact: true,
                    ),
                    icon: Icons.account_balance_outlined,
                  ),
                  ErpKpiCard(
                    label: 'Total Inflow (MTD)',
                    value: CurrencyFormatter.format(
                      d.inflowMtd,
                      currency: currency,
                      compact: true,
                    ),
                    icon: Icons.arrow_downward_rounded,
                    accentColor: AppColors.statusApprovedText,
                    iconBgColor: AppColors.statusApprovedBg,
                  ),
                  ErpKpiCard(
                    label: 'Total Outflow (MTD)',
                    value: CurrencyFormatter.format(
                      d.outflowMtd,
                      currency: currency,
                      compact: true,
                    ),
                    icon: Icons.arrow_upward_rounded,
                    accentColor: AppColors.statusRejectedText,
                    iconBgColor: AppColors.statusRejectedBg,
                  ),
                  ErpKpiCard(
                    label: 'Pending Payments',
                    value: CurrencyFormatter.format(
                      d.pendingPayments,
                      currency: currency,
                      compact: true,
                    ),
                    icon: Icons.pending_actions_outlined,
                    accentColor: AppColors.statusPendingText,
                    iconBgColor: AppColors.statusPendingBg,
                  ),
                  ErpKpiCard(
                    label: 'Reconciled %',
                    value: '${d.reconciledPct.toStringAsFixed(0)}%',
                    icon: Icons.fact_check_outlined,
                    accentColor: AppColors.statusInfoText,
                    iconBgColor: AppColors.statusInfoBg,
                  ),
                  ErpKpiCard(
                    label: 'Bank Accounts',
                    value: '${d.accounts.length}',
                    icon: Icons.credit_card_outlined,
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
              ErpStateWrapper(
                isLoading: state.isLoading,
                error: state.error,
                isEmpty: false,
                onRetry: _reload,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    ErpSectionCard(
                      title: 'Bank Accounts (${d.accounts.length})',
                      subtitle: 'Passwords, PINs, and OTPs are never stored.',
                      icon: Icons.account_balance_outlined,
                      child:
                          d.accounts.isEmpty
                              ? const Text('No bank accounts configured yet.')
                              : Column(
                                children:
                                    d.accounts
                                        .map(
                                          (acc) => ListTile(
                                            dense: true,
                                            contentPadding: EdgeInsets.zero,
                                            title: Text(
                                              '${acc['bank_name'] ?? ''} — ${acc['account_title'] ?? ''}',
                                            ),
                                            subtitle: Text(
                                              '${acc['account_number_masked'] ?? ''} • ${acc['account_type'] ?? ''}',
                                            ),
                                            trailing: Text(
                                              CurrencyFormatter.format(
                                                double.tryParse(
                                                      '${acc['current_balance'] ?? 0}',
                                                    ) ??
                                                    0,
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
                    const SizedBox(height: 12),
                    ErpSectionCard(
                      title: 'Recent Transactions (${d.transactions.length})',
                      icon: Icons.swap_horiz_rounded,
                      child:
                          d.transactions.isEmpty
                              ? const Text('No bank transactions imported yet.')
                              : Column(
                                children:
                                    d.transactions
                                        .take(15)
                                        .map(
                                          (tx) => ListTile(
                                            dense: true,
                                            contentPadding: EdgeInsets.zero,
                                            title: Text(
                                              (tx['narration'] ?? 'Transaction')
                                                  .toString(),
                                            ),
                                            subtitle: Text(
                                              '${tx['txn_date'] ?? ''} • ${tx['direction'] ?? ''}',
                                            ),
                                            trailing: ErpStatusChip(
                                              label:
                                                  (tx['reconciliation_status'] ??
                                                          'unmatched')
                                                      .toString(),
                                            ),
                                          ),
                                        )
                                        .toList(),
                              ),
                    ),
                  ],
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  Future<void> _openAddAccountDialog(BuildContext context) async {
    final bankCtrl = TextEditingController();
    final titleCtrl = TextEditingController();
    final numCtrl = TextEditingController();
    await showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Add Bank Account'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: bankCtrl,
              decoration: const InputDecoration(labelText: 'Bank Name'),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: titleCtrl,
              decoration: const InputDecoration(labelText: 'Account Title'),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: numCtrl,
              decoration: const InputDecoration(
                labelText: 'Account No. (Masked)',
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
              if (bankCtrl.text.trim().isEmpty) return;
              await ref.read(bankingProvider.notifier).mutate(
                (r) => r.createBankAccount({
                  'bankName': bankCtrl.text.trim(),
                  'accountTitle': titleCtrl.text.trim(),
                  'accountNumberMasked': numCtrl.text.trim(),
                }),
              );
              if (ctx.mounted) Navigator.of(ctx).pop();
            },
            child: const Text('Save'),
          ),
        ],
      ),
    );
  }

  Future<void> _openPaymentRequestDialog(BuildContext context) async {
    final purposeCtrl = TextEditingController();
    final amtCtrl = TextEditingController();
    await showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Create Payment Request'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: purposeCtrl,
              decoration: const InputDecoration(labelText: 'Purpose'),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: amtCtrl,
              keyboardType: TextInputType.number,
              decoration: const InputDecoration(labelText: 'Amount (৳)'),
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
              await ref.read(bankingProvider.notifier).mutate(
                (r) => r.createMyPaymentRequest({
                  'purpose': purposeCtrl.text.trim(),
                  'amount': double.tryParse(amtCtrl.text.trim()) ?? 0.0,
                }),
                employeeSelf: true,
              );
              if (ctx.mounted) Navigator.of(ctx).pop();
            },
            child: const Text('Submit'),
          ),
        ],
      ),
    );
  }

  Future<void> _openUpdateBankDetailsDialog(BuildContext context) async {
    final bankCtrl = TextEditingController();
    final numCtrl = TextEditingController();
    await showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Update My Bank Details'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: bankCtrl,
              decoration: const InputDecoration(labelText: 'Bank Name'),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: numCtrl,
              decoration: const InputDecoration(labelText: 'Account Number'),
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
              await ref.read(bankingProvider.notifier).mutate(
                (r) => r.updateMyBankDetails({
                  'bankName': bankCtrl.text.trim(),
                  'accountNumber': numCtrl.text.trim(),
                }),
                employeeSelf: true,
              );
              if (ctx.mounted) Navigator.of(ctx).pop();
            },
            child: const Text('Save'),
          ),
        ],
      ),
    );
  }
}
