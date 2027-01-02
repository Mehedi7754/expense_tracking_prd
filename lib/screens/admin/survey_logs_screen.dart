import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import '../../core/constants/app_colors.dart';
import '../../core/routing/route_paths.dart';
import '../../core/utils/currency_formatter.dart';
import '../../core/widgets/erp_ui_widgets.dart';
import '../../models/admin_erp_models.dart';
import '../../models/user_role.dart';
import '../../state/admin_erp_provider.dart';
import '../../state/auth_provider.dart';
import '../../state/company_config_provider.dart';
import '../../state/project_provider.dart';

/// Survey Activity Logs screen (`03-admin/slide-15.jpg` & `slide-16.jpg`).
/// Includes 5-stage field workflow stepper & event-based GPS privacy notice.
class SurveyLogsScreen extends ConsumerStatefulWidget {
  const SurveyLogsScreen({super.key});

  @override
  ConsumerState<SurveyLogsScreen> createState() => _SurveyLogsScreenState();
}

class _SurveyLogsScreenState extends ConsumerState<SurveyLogsScreen> {
  static const _stages = [
    '1. Site Arrival (GPS Verified)',
    '2. Control Points Established',
    '3. Field Measurement / Flight',
    '4. Photo Documentation',
    '5. Raw Data & Report Upload',
  ];

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback(
      (_) => ref.read(surveyLogsProvider.notifier).fetchLogs(),
    );
  }

  @override
  Widget build(BuildContext context) {
    final user = ref.watch(authProvider.select((s) => s.currentUser));
    final role = user?.role ?? UserRole.projectMember;
    final isEmp = role == UserRole.projectMember;
    final canReview = role.isAdmin || role == UserRole.projectManager;
    final config = ref.watch(companyConfigProvider);
    final state = ref.watch(surveyLogsProvider);

    final scoped =
        isEmp && user != null
            ? state.items.where((l) => l.leadUserId == user.id).toList()
            : state.items;
    final selected =
        scoped.isEmpty
            ? null
            : (scoped.where((l) => l.id == state.selectedId).firstOrNull ??
                scoped.first);

    final evidenceTotal = scoped.fold<int>(
      0,
      (s, l) => s + l.evidenceFiles.length,
    );

    return ErpModuleScaffold(
      title: isEmp ? 'My Survey Activity Logs' : 'Survey Activity Logs',
      subtitle: 'Administration • Event-Based GPS Only',
      currentRoute: RoutePaths.surveyLogs,
      floatingActionButton: FloatingActionButton.extended(
        backgroundColor: AppColors.primary,
        foregroundColor: Colors.white,
        onPressed: () => _openAddLogDialog(context),
        icon: const Icon(Icons.add_location_alt_outlined),
        label: const Text('Add Survey Log'),
      ),
      body: RefreshIndicator(
        onRefresh: () => ref.read(surveyLogsProvider.notifier).fetchLogs(),
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 96),
          children: [
            Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: AppColors.activePill,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: AppColors.indigoBorder),
              ),
              child: const Text(
                'GPS coordinates are captured strictly for approved field survey events — never continuous personal location tracking.',
                style: TextStyle(
                  fontSize: 11.5,
                  fontWeight: FontWeight.w600,
                  color: AppColors.deepBrand,
                ),
              ),
            ),
            const SizedBox(height: 12),

            ErpKpiGrid(
              cards: [
                ErpKpiCard(
                  label: isEmp ? 'My Assigned Surveys' : 'Total Surveys',
                  value: '${scoped.length}',
                  icon: Icons.map_outlined,
                ),
                ErpKpiCard(
                  label: 'Active Field Visits',
                  value:
                      '${scoped.where((l) => l.status == 'on_field').length}',
                  icon: Icons.directions_walk_rounded,
                  accentColor: AppColors.statusInfoText,
                  iconBgColor: AppColors.statusInfoBg,
                ),
                ErpKpiCard(
                  label: 'Approved Visits',
                  value:
                      '${scoped.where((l) => l.status == 'approved').length}',
                  icon: Icons.verified_outlined,
                  accentColor: AppColors.statusApprovedText,
                  iconBgColor: AppColors.statusApprovedBg,
                ),
                ErpKpiCard(
                  label: 'Pending Review',
                  value:
                      '${scoped.where((l) => l.status == 'submitted').length}',
                  icon: Icons.rate_review_outlined,
                  accentColor: AppColors.statusPendingText,
                  iconBgColor: AppColors.statusPendingBg,
                ),
                ErpKpiCard(
                  label: 'Uploaded Evidence',
                  value: '$evidenceTotal',
                  icon: Icons.photo_library_outlined,
                ),
                ErpKpiCard(
                  label: 'Revision Needed',
                  value:
                      '${scoped.where((l) => l.status == 'revision_requested').length}',
                  icon: Icons.edit_note_rounded,
                  accentColor: AppColors.statusRejectedText,
                  iconBgColor: AppColors.statusRejectedBg,
                ),
              ],
            ),
            const SizedBox(height: 12),

            ErpStateWrapper(
              isLoading: state.isLoading,
              error: state.error,
              isEmpty: scoped.isEmpty,
              onRetry: () => ref.read(surveyLogsProvider.notifier).fetchLogs(),
              emptyTitle: 'No survey activity logs yet',
              emptySubtitle:
                  'Survey logs load live from GET /api/v1/erp/survey-logs.',
              emptyIcon: Icons.map_outlined,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  ErpSectionCard(
                    title: 'Survey Log Directory (${scoped.length})',
                    icon: Icons.list_alt_rounded,
                    child: Column(
                      children:
                          scoped.map((l) {
                            final isSel = selected?.id == l.id;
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
                                        .read(surveyLogsProvider.notifier)
                                        .select(l.id),
                                title: Text(
                                  '${l.logCode.isNotEmpty ? '${l.logCode} — ' : ''}${l.siteLocation}',
                                  softWrap: true,
                                  style: const TextStyle(
                                    fontWeight: FontWeight.w700,
                                    fontSize: 13.5,
                                  ),
                                ),
                                subtitle: Text(
                                  '${l.visitDate} • Stage ${l.workflowStage}/5 • ${l.leadUserName}',
                                ),
                                trailing: ErpStatusChip(label: l.status),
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
                      currency: config.currencyCode,
                      canReview: canReview,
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
    SurveyLogModel log, {
    required String currency,
    required bool canReview,
  }) {
    return ErpSectionCard(
      title: 'Field Visit — ${log.logCode.isNotEmpty ? log.logCode : log.siteLocation}',
      subtitle: '${log.projectName} • ${log.visitDate}',
      icon: Icons.explore_outlined,
      trailing: ErpStatusChip(label: log.status),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Objective: ${log.objective}',
            style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
          ),
          const SizedBox(height: 8),
          Text(
            'Field Cost: ${CurrencyFormatter.format(log.surveyCostBdt, currency: currency)}',
            style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 12),
          const Text(
            '5-Stage Field Progress',
            style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 6),
          ...List.generate(_stages.length, (idx) {
            final stepNum = idx + 1;
            final done = stepNum <= log.workflowStage;
            return Padding(
              padding: const EdgeInsets.only(bottom: 5),
              child: Row(
                children: [
                  Icon(
                    done
                        ? Icons.check_circle_rounded
                        : Icons.radio_button_unchecked_rounded,
                    size: 18,
                    color:
                        done
                            ? AppColors.statusApprovedText
                            : AppColors.textMuted,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      _stages[idx],
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: done ? FontWeight.w700 : FontWeight.w500,
                      ),
                    ),
                  ),
                ],
              ),
            );
          }),
          if (log.equipmentNames.isNotEmpty) ...[
            const SizedBox(height: 10),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children:
                  log.equipmentNames
                      .map((e) => ErpStatusChip(label: e, tone: ErpStatusTone.info))
                      .toList(),
            ),
          ],
          if (log.evidenceFiles.isNotEmpty) ...[
            const SizedBox(height: 10),
            const Text(
              'Collected Evidence & Spatial Files',
              style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700),
            ),
            ...log.evidenceFiles.map(
              (f) => ListTile(
                dense: true,
                contentPadding: EdgeInsets.zero,
                leading: const Icon(Icons.insert_drive_file_outlined, size: 18),
                title: Text((f['name'] ?? f['url'] ?? 'Evidence').toString()),
                subtitle: Text((f['type'] ?? '').toString()),
              ),
            ),
          ],
          if (canReview) ...[
            const SizedBox(height: 12),
            Wrap(
              spacing: 8,
              children: [
                ElevatedButton.icon(
                  onPressed:
                      () => ref.read(surveyLogsProvider.notifier).mutate(
                        (r) => r.decideSurveyLog(log.id, 'approved'),
                      ),
                  icon: const Icon(Icons.check_rounded, size: 17),
                  label: const Text('Approve Visit'),
                ),
                OutlinedButton.icon(
                  onPressed:
                      () => ref.read(surveyLogsProvider.notifier).mutate(
                        (r) => r.decideSurveyLog(log.id, 'revision_requested'),
                      ),
                  icon: const Icon(Icons.edit_note_rounded, size: 17),
                  label: const Text('Request Revision'),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }

  Future<void> _openAddLogDialog(BuildContext context) async {
    final projects = ref.read(projectProvider);
    String? projectId = projects.isNotEmpty ? projects.first.id : null;
    final locationCtrl = TextEditingController();
    final objectiveCtrl = TextEditingController();
    final costCtrl = TextEditingController();
    int stage = 1;

    await showDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setModalState) => AlertDialog(
          title: const Text('Add Survey Activity Log'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                DropdownButtonFormField<String?>(
                  initialValue: projectId,
                  decoration: const InputDecoration(labelText: 'Project'),
                  items:
                      projects
                          .map(
                            (p) => DropdownMenuItem<String?>(
                              value: p.id,
                              child: Text(p.name),
                            ),
                          )
                          .toList(),
                  onChanged: (v) => setModalState(() => projectId = v),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: locationCtrl,
                  decoration: const InputDecoration(
                    labelText: 'Site Location',
                  ),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: objectiveCtrl,
                  maxLines: 2,
                  decoration: const InputDecoration(
                    labelText: 'Survey Objective',
                  ),
                ),
                const SizedBox(height: 10),
                DropdownButtonFormField<int>(
                  initialValue: stage,
                  decoration: const InputDecoration(
                    labelText: 'Workflow Stage (1–5)',
                  ),
                  items: List.generate(
                    5,
                    (i) => DropdownMenuItem(
                      value: i + 1,
                      child: Text(_stages[i]),
                    ),
                  ),
                  onChanged: (v) {
                    if (v != null) setModalState(() => stage = v);
                  },
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: costCtrl,
                  keyboardType: TextInputType.number,
                  decoration: const InputDecoration(
                    labelText: 'Field Visit Cost (৳)',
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
                if (locationCtrl.text.trim().isEmpty ||
                    objectiveCtrl.text.trim().isEmpty) {
                  return;
                }
                await ref.read(surveyLogsProvider.notifier).mutate(
                  (r) => r.createSurveyLog({
                    'projectId': projectId,
                    'visitDate': DateFormat('yyyy-MM-dd').format(
                      DateTime.now(),
                    ),
                    'siteLocation': locationCtrl.text.trim(),
                    'objective': objectiveCtrl.text.trim(),
                    'workflowStage': stage,
                    'surveyCostBdt':
                        double.tryParse(costCtrl.text.trim()) ?? 0.0,
                  }),
                );
                if (ctx.mounted) Navigator.of(ctx).pop();
              },
              child: const Text('Submit'),
            ),
          ],
        ),
      ),
    );
  }
}
