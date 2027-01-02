import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import '../../core/constants/app_colors.dart';
import '../../core/routing/route_paths.dart';
import '../../core/utils/currency_formatter.dart';
import '../../core/widgets/erp_ui_widgets.dart';
import '../../state/company_config_provider.dart';
import '../../state/finance_erp_provider.dart';

/// VAT, Tax & Audit Management (`04-finance/slide-16.jpg`).
/// STRICTLY Admin / Finance Manager only — reversal-only adjustments,
/// dynamic configurable compliance calendar (never hardcoded statutory dates).
class VatTaxScreen extends ConsumerStatefulWidget {
  const VatTaxScreen({super.key});

  @override
  ConsumerState<VatTaxScreen> createState() => _VatTaxScreenState();
}

class _VatTaxScreenState extends ConsumerState<VatTaxScreen> {
  String _period = DateFormat('yyyy-MM').format(DateTime.now());
  int _tab = 0;

  static const _tabs = [
    'Overview',
    'VAT Management',
    'Income Tax',
    'Withholding (TDS/VDS)',
    'Audit Records',
    'Reports',
  ];

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback(
      (_) => ref.read(taxComplianceProvider.notifier).fetch(period: _period),
    );
  }

  @override
  Widget build(BuildContext context) {
    final config = ref.watch(companyConfigProvider);
    final currency = config.currencyCode;
    final state = ref.watch(taxComplianceProvider);
    final d = state.data;

    return ErpModuleScaffold(
      title: 'VAT, Tax & Audit',
      subtitle: 'Finance • Admin / Finance Admin Only',
      currentRoute: RoutePaths.vatTax,
      floatingActionButton: FloatingActionButton.extended(
        backgroundColor: AppColors.primary,
        foregroundColor: Colors.white,
        onPressed: () => _openAddRecordDialog(context),
        icon: const Icon(Icons.add_rounded),
        label: const Text('Add Record'),
      ),
      body: RefreshIndicator(
        onRefresh:
            () => ref.read(taxComplianceProvider.notifier).fetch(period: _period),
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 96),
          children: [
            ErpKpiGrid(
              cards: [
                ErpKpiCard(
                  label: 'Output VAT Payable',
                  value: CurrencyFormatter.format(
                    d.outputVatPayable,
                    currency: currency,
                    compact: true,
                  ),
                  icon: Icons.arrow_upward_rounded,
                  accentColor: AppColors.statusRejectedText,
                  iconBgColor: AppColors.statusRejectedBg,
                ),
                ErpKpiCard(
                  label: 'Input VAT Credit',
                  value: CurrencyFormatter.format(
                    d.inputVatCredit,
                    currency: currency,
                    compact: true,
                  ),
                  icon: Icons.arrow_downward_rounded,
                  accentColor: AppColors.statusApprovedText,
                  iconBgColor: AppColors.statusApprovedBg,
                ),
                ErpKpiCard(
                  label: 'Net VAT Payable',
                  value: CurrencyFormatter.format(
                    d.netVatPayable,
                    currency: currency,
                    compact: true,
                  ),
                  icon: Icons.calculate_outlined,
                ),
                ErpKpiCard(
                  label: 'Income Tax (YTD)',
                  value: CurrencyFormatter.format(
                    d.incomeTaxYtd,
                    currency: currency,
                    compact: true,
                  ),
                  icon: Icons.account_balance_outlined,
                  accentColor: AppColors.statusInfoText,
                  iconBgColor: AppColors.statusInfoBg,
                ),
                ErpKpiCard(
                  label: 'Withholding (TDS/VDS)',
                  value: CurrencyFormatter.format(
                    d.withholdingTdsVdsYtd,
                    currency: currency,
                    compact: true,
                  ),
                  icon: Icons.percent_rounded,
                ),
                ErpKpiCard(
                  label: 'Tax Compliance',
                  value: '${d.compliancePct.toStringAsFixed(0)}%',
                  icon: Icons.verified_outlined,
                  accentColor: AppColors.statusApprovedText,
                  iconBgColor: AppColors.statusApprovedBg,
                ),
                ErpKpiCard(
                  label: 'Open Audit Items',
                  value: '${d.openAuditItems}',
                  icon: Icons.fact_check_outlined,
                  accentColor: AppColors.statusPendingText,
                  iconBgColor: AppColors.statusPendingBg,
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

            ErpStateWrapper(
              isLoading: state.isLoading,
              error: state.error,
              isEmpty: false,
              onRetry:
                  () => ref
                      .read(taxComplianceProvider.notifier)
                      .fetch(period: _period),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  ErpSectionCard(
                    title: 'Configurable Compliance Calendar',
                    subtitle: 'Dates configured in tax_settings (never hardcoded)',
                    icon: Icons.event_note_outlined,
                    child:
                        d.calendarItems.isEmpty
                            ? const Text(
                              'No compliance calendar reminders returned yet.',
                            )
                            : Column(
                              children:
                                  d.calendarItems
                                      .map(
                                        (c) => ListTile(
                                          dense: true,
                                          contentPadding: EdgeInsets.zero,
                                          title: Text(
                                            (c['title'] ?? 'Reminder')
                                                .toString(),
                                          ),
                                          subtitle: Text(
                                            (c['due_date'] ?? c['date'] ?? '')
                                                .toString(),
                                          ),
                                          trailing: ErpStatusChip(
                                            label:
                                                (c['status'] ?? 'pending')
                                                    .toString(),
                                          ),
                                        ),
                                      )
                                      .toList(),
                            ),
                  ),
                  const SizedBox(height: 12),
                  ErpSectionCard(
                    title:
                        '${_tabs[_tab]} Transactions (${d.transactions.length})',
                    subtitle:
                        'Filed records cannot be silently edited — use reversal entry.',
                    icon: Icons.receipt_long_outlined,
                    child:
                        d.transactions.isEmpty
                            ? const Text(
                              'No tax transactions loaded from GET /api/v1/erp/tax-compliance.',
                            )
                            : Column(
                              children:
                                  d.transactions
                                      .map(
                                        (t) => ListTile(
                                          dense: true,
                                          contentPadding: EdgeInsets.zero,
                                          title: Text(
                                            '${t['tax_category'] ?? 'TAX'} — ${t['party_name'] ?? ''}',
                                          ),
                                          subtitle: Text(
                                            'Challan: ${t['challan_no'] ?? '—'} • ${CurrencyFormatter.format(double.tryParse('${t['tax_amount'] ?? 0}') ?? 0, currency: currency)}',
                                          ),
                                          trailing: PopupMenuButton<String>(
                                            child: ErpStatusChip(
                                              label:
                                                  (t['status'] ?? 'recorded')
                                                      .toString(),
                                            ),
                                            onSelected: (v) {
                                              if (v == 'reverse') {
                                                _openReverseDialog(
                                                  context,
                                                  (t['id'] ?? '').toString(),
                                                );
                                              }
                                            },
                                            itemBuilder:
                                                (_) => const [
                                                  PopupMenuItem(
                                                    value: 'reverse',
                                                    child: Text(
                                                      'Create Reversal Entry',
                                                    ),
                                                  ),
                                                ],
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
        ),
      ),
    );
  }

  Future<void> _openAddRecordDialog(BuildContext context) async {
    final partyCtrl = TextEditingController();
    final amtCtrl = TextEditingController();
    final challanCtrl = TextEditingController();
    String category = 'output_vat';

    await showDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setModalState) => AlertDialog(
          title: const Text('Add Tax / VAT Record'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                DropdownButtonFormField<String>(
                  initialValue: category,
                  decoration: const InputDecoration(labelText: 'Category'),
                  items: const [
                    DropdownMenuItem(
                      value: 'output_vat',
                      child: Text('Output VAT'),
                    ),
                    DropdownMenuItem(
                      value: 'input_vat',
                      child: Text('Input VAT'),
                    ),
                    DropdownMenuItem(
                      value: 'supplier_tds',
                      child: Text('Supplier TDS'),
                    ),
                    DropdownMenuItem(
                      value: 'supplier_vds',
                      child: Text('Supplier VDS'),
                    ),
                    DropdownMenuItem(
                      value: 'client_vds',
                      child: Text('Client VDS'),
                    ),
                    DropdownMenuItem(
                      value: 'income_tax',
                      child: Text('Income Tax'),
                    ),
                  ],
                  onChanged: (v) {
                    if (v != null) setModalState(() => category = v);
                  },
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: partyCtrl,
                  decoration: const InputDecoration(labelText: 'Party Name'),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: amtCtrl,
                  keyboardType: TextInputType.number,
                  decoration: const InputDecoration(
                    labelText: 'Tax Amount (৳)',
                  ),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: challanCtrl,
                  decoration: const InputDecoration(
                    labelText: 'Treasury Challan No. (optional)',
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
                await ref.read(taxComplianceProvider.notifier).mutate(
                  (r) => r.createTaxTransaction({
                    'taxPeriod': _period,
                    'taxCategory': category,
                    'partyName': partyCtrl.text.trim(),
                    'taxAmount': double.tryParse(amtCtrl.text.trim()) ?? 0.0,
                    'challanNo': challanCtrl.text.trim(),
                  }),
                  period: _period,
                );
                if (ctx.mounted) Navigator.of(ctx).pop();
              },
              child: const Text('Save'),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _openReverseDialog(BuildContext context, String id) async {
    final reasonCtrl = TextEditingController();
    await showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Create Reversal Entry'),
        content: TextField(
          controller: reasonCtrl,
          maxLines: 2,
          decoration: const InputDecoration(
            labelText: 'Reversal Reason (Required)',
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () async {
              if (reasonCtrl.text.trim().isEmpty) return;
              await ref.read(taxComplianceProvider.notifier).mutate(
                (r) => r.reverseTaxTransaction(id, reasonCtrl.text.trim()),
                period: _period,
              );
              if (ctx.mounted) Navigator.of(ctx).pop();
            },
            child: const Text('Reverse'),
          ),
        ],
      ),
    );
  }
}
