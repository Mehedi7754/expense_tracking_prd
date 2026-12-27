import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../core/constants/app_colors.dart';
import '../../core/routing/route_paths.dart';
import '../../core/utils/currency_formatter.dart';
import '../../core/widgets/erp_ui_widgets.dart';
import '../../state/company_config_provider.dart';
import '../../state/project_erp_provider.dart';
import '../../state/project_provider.dart';

/// Project Expenditure & Profitability screen (`02-project` P40–P43).
/// STRICTLY Admin / Finance Manager only — VAT-safe Net Revenue formula:
/// `Recognised Net Revenue = Contract Value + Variations - Output VAT`.
class ProjectProfitabilityScreen extends ConsumerStatefulWidget {
  const ProjectProfitabilityScreen({super.key});

  @override
  ConsumerState<ProjectProfitabilityScreen> createState() =>
      _ProjectProfitabilityScreenState();
}

class _ProjectProfitabilityScreenState
    extends ConsumerState<ProjectProfitabilityScreen> {
  String? _selectedProjectId;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _reload());
  }

  void _reload() {
    ref
        .read(projectProfitabilityProvider.notifier)
        .fetchProfitability(projectId: _selectedProjectId);
  }

  @override
  Widget build(BuildContext context) {
    final config = ref.watch(companyConfigProvider);
    final currency = config.currencyCode;
    final projects = ref.watch(projectProvider);
    final state = ref.watch(projectProfitabilityProvider);
    final d = state.data;

    return ErpModuleScaffold(
      title: 'Expenditure & Profitability',
      subtitle: 'Projects • Admin / Finance Only',
      currentRoute: RoutePaths.projectProfitability,
      bottomNavIndex: 2,
      body: RefreshIndicator(
        onRefresh: () async => _reload(),
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 28),
          children: [
            DropdownButtonFormField<String?>(
              initialValue:
                  projects.any((p) => p.id == _selectedProjectId)
                      ? _selectedProjectId
                      : null,
              decoration: const InputDecoration(
                labelText: 'Select Project',
                isDense: true,
              ),
              items: [
                const DropdownMenuItem<String?>(
                  value: null,
                  child: Text('All Projects'),
                ),
                ...projects.map(
                  (p) => DropdownMenuItem<String?>(
                    value: p.id,
                    child: Text('${p.projectId} — ${p.name}'),
                  ),
                ),
              ],
              onChanged: (v) {
                setState(() => _selectedProjectId = v);
                _reload();
              },
            ),
            const SizedBox(height: 12),

            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                ElevatedButton.icon(
                  onPressed: () => context.push(RoutePaths.submitExpense),
                  icon: const Icon(Icons.add_rounded, size: 17),
                  label: const Text('Record Expenditure'),
                ),
                OutlinedButton.icon(
                  onPressed: () => context.push(RoutePaths.salaryAllocation),
                  icon: const Icon(Icons.pie_chart_outline_rounded, size: 17),
                  label: const Text('Salary Allocation'),
                ),
              ],
            ),
            const SizedBox(height: 12),

            ErpStateWrapper(
              isLoading: state.isLoading,
              error: state.error,
              isEmpty: false,
              onRetry: _reload,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  ErpKpiGrid(
                    cards: [
                      ErpKpiCard(
                        label: 'Contract Value',
                        value: CurrencyFormatter.format(
                          d.contractValue,
                          currency: currency,
                        ),
                        icon: Icons.handshake_outlined,
                      ),
                      ErpKpiCard(
                        label: 'Invoiced Revenue',
                        value: CurrencyFormatter.format(
                          d.invoicedRevenue,
                          currency: currency,
                        ),
                        icon: Icons.receipt_outlined,
                        accentColor: AppColors.statusInfoText,
                        iconBgColor: AppColors.statusInfoBg,
                      ),
                      ErpKpiCard(
                        label: 'Collected Cash',
                        value: CurrencyFormatter.format(
                          d.collectedCash,
                          currency: currency,
                        ),
                        icon: Icons.payments_outlined,
                        accentColor: AppColors.statusApprovedText,
                        iconBgColor: AppColors.statusApprovedBg,
                      ),
                      ErpKpiCard(
                        label: 'Recognised Net Revenue',
                        value: CurrencyFormatter.format(
                          d.recognizedNetRevenue,
                          currency: currency,
                        ),
                        subtitle: 'Net of Output VAT',
                        icon: Icons.verified_outlined,
                      ),
                      ErpKpiCard(
                        label: 'Total Project Cost',
                        value: CurrencyFormatter.format(
                          d.totalProjectCost,
                          currency: currency,
                        ),
                        icon: Icons.trending_down_rounded,
                        accentColor: AppColors.statusRejectedText,
                        iconBgColor: AppColors.statusRejectedBg,
                      ),
                      ErpKpiCard(
                        label: 'Gross Contribution',
                        value: CurrencyFormatter.format(
                          d.grossContribution,
                          currency: currency,
                        ),
                        subtitle:
                            'Margin: ${d.grossMarginPct.toStringAsFixed(1)}%',
                        icon: Icons.trending_up_rounded,
                        accentColor:
                            d.grossContribution >= 0
                                ? AppColors.statusApprovedText
                                : AppColors.statusRejectedText,
                        iconBgColor:
                            d.grossContribution >= 0
                                ? AppColors.statusApprovedBg
                                : AppColors.statusRejectedBg,
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),

                  ErpSectionCard(
                    title: 'VAT-Safe Financial Breakdown',
                    subtitle: 'Output VAT excluded from profit calculations',
                    icon: Icons.calculate_outlined,
                    child: Column(
                      children: [
                        _row('Contract Value', d.contractValue, currency),
                        _row('Approved Variations', d.variations, currency),
                        _row('Less: Output VAT', -d.outputVat, currency),
                        const Divider(),
                        _row(
                          'Recognised Net Revenue',
                          d.recognizedNetRevenue,
                          currency,
                          bold: true,
                        ),
                        _row('Direct Expenses', d.directExpenses, currency),
                        _row(
                          'Allocated Salaries',
                          d.allocatedSalaryCost,
                          currency,
                        ),
                        _row(
                          'Settled Advance Expenses',
                          d.settledAdvanceExpenses,
                          currency,
                        ),
                        _row(
                          'Equipment Usage Cost',
                          d.equipmentUsageCost,
                          currency,
                        ),
                        const Divider(),
                        _row(
                          'Gross Profit / Contribution',
                          d.grossContribution,
                          currency,
                          bold: true,
                        ),
                        _row(
                          'Collection Gap (Invoiced − Collected)',
                          d.collectionGap,
                          currency,
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 12),

                  ErpSectionCard(
                    title: 'Project Expenditure Ledger (${d.ledger.length})',
                    icon: Icons.list_alt_rounded,
                    child:
                        d.ledger.isEmpty
                            ? const Text(
                              'No linked ledger transactions returned yet.',
                            )
                            : Column(
                              children:
                                  d.ledger.map((row) {
                                    return ListTile(
                                      dense: true,
                                      contentPadding: EdgeInsets.zero,
                                      title: Text(
                                        (row['description'] ??
                                                row['title'] ??
                                                row['category'] ??
                                                'Entry')
                                            .toString(),
                                      ),
                                      subtitle: Text(
                                        '${row['source'] ?? row['type'] ?? ''} • ${row['date'] ?? ''}',
                                      ),
                                      trailing: Text(
                                        CurrencyFormatter.format(
                                          double.tryParse(
                                                '${row['amount'] ?? 0}',
                                              ) ??
                                              0,
                                          currency: currency,
                                        ),
                                        style: const TextStyle(
                                          fontWeight: FontWeight.w700,
                                        ),
                                      ),
                                    );
                                  }).toList(),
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

  Widget _row(
    String label,
    double amount,
    String currency, {
    bool bold = false,
  }) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Expanded(
            child: Text(
              label,
              softWrap: true,
              style: TextStyle(
                fontSize: 12.5,
                fontWeight: bold ? FontWeight.w800 : FontWeight.w500,
              ),
            ),
          ),
          Text(
            CurrencyFormatter.format(amount, currency: currency),
            style: TextStyle(
              fontSize: 12.5,
              fontWeight: bold ? FontWeight.w800 : FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }
}
