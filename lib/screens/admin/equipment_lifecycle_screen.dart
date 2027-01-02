import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/constants/app_colors.dart';
import '../../core/routing/route_paths.dart';
import '../../core/utils/currency_formatter.dart';
import '../../core/widgets/erp_ui_widgets.dart';
import '../../models/admin_erp_models.dart';
import '../../models/user_role.dart';
import '../../state/admin_erp_provider.dart';
import '../../state/auth_provider.dart';
import '../../state/company_config_provider.dart';

/// Equipment & Asset Lifecycle screen (`03-admin/slide-7.jpg` & `slide-8.jpg`).
/// Admin: 6 KPIs, category filter chips, 6-tab inspector w/ straight-line
/// depreciation, checkout/checkin, maintenance, asset tag verify.
/// Employee: 4 KPIs, assigned assets, report damage/loss, request maintenance.
class EquipmentLifecycleScreen extends ConsumerStatefulWidget {
  const EquipmentLifecycleScreen({super.key});

  @override
  ConsumerState<EquipmentLifecycleScreen> createState() =>
      _EquipmentLifecycleScreenState();
}

class _EquipmentLifecycleScreenState
    extends ConsumerState<EquipmentLifecycleScreen> {
  String _category = 'All';
  int _detailTab = 0;

  static const _categories = [
    'All',
    'GNSS Receiver',
    'Total Station',
    'Drone UAV',
    'Auto Level',
    'Laptop',
    'Vehicle',
    'Accessories',
  ];

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback(
      (_) => ref.read(equipmentProvider.notifier).fetchEquipment(),
    );
  }

  @override
  Widget build(BuildContext context) {
    final user = ref.watch(authProvider.select((s) => s.currentUser));
    final role = user?.role ?? UserRole.projectMember;
    final isEmp = role == UserRole.projectMember;
    final config = ref.watch(companyConfigProvider);
    final currency = config.currencyCode;
    final state = ref.watch(equipmentProvider);

    final scoped =
        isEmp && user != null
            ? state.items.where((a) => a.assignedUserId == user.id).toList()
            : state.items;
    final filtered =
        _category == 'All'
            ? scoped
            : scoped.where((a) => a.category == _category).toList();
    final selected =
        filtered.isEmpty
            ? null
            : (filtered.where((a) => a.id == state.selectedId).firstOrNull ??
                filtered.first);

    return ErpModuleScaffold(
      title: isEmp ? 'My Equipment & Assets' : 'Equipment & Asset Lifecycle',
      subtitle: 'Administration',
      currentRoute: RoutePaths.equipment,
      floatingActionButton:
          !isEmp && role.isAdmin
              ? FloatingActionButton.extended(
                backgroundColor: AppColors.primary,
                foregroundColor: Colors.white,
                onPressed: () => _openRegisterDialog(context),
                icon: const Icon(Icons.add_rounded),
                label: const Text('Register Asset'),
              )
              : null,
      body: RefreshIndicator(
        onRefresh: () => ref.read(equipmentProvider.notifier).fetchEquipment(),
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 96),
          children: [
            ErpKpiGrid(
              cards:
                  isEmp
                      ? [
                        ErpKpiCard(
                          label: 'My Assigned Equipment',
                          value: '${scoped.length}',
                          icon: Icons.precision_manufacturing_outlined,
                        ),
                        ErpKpiCard(
                          label: 'Currently In Use',
                          value:
                              '${scoped.where((a) => a.status == 'assigned').length}',
                          icon: Icons.play_circle_outline_rounded,
                          accentColor: AppColors.statusApprovedText,
                          iconBgColor: AppColors.statusApprovedBg,
                        ),
                        ErpKpiCard(
                          label: 'Upcoming Service',
                          value:
                              '${scoped.where((a) => a.nextServiceDue != null).length}',
                          icon: Icons.build_outlined,
                          accentColor: AppColors.statusPendingText,
                          iconBgColor: AppColors.statusPendingBg,
                        ),
                        ErpKpiCard(
                          label: 'Damage / Return Alerts',
                          value:
                              '${scoped.where((a) => a.status == 'damaged').length}',
                          icon: Icons.warning_amber_rounded,
                          accentColor: AppColors.statusRejectedText,
                          iconBgColor: AppColors.statusRejectedBg,
                        ),
                      ]
                      : [
                        ErpKpiCard(
                          label: 'Total Equipment',
                          value: '${scoped.length}',
                          icon: Icons.precision_manufacturing_outlined,
                        ),
                        ErpKpiCard(
                          label: 'Active / Assigned',
                          value:
                              '${scoped.where((a) => a.status == 'assigned' || a.status == 'available').length}',
                          icon: Icons.check_circle_outline_rounded,
                          accentColor: AppColors.statusApprovedText,
                          iconBgColor: AppColors.statusApprovedBg,
                        ),
                        ErpKpiCard(
                          label: 'Under Maintenance',
                          value:
                              '${scoped.where((a) => a.status == 'maintenance').length}',
                          icon: Icons.build_outlined,
                          accentColor: AppColors.statusPendingText,
                          iconBgColor: AppColors.statusPendingBg,
                        ),
                        ErpKpiCard(
                          label: 'Due for Service',
                          value:
                              '${scoped.where((a) => a.nextServiceDue != null).length}',
                          icon: Icons.event_repeat_rounded,
                          accentColor: AppColors.statusInfoText,
                          iconBgColor: AppColors.statusInfoBg,
                        ),
                        ErpKpiCard(
                          label: 'Warranty Expiring',
                          value:
                              '${scoped.where((a) => a.warrantyExpiry != null).length}',
                          icon: Icons.verified_user_outlined,
                        ),
                        ErpKpiCard(
                          label: 'Damage / Loss Cases',
                          value:
                              '${scoped.where((a) => a.status == 'damaged').length}',
                          icon: Icons.report_problem_outlined,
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
                    _categories.map((c) {
                      return Padding(
                        padding: const EdgeInsets.only(right: 8),
                        child: ChoiceChip(
                          selected: _category == c,
                          label: Text(c),
                          onSelected: (_) => setState(() => _category = c),
                        ),
                      );
                    }).toList(),
              ),
            ),
            const SizedBox(height: 12),

            ErpStateWrapper(
              isLoading: state.isLoading,
              error: state.error,
              isEmpty: filtered.isEmpty,
              onRetry:
                  () => ref.read(equipmentProvider.notifier).fetchEquipment(),
              emptyTitle: 'No equipment assets found',
              emptySubtitle:
                  'Assets load live from GET /api/v1/erp/equipment.',
              emptyIcon: Icons.precision_manufacturing_outlined,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  ErpSectionCard(
                    title: 'Equipment Register (${filtered.length})',
                    icon: Icons.inventory_2_outlined,
                    child: Column(
                      children:
                          filtered.map((a) {
                            final isSel = selected?.id == a.id;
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
                                        .read(equipmentProvider.notifier)
                                        .select(a.id),
                                title: Text(
                                  '${a.assetCode.isNotEmpty ? '${a.assetCode} — ' : ''}${a.name}',
                                  softWrap: true,
                                  style: const TextStyle(
                                    fontWeight: FontWeight.w700,
                                    fontSize: 13.5,
                                  ),
                                ),
                                subtitle: Text(
                                  '${a.category} • ${a.storeLocation}${a.assignedUserName.isNotEmpty ? ' • ${a.assignedUserName}' : ''}',
                                ),
                                trailing: ErpStatusChip(label: a.status),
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
    EquipmentAssetModel a, {
    required String currency,
    required bool isEmp,
  }) {
    final tabs =
        isEmp
            ? const [
              'Overview',
              'Usage Records',
              'Maintenance',
              'Documents',
              'History',
            ]
            : const [
              'Overview',
              'Usage Records',
              'Financials',
              'Maintenance',
              'History',
              'Documents',
            ];
    final clamped = _detailTab.clamp(0, tabs.length - 1);
    final label = tabs[clamped];

    return ErpSectionCard(
      title: 'Asset Details — ${a.assetCode.isNotEmpty ? a.assetCode : a.name}',
      subtitle: a.brandModel.isNotEmpty ? a.brandModel : a.category,
      icon: Icons.info_outline_rounded,
      trailing: ErpStatusChip(label: a.conditionStatus),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          ErpPillTabBar(
            tabs: tabs,
            selectedIndex: clamped,
            onChanged: (i) => setState(() => _detailTab = i),
          ),
          const SizedBox(height: 10),
          if (label == 'Overview') ...[
            _kv('Serial No.', a.serialNumber),
            _kv('Category', a.category),
            _kv('Store / Location', a.storeLocation),
            _kv('Custodian', a.assignedUserName),
            _kv('Assigned Project', a.assignedProjectName),
            const SizedBox(height: 10),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                OutlinedButton.icon(
                  onPressed:
                      () => _openMaintenanceDialog(context, a, 'damage_report'),
                  icon: const Icon(Icons.report_problem_outlined, size: 17),
                  label: const Text('Report Damage / Loss'),
                ),
                ElevatedButton.icon(
                  onPressed:
                      () => _openMaintenanceDialog(context, a, 'preventive'),
                  icon: const Icon(Icons.build_outlined, size: 17),
                  label: const Text('Add Maintenance'),
                ),
              ],
            ),
          ] else if (label == 'Financials') ...[
            _kv(
              'Purchase Cost',
              CurrencyFormatter.format(a.purchaseCost, currency: currency),
            ),
            _kv(
              'Salvage Value',
              CurrencyFormatter.format(a.salvageValue, currency: currency),
            ),
            _kv('Useful Life', '${a.usefulLifeYears} years'),
            _kv(
              'Annual Depreciation',
              CurrencyFormatter.format(
                a.annualDepreciation,
                currency: currency,
              ),
            ),
            _kv(
              'Monthly Depreciation',
              CurrencyFormatter.format(
                a.monthlyDepreciation,
                currency: currency,
              ),
            ),
            _kv(
              'Accumulated Depreciation',
              CurrencyFormatter.format(
                a.accumulatedDepreciation,
                currency: currency,
              ),
            ),
            _kv(
              'Current Book Value',
              CurrencyFormatter.format(a.currentBookValue, currency: currency),
            ),
          ] else if (label == 'Usage Records') ...[
            if (a.usageLogs.isEmpty)
              const Text('No field usage records yet.')
            else
              ...a.usageLogs.map(
                (u) => ListTile(
                  dense: true,
                  contentPadding: EdgeInsets.zero,
                  title: Text((u['project_name'] ?? 'Field Use').toString()),
                  subtitle: Text(
                    'Out: ${u['checkout_at'] ?? ''} • In: ${u['checkin_at'] ?? 'Active'}',
                  ),
                ),
              ),
          ] else if (label == 'Maintenance') ...[
            if (a.maintenanceLogs.isEmpty)
              const Text('No maintenance records logged yet.')
            else
              ...a.maintenanceLogs.map(
                (m) => ListTile(
                  dense: true,
                  contentPadding: EdgeInsets.zero,
                  title: Text(
                    (m['maintenance_type'] ?? 'Service').toString(),
                  ),
                  subtitle: Text(
                    '${m['service_date'] ?? ''} • ${m['description'] ?? ''}',
                  ),
                  trailing: ErpStatusChip(
                    label: (m['status'] ?? 'scheduled').toString(),
                  ),
                ),
              ),
          ] else if (label == 'Documents') ...[
            if (a.documents.isEmpty)
              const Text('No warranty cards or certificates attached yet.')
            else
              ...a.documents.map(
                (d) => ListTile(
                  dense: true,
                  leading: const Icon(Icons.description_outlined),
                  title: Text((d['name'] ?? d['url'] ?? 'Document').toString()),
                ),
              ),
          ] else ...[
            Text(
              a.notes.isNotEmpty ? a.notes : 'No custodian history notes yet.',
            ),
          ],
        ],
      ),
    );
  }

  Widget _kv(String k, String v) => Padding(
    padding: const EdgeInsets.only(bottom: 6),
    child: Row(
      children: [
        SizedBox(
          width: 150,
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

  Future<void> _openRegisterDialog(BuildContext context) async {
    final codeCtrl = TextEditingController();
    final nameCtrl = TextEditingController();
    final costCtrl = TextEditingController();
    final serialCtrl = TextEditingController();
    String category = 'GNSS Receiver';

    await showDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setModalState) => AlertDialog(
          title: const Text('Register Equipment'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextField(
                  controller: codeCtrl,
                  decoration: const InputDecoration(
                    labelText: 'Asset Code (e.g. GW-AST-0001)',
                  ),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: nameCtrl,
                  decoration: const InputDecoration(labelText: 'Asset Name'),
                ),
                const SizedBox(height: 10),
                DropdownButtonFormField<String>(
                  initialValue: category,
                  decoration: const InputDecoration(labelText: 'Category'),
                  items:
                      _categories
                          .where((c) => c != 'All')
                          .map(
                            (c) => DropdownMenuItem(value: c, child: Text(c)),
                          )
                          .toList(),
                  onChanged: (v) {
                    if (v != null) setModalState(() => category = v);
                  },
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: serialCtrl,
                  decoration: const InputDecoration(
                    labelText: 'Serial Number',
                  ),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: costCtrl,
                  keyboardType: TextInputType.number,
                  decoration: const InputDecoration(
                    labelText: 'Purchase Cost (৳)',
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
                if (nameCtrl.text.trim().isEmpty) return;
                await ref.read(equipmentProvider.notifier).mutate(
                  (r) => r.createEquipment({
                    'assetCode': codeCtrl.text.trim(),
                    'name': nameCtrl.text.trim(),
                    'category': category,
                    'serialNumber': serialCtrl.text.trim(),
                    'purchaseCost':
                        double.tryParse(costCtrl.text.trim()) ?? 0.0,
                  }),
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

  Future<void> _openMaintenanceDialog(
    BuildContext context,
    EquipmentAssetModel a,
    String type,
  ) async {
    final descCtrl = TextEditingController();
    final costCtrl = TextEditingController();
    await showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(
          type == 'damage_report' ? 'Report Damage / Loss' : 'Log Maintenance',
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: descCtrl,
              maxLines: 3,
              decoration: const InputDecoration(labelText: 'Description'),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: costCtrl,
              keyboardType: TextInputType.number,
              decoration: const InputDecoration(
                labelText: 'Estimated Cost (৳)',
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
              if (descCtrl.text.trim().isEmpty) return;
              await ref.read(equipmentProvider.notifier).mutate(
                (r) => r.addMaintenance(a.id, {
                  'maintenanceType': type,
                  'description': descCtrl.text.trim(),
                  'costBdt': double.tryParse(costCtrl.text.trim()) ?? 0.0,
                }),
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
