import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/constants/app_colors.dart';
import '../../core/routing/route_paths.dart';
import '../../core/utils/currency_formatter.dart';
import '../../core/widgets/erp_ui_widgets.dart';
import '../../state/admin_erp_provider.dart';
import '../../state/company_config_provider.dart';

/// CRM, Clients & Billing (`00-layout L5`, `03-admin A17–A26`).
/// STRICTLY Admin-only (`main_admin`, `admin`).
class CrmClientsScreen extends ConsumerStatefulWidget {
  const CrmClientsScreen({super.key});

  @override
  ConsumerState<CrmClientsScreen> createState() => _CrmClientsScreenState();
}

class _CrmClientsScreenState extends ConsumerState<CrmClientsScreen> {
  int _tab = 0;
  static const _tabs = [
    'Clients',
    'Contracts',
    'Invoices',
    'Receipts',
    'Payments',
    'Tenders',
  ];

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback(
      (_) => ref.read(crmProvider.notifier).fetchCrm(),
    );
  }

  @override
  Widget build(BuildContext context) {
    final config = ref.watch(companyConfigProvider);
    final currency = config.currencyCode;
    final state = ref.watch(crmProvider);
    final ws = state.workspace;

    double sumKey(List<Map<String, dynamic>> list, String k1, [String? k2]) {
      return list.fold<double>(
        0.0,
        (s, m) =>
            s + (double.tryParse('${m[k1] ?? (k2 != null ? m[k2] : 0) ?? 0}') ?? 0),
      );
    }

    final totalInvoiced = sumKey(ws.invoices, 'total_amount', 'totalAmount');
    final totalReceived = sumKey(ws.payments, 'cash_received', 'cashReceived');
    final outstanding = (totalInvoiced - totalReceived).clamp(0.0, double.infinity);
    final overdueAmount = ws.invoices
        .where((i) => (i['status'] ?? '').toString() == 'overdue')
        .fold<double>(
          0.0,
          (s, i) => s + (double.tryParse('${i['total_amount'] ?? 0}') ?? 0),
        );

    return ErpModuleScaffold(
      title: 'CRM, Clients & Billing',
      subtitle: 'Administration • Strictly Admin Only',
      currentRoute: RoutePaths.crm,
      floatingActionButton: FloatingActionButton.extended(
        backgroundColor: AppColors.primary,
        foregroundColor: Colors.white,
        onPressed: () => _openAddDialog(context, _tabs[_tab]),
        icon: const Icon(Icons.add_rounded),
        label: Text('Add ${_tabs[_tab]}'),
      ),
      body: RefreshIndicator(
        onRefresh: () => ref.read(crmProvider.notifier).fetchCrm(),
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 96),
          children: [
            ErpKpiGrid(
              cards: [
                ErpKpiCard(
                  label: 'Total Clients',
                  value: '${ws.clients.length}',
                  icon: Icons.business_outlined,
                ),
                ErpKpiCard(
                  label: 'Active Contracts',
                  value:
                      '${ws.contracts.where((c) => (c['status'] ?? 'active') == 'active').length}',
                  icon: Icons.handshake_outlined,
                  accentColor: AppColors.statusApprovedText,
                  iconBgColor: AppColors.statusApprovedBg,
                ),
                ErpKpiCard(
                  label: 'Total Invoiced',
                  value: CurrencyFormatter.format(
                    totalInvoiced,
                    currency: currency,
                    compact: true,
                  ),
                  icon: Icons.receipt_outlined,
                  accentColor: AppColors.statusInfoText,
                  iconBgColor: AppColors.statusInfoBg,
                ),
                ErpKpiCard(
                  label: 'Received Cash',
                  value: CurrencyFormatter.format(
                    totalReceived,
                    currency: currency,
                    compact: true,
                  ),
                  icon: Icons.payments_outlined,
                  accentColor: AppColors.statusApprovedText,
                  iconBgColor: AppColors.statusApprovedBg,
                ),
                ErpKpiCard(
                  label: 'Outstanding Receivables',
                  value: CurrencyFormatter.format(
                    outstanding,
                    currency: currency,
                    compact: true,
                  ),
                  icon: Icons.pending_actions_outlined,
                  accentColor: AppColors.statusPendingText,
                  iconBgColor: AppColors.statusPendingBg,
                ),
                ErpKpiCard(
                  label: 'Overdue Invoices',
                  value: CurrencyFormatter.format(
                    overdueAmount,
                    currency: currency,
                    compact: true,
                  ),
                  icon: Icons.warning_amber_rounded,
                  accentColor: AppColors.statusRejectedText,
                  iconBgColor: AppColors.statusRejectedBg,
                ),
                ErpKpiCard(
                  label: 'Active Tenders',
                  value: '${ws.tenders.length}',
                  icon: Icons.gavel_outlined,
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
              onRetry: () => ref.read(crmProvider.notifier).fetchCrm(),
              child: _buildTabList(context, _tabs[_tab], ws, currency),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildTabList(
    BuildContext context,
    String tab,
    dynamic ws,
    String currency,
  ) {
    final List<Map<String, dynamic>> rows;
    switch (tab) {
      case 'Contracts':
        rows = ws.contracts;
        break;
      case 'Invoices':
        rows = ws.invoices;
        break;
      case 'Receipts':
      case 'Payments':
        rows = ws.payments;
        break;
      case 'Tenders':
        rows = ws.tenders;
        break;
      case 'Clients':
      default:
        rows = ws.clients;
    }

    return ErpSectionCard(
      title: '$tab (${rows.length})',
      icon: Icons.table_rows_outlined,
      child:
          rows.isEmpty
              ? Text('No $tab records loaded from GET /api/v1/erp/crm.')
              : Column(
                children:
                    rows.map((r) {
                      final title =
                          (r['name'] ??
                                  r['title'] ??
                                  r['invoice_number'] ??
                                  r['receipt_number'] ??
                                  r['contract_code'] ??
                                  r['tender_code'] ??
                                  'Record')
                              .toString();
                      final subtitle =
                          (r['client_type'] ??
                                  r['authority_name'] ??
                                  r['payment_method'] ??
                                  r['milestone_label'] ??
                                  r['bin_number'] ??
                                  '')
                              .toString();
                      final status =
                          (r['status'] ?? r['stage'] ?? 'active').toString();
                      return ListTile(
                        dense: true,
                        contentPadding: EdgeInsets.zero,
                        title: Text(
                          title,
                          softWrap: true,
                          style: const TextStyle(
                            fontWeight: FontWeight.w700,
                            fontSize: 13.5,
                          ),
                        ),
                        subtitle: subtitle.isNotEmpty ? Text(subtitle) : null,
                        trailing: ErpStatusChip(label: status),
                      );
                    }).toList(),
              ),
    );
  }

  Future<void> _openAddDialog(BuildContext context, String tab) async {
    final titleCtrl = TextEditingController();
    final valCtrl = TextEditingController();
    await showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('Add $tab Record'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: titleCtrl,
              decoration: InputDecoration(
                labelText:
                    tab == 'Clients' ? 'Client Name' : '$tab Title / Reference',
              ),
            ),
            const SizedBox(height: 10),
            if (tab != 'Clients')
              TextField(
                controller: valCtrl,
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
              final title = titleCtrl.text.trim();
              if (title.isEmpty) return;
              final amt = double.tryParse(valCtrl.text.trim()) ?? 0.0;
              await ref.read(crmProvider.notifier).mutate((r) async {
                switch (tab) {
                  case 'Contracts':
                    await r.createContract({
                      'title': title,
                      'contractValue': amt,
                    });
                    break;
                  case 'Invoices':
                    await r.createInvoice({
                      'invoiceNumber': title,
                      'totalAmount': amt,
                    });
                    break;
                  case 'Receipts':
                  case 'Payments':
                    await r.recordClientPayment({
                      'receiptNumber': title,
                      'cashReceived': amt,
                    });
                    break;
                  case 'Tenders':
                    await r.createTender({
                      'title': title,
                      'estimatedValue': amt,
                    });
                    break;
                  case 'Clients':
                  default:
                    await r.createClient({'name': title});
                }
              });
              if (ctx.mounted) Navigator.of(ctx).pop();
            },
            child: const Text('Save'),
          ),
        ],
      ),
    );
  }
}
