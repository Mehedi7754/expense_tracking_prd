import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/constants/app_colors.dart';
import '../../core/routing/route_paths.dart';
import '../../core/utils/currency_formatter.dart';
import '../../core/widgets/erp_ui_widgets.dart';
import '../../models/user_role.dart';
import '../../state/auth_provider.dart';
import '../../state/company_config_provider.dart';
import '../../state/operations_erp_provider.dart';

/// Procurement & Inventory (`05-procurement-chat-notifications-reports/slide-5.jpg`).
/// All amounts displayed strictly in BDT (`৳`) from companyConfigProvider.
class ProcurementInventoryScreen extends ConsumerStatefulWidget {
  const ProcurementInventoryScreen({super.key});

  @override
  ConsumerState<ProcurementInventoryScreen> createState() =>
      _ProcurementInventoryScreenState();
}

class _ProcurementInventoryScreenState
    extends ConsumerState<ProcurementInventoryScreen> {
  int _tab = 0;

  static const _adminTabs = [
    'Inventory Register',
    'Purchase Requests',
    'Purchase Orders',
    'Stock Movements',
    'Suppliers & Alerts',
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
        .read(procurementProvider.notifier)
        .fetch(employeeSelf: role == UserRole.projectMember);
  }

  @override
  Widget build(BuildContext context) {
    final role =
        ref.watch(authProvider.select((s) => s.currentUser?.role)) ??
        UserRole.projectMember;
    final isEmp = role == UserRole.projectMember;
    final config = ref.watch(companyConfigProvider);
    final currency = config.currencyCode;
    final state = ref.watch(procurementProvider);
    final d = state.data;

    return ErpModuleScaffold(
      title: isEmp ? 'My Procurement & Inventory' : 'Procurement & Inventory',
      subtitle: 'Store & Purchasing',
      currentRoute: RoutePaths.procurement,
      floatingActionButton: FloatingActionButton.extended(
        backgroundColor: AppColors.primary,
        foregroundColor: Colors.white,
        onPressed:
            () =>
                isEmp
                    ? _openRequestDialog(context, employeeSelf: true)
                    : _openAddItemDialog(context),
        icon: const Icon(Icons.add_rounded),
        label: Text(isEmp ? 'Request Item' : 'Add Item'),
      ),
      body: RefreshIndicator(
        onRefresh: () async => _reload(),
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 96),
          children: [
            if (isEmp) ...[
              ErpKpiGrid(
                cards: [
                  ErpKpiCard(
                    label: 'My Assigned Items',
                    value: '${d.myInventory.length}',
                    icon: Icons.inventory_2_outlined,
                  ),
                  ErpKpiCard(
                    label: 'Pending Requests',
                    value:
                        '${d.myRequests.where((r) => (r['approval_status'] ?? 'pending') == 'pending').length}',
                    icon: Icons.hourglass_bottom_rounded,
                    accentColor: AppColors.statusPendingText,
                    iconBgColor: AppColors.statusPendingBg,
                  ),
                  ErpKpiCard(
                    label: 'Items In Use',
                    value: '${d.myInventory.length}',
                    icon: Icons.build_circle_outlined,
                    accentColor: AppColors.statusInfoText,
                    iconBgColor: AppColors.statusInfoBg,
                  ),
                  ErpKpiCard(
                    label: 'Return Due',
                    value: '0',
                    icon: Icons.assignment_return_outlined,
                  ),
                ],
              ),
              const SizedBox(height: 12),
              ErpSectionCard(
                title: 'My Issued Inventory (${d.myInventory.length})',
                icon: Icons.inventory_2_outlined,
                child:
                    d.myInventory.isEmpty
                        ? const Text('No inventory items currently issued to you.')
                        : Column(
                          children:
                              d.myInventory
                                  .map(
                                    (item) => ListTile(
                                      dense: true,
                                      contentPadding: EdgeInsets.zero,
                                      title: Text(
                                        (item['name'] ?? 'Item').toString(),
                                      ),
                                      subtitle: Text(
                                        'Qty: ${item['quantity'] ?? 1}',
                                      ),
                                      trailing: OutlinedButton(
                                        onPressed:
                                            () => ref
                                                .read(
                                                  procurementProvider.notifier,
                                                )
                                                .mutate(
                                                  (r) => r.requestReturn({
                                                    'itemId': item['id'],
                                                  }),
                                                  employeeSelf: true,
                                                ),
                                        child: const Text('Return'),
                                      ),
                                    ),
                                  )
                                  .toList(),
                        ),
              ),
              const SizedBox(height: 12),
              ErpSectionCard(
                title: 'My Requests (${d.myRequests.length})',
                icon: Icons.list_alt_rounded,
                child:
                    d.myRequests.isEmpty
                        ? const Text('No material requests submitted yet.')
                        : Column(
                          children:
                              d.myRequests
                                  .map(
                                    (req) => ListTile(
                                      dense: true,
                                      contentPadding: EdgeInsets.zero,
                                      title: Text(
                                        (req['item_name'] ?? 'Request')
                                            .toString(),
                                      ),
                                      subtitle: Text(
                                        'Qty: ${req['quantity'] ?? 1}',
                                      ),
                                      trailing: ErpStatusChip(
                                        label:
                                            (req['approval_status'] ?? 'pending')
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
                    label: 'Total Inventory Items',
                    value: '${d.items.length}',
                    icon: Icons.inventory_2_outlined,
                  ),
                  ErpKpiCard(
                    label: 'Low Stock Alerts',
                    value: '${d.lowStockCount}',
                    icon: Icons.warning_amber_rounded,
                    accentColor: AppColors.statusRejectedText,
                    iconBgColor: AppColors.statusRejectedBg,
                  ),
                  ErpKpiCard(
                    label: 'Pending Purchase Requests',
                    value:
                        '${d.requests.where((r) => (r['approval_status'] ?? 'pending') == 'pending').length}',
                    icon: Icons.hourglass_bottom_rounded,
                    accentColor: AppColors.statusPendingText,
                    iconBgColor: AppColors.statusPendingBg,
                  ),
                  ErpKpiCard(
                    label: 'Open Purchase Orders',
                    value: '${d.orders.length}',
                    icon: Icons.shopping_cart_outlined,
                    accentColor: AppColors.statusInfoText,
                    iconBgColor: AppColors.statusInfoBg,
                  ),
                  ErpKpiCard(
                    label: 'Total Stock Value',
                    value: CurrencyFormatter.format(
                      d.stockValue,
                      currency: currency,
                      compact: true,
                    ),
                    icon: Icons.account_balance_wallet_outlined,
                    accentColor: AppColors.statusApprovedText,
                    iconBgColor: AppColors.statusApprovedBg,
                  ),
                  ErpKpiCard(
                    label: 'Issued to Projects',
                    value: '${d.issuedToProjectsCount}',
                    icon: Icons.local_shipping_outlined,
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
                child: _buildAdminTab(context, d, currency),
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildAdminTab(BuildContext context, dynamic d, String currency) {
    final List<Map<String, dynamic>> rows;
    switch (_tab) {
      case 1:
        rows = d.requests;
        break;
      case 2:
        rows = d.orders;
        break;
      case 3:
        rows = d.movements;
        break;
      case 4:
        rows = d.suppliers;
        break;
      default:
        rows = d.items;
    }

    return ErpSectionCard(
      title: '${_adminTabs[_tab]} (${rows.length})',
      icon: Icons.table_rows_outlined,
      trailing:
          _tab == 1
              ? TextButton.icon(
                onPressed: () => _openRequestDialog(context),
                icon: const Icon(Icons.add_rounded, size: 16),
                label: const Text('PR'),
              )
              : null,
      child:
          rows.isEmpty
              ? Text(
                'No ${_adminTabs[_tab].toLowerCase()} records loaded from GET /api/v1/procurement/overview.',
              )
              : Column(
                children:
                    rows.map((r) {
                      final title =
                          (r['name'] ??
                                  r['item_name'] ??
                                  r['po_number'] ??
                                  r['request_code'] ??
                                  'Record')
                              .toString();
                      final subtitle =
                          (r['category'] ??
                                  r['movement_type'] ??
                                  r['store_location'] ??
                                  r['contact_person'] ??
                                  '')
                              .toString();
                      final status =
                          (r['status'] ??
                                  r['approval_status'] ??
                                  r['delivery_status'] ??
                                  'active')
                              .toString();
                      return ListTile(
                        dense: true,
                        contentPadding: EdgeInsets.zero,
                        title: Text(
                          title,
                          style: const TextStyle(
                            fontWeight: FontWeight.w700,
                            fontSize: 13.5,
                          ),
                        ),
                        subtitle:
                            subtitle.isNotEmpty
                                ? Text(subtitle)
                                : (r['total_amount'] != null
                                    ? Text(
                                      CurrencyFormatter.format(
                                        double.tryParse(
                                              '${r['total_amount']}',
                                            ) ??
                                            0,
                                        currency: currency,
                                      ),
                                    )
                                    : null),
                        trailing: ErpStatusChip(label: status),
                      );
                    }).toList(),
              ),
    );
  }

  Future<void> _openAddItemDialog(BuildContext context) async {
    final nameCtrl = TextEditingController();
    final catCtrl = TextEditingController(text: 'Survey Accessories');
    final qtyCtrl = TextEditingController(text: '10');
    final costCtrl = TextEditingController();
    await showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Add Inventory Item'),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: nameCtrl,
                decoration: const InputDecoration(labelText: 'Item Name'),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: catCtrl,
                decoration: const InputDecoration(labelText: 'Category'),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: qtyCtrl,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(labelText: 'Current Stock'),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: costCtrl,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(labelText: 'Unit Cost (৳)'),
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
              if (nameCtrl.text.trim().isEmpty) return;
              await ref.read(procurementProvider.notifier).mutate(
                (r) => r.createItem({
                  'name': nameCtrl.text.trim(),
                  'category': catCtrl.text.trim(),
                  'currentStock': double.tryParse(qtyCtrl.text.trim()) ?? 0,
                  'unitCost': double.tryParse(costCtrl.text.trim()) ?? 0,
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

  Future<void> _openRequestDialog(
    BuildContext context, {
    bool employeeSelf = false,
  }) async {
    final nameCtrl = TextEditingController();
    final qtyCtrl = TextEditingController(text: '1');
    final reasonCtrl = TextEditingController();
    await showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Create Purchase / Material Request'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: nameCtrl,
              decoration: const InputDecoration(labelText: 'Item Name'),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: qtyCtrl,
              keyboardType: TextInputType.number,
              decoration: const InputDecoration(labelText: 'Quantity'),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: reasonCtrl,
              decoration: const InputDecoration(labelText: 'Reason'),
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
              if (nameCtrl.text.trim().isEmpty) return;
              await ref.read(procurementProvider.notifier).mutate(
                (r) => r.createPurchaseRequest({
                  'itemName': nameCtrl.text.trim(),
                  'quantity': double.tryParse(qtyCtrl.text.trim()) ?? 1,
                  'reason': reasonCtrl.text.trim(),
                }, employeeSelf: employeeSelf),
                employeeSelf: employeeSelf,
              );
              if (ctx.mounted) Navigator.of(ctx).pop();
            },
            child: const Text('Submit'),
          ),
        ],
      ),
    );
  }
}
