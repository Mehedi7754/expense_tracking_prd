import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../core/constants/app_colors.dart';
import '../../core/routing/route_paths.dart';
import '../../core/widgets/erp_ui_widgets.dart';
import '../../models/user_role.dart';
import '../../state/auth_provider.dart';
import '../../state/operations_erp_provider.dart';

/// Reports & Exports Center (`05-procurement-chat-notifications-reports/slide-20.jpg`).
/// Admin: 4 KPIs, 9 canonical report categories (filtering CRM/VAT by RBAC),
/// live preview, recurring schedule automation, document retrieval.
/// Employee: 5 KPIs, 6 personal report categories, quick actions.
class ReportsScreen extends ConsumerStatefulWidget {
  const ReportsScreen({super.key});

  @override
  ConsumerState<ReportsScreen> createState() => _ReportsScreenState();
}

class _ReportsScreenState extends ConsumerState<ReportsScreen> {
  int _selectedCategory = 0;
  String _format = 'XLSX';

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final role = ref.read(authProvider).currentUser?.role;
      if (role != null && role != UserRole.projectMember) {
        ref.read(reportsHubProvider.notifier).fetch();
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final role =
        ref.watch(authProvider.select((s) => s.currentUser?.role)) ??
        UserRole.projectMember;
    final isEmp = role == UserRole.projectMember;
    final hubState = ref.watch(reportsHubProvider);
    final hub = hubState.data;

    final categories =
        isEmp
            ? const [
              'My Timesheet Reports',
              'Attendance & Leave',
              'Payroll & Payslips',
              'Expenses & Reimbursements',
              'My Project Reports',
              'My Documents',
            ]
            : [
              'Employee Timesheet Reports',
              'HR & Attendance Reports',
              'Leave, Payroll & Advances',
              'Project Finance & Profitability',
              if (role.canAccessCrm) 'Client Billing & Collections',
              'Equipment & Asset Reports',
              'Office Admin, Cash & Bank',
              if (role.canAccessVatTax) 'VAT, Tax & Audit',
              'Document Retrieval',
            ];

    final clamped = _selectedCategory.clamp(0, categories.length - 1);

    return ErpModuleScaffold(
      title: isEmp ? 'My Reports & Exports' : 'Reports & Exports',
      subtitle: isEmp ? 'Personal Scope' : 'Report Center & Automation',
      currentRoute: RoutePaths.reports,
      floatingActionButton:
          !isEmp && (role.isAdmin || role == UserRole.financeManager)
              ? FloatingActionButton.extended(
                backgroundColor: AppColors.primary,
                foregroundColor: Colors.white,
                onPressed:
                    () => _openScheduleDialog(context, categories[clamped]),
                icon: const Icon(Icons.schedule_send_outlined),
                label: const Text('Schedule'),
              )
              : null,
      body: RefreshIndicator(
        onRefresh: () async {
          if (!isEmp) {
            await ref.read(reportsHubProvider.notifier).fetch();
          }
        },
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 96),
          children: [
            ErpKpiGrid(
              cards:
                  isEmp
                      ? [
                        ErpKpiCard(
                          label: 'My Available Reports',
                          value: '${categories.length}',
                          icon: Icons.analytics_outlined,
                        ),
                        const ErpKpiCard(
                          label: 'Downloads This Month',
                          value: '0',
                          icon: Icons.download_outlined,
                        ),
                        ErpKpiCard(
                          label: 'My Documents',
                          value: '${hub.documentRecords}',
                          icon: Icons.folder_copy_outlined,
                        ),
                        const ErpKpiCard(
                          label: 'Pending Submissions',
                          value: '0',
                          icon: Icons.pending_actions_outlined,
                        ),
                      ]
                      : [
                        ErpKpiCard(
                          label: 'Generated Reports',
                          value: '${hub.generatedReports}',
                          icon: Icons.analytics_outlined,
                        ),
                        ErpKpiCard(
                          label: 'Scheduled Reports',
                          value: '${hub.scheduledReports}',
                          icon: Icons.schedule_send_outlined,
                          accentColor: AppColors.statusInfoText,
                          iconBgColor: AppColors.statusInfoBg,
                        ),
                        ErpKpiCard(
                          label: 'Export Jobs',
                          value: '${hub.exportJobs}',
                          icon: Icons.download_done_rounded,
                          accentColor: AppColors.statusApprovedText,
                          iconBgColor: AppColors.statusApprovedBg,
                        ),
                        ErpKpiCard(
                          label: 'Document Records',
                          value: '${hub.documentRecords}',
                          icon: Icons.folder_copy_outlined,
                        ),
                      ],
            ),
            const SizedBox(height: 10),

            ErpPillTabBar(
              tabs: categories,
              selectedIndex: clamped,
              onChanged: (i) => setState(() => _selectedCategory = i),
            ),
            const SizedBox(height: 10),

            ErpSectionCard(
              title: categories[clamped],
              subtitle: 'Select export format to generate or schedule',
              icon: Icons.description_outlined,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Wrap(
                    spacing: 8,
                    children:
                        ['XLSX', 'CSV', 'PDF'].map((f) {
                          return ChoiceChip(
                            selected: _format == f,
                            label: Text(f),
                            onSelected: (_) => setState(() => _format = f),
                          );
                        }).toList(),
                  ),
                  const SizedBox(height: 12),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      ElevatedButton.icon(
                        onPressed: () {
                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(
                              content: Text(
                                'Export queued: ${categories[clamped]} ($_format)',
                              ),
                            ),
                          );
                        },
                        icon: const Icon(Icons.download_rounded, size: 17),
                        label: Text('Export $_format'),
                      ),
                      if (isEmp)
                        OutlinedButton.icon(
                          onPressed: () => context.push(RoutePaths.mySalary),
                          icon: const Icon(Icons.payments_outlined, size: 17),
                          label: const Text('Download Payslip'),
                        ),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(height: 12),

            if (!isEmp) ...[
              ErpSectionCard(
                title: 'Scheduled Reports (${hub.schedules.length})',
                icon: Icons.autorenew_rounded,
                child:
                    hub.schedules.isEmpty
                        ? const Text(
                          'No recurring schedules configured yet (GET /api/v1/erp/reports-hub).',
                        )
                        : Column(
                          children:
                              hub.schedules
                                  .map(
                                    (s) => SwitchListTile(
                                      contentPadding: EdgeInsets.zero,
                                      title: Text(
                                        (s['report_name'] ?? 'Schedule')
                                            .toString(),
                                      ),
                                      subtitle: Text(
                                        '${s['frequency'] ?? 'monthly'} • ${s['export_format'] ?? 'XLSX'}',
                                      ),
                                      value: s['is_active'] == true,
                                      onChanged: (v) {
                                        ref
                                            .read(reportsHubProvider.notifier)
                                            .mutate(
                                              (r) => r.toggleReportSchedule(
                                                (s['id'] ?? '').toString(),
                                                v,
                                              ),
                                            );
                                      },
                                    ),
                                  )
                                  .toList(),
                        ),
              ),
              const SizedBox(height: 12),
            ],

            ErpSectionCard(
              title: 'Document Retrieval (${hub.documents.length})',
              icon: Icons.find_in_page_outlined,
              child:
                  hub.documents.isEmpty
                      ? const Text('No retrievable document attachments yet.')
                      : Column(
                        children:
                            hub.documents
                                .take(10)
                                .map(
                                  (d) => ListTile(
                                    dense: true,
                                    contentPadding: EdgeInsets.zero,
                                    leading: const Icon(
                                      Icons.insert_drive_file_outlined,
                                      size: 18,
                                    ),
                                    title: Text(
                                      (d['name'] ?? d['document_name'] ?? 'Doc')
                                          .toString(),
                                    ),
                                    subtitle: Text(
                                      (d['category'] ?? '').toString(),
                                    ),
                                  ),
                                )
                                .toList(),
                      ),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _openScheduleDialog(
    BuildContext context,
    String category,
  ) async {
    final nameCtrl = TextEditingController(text: category);
    String frequency = 'monthly';
    await showDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setModalState) => AlertDialog(
          title: const Text('Schedule Recurring Report'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: nameCtrl,
                decoration: const InputDecoration(labelText: 'Report Name'),
              ),
              const SizedBox(height: 10),
              DropdownButtonFormField<String>(
                initialValue: frequency,
                decoration: const InputDecoration(labelText: 'Frequency'),
                items: const [
                  DropdownMenuItem(value: 'daily', child: Text('Daily')),
                  DropdownMenuItem(value: 'weekly', child: Text('Weekly')),
                  DropdownMenuItem(value: 'monthly', child: Text('Monthly')),
                  DropdownMenuItem(
                    value: 'quarterly',
                    child: Text('Quarterly'),
                  ),
                ],
                onChanged: (v) {
                  if (v != null) setModalState(() => frequency = v);
                },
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
                await ref.read(reportsHubProvider.notifier).mutate(
                  (r) => r.createReportSchedule({
                    'reportCategory': category,
                    'reportName': nameCtrl.text.trim(),
                    'frequency': frequency,
                    'exportFormat': _format,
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
}
