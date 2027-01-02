import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import '../../core/constants/app_colors.dart';
import '../../core/routing/route_paths.dart';
import '../../core/utils/currency_formatter.dart';
import '../../core/widgets/erp_ui_widgets.dart';
import '../../models/project_model.dart';
import '../../models/project_tracking_models.dart';
import '../../models/task_model.dart';
import '../../models/user_role.dart';
import '../../state/auth_provider.dart';
import '../../state/company_config_provider.dart';
import '../../state/project_erp_provider.dart';
import '../../state/project_provider.dart';
import '../../state/task_provider.dart';

/// Canonical Project Tracking & Documentation workspace (`02-project` slides
/// 17/18, 22/23, 27/28, 39/44, 45, 46):
/// - Admin/PM: 6 tabs (`Overview`, `Documents & Repository` [Admin-only],
///   `Tasks & Milestones`, `Progress Tracking`, `Deliverables & Submission`,
///   `Costs & Finance`).
/// - Employee: 4 summarized tabs (`My Projects`, `My Tasks & Progress`,
///   `Deliverables & Documents`, `Cost & Expenditure`).
class ProjectTrackingScreen extends ConsumerStatefulWidget {
  final String? initialTab;
  final String? initialProjectId;

  const ProjectTrackingScreen({
    super.key,
    this.initialTab,
    this.initialProjectId,
  });

  @override
  ConsumerState<ProjectTrackingScreen> createState() =>
      _ProjectTrackingScreenState();
}

class _ProjectTrackingScreenState extends ConsumerState<ProjectTrackingScreen> {
  int _tabIndex = 0;
  String? _selectedProjectId;
  String _selectedFolder = 'All';
  bool _milestoneGanttView = true;

  static const _folders = [
    'All',
    'Contracts',
    'Technical Reports',
    'Drawings & Maps',
    'Field Photos',
    'Deliverables',
    'Invoices',
    'Supporting Docs',
  ];

  static const _requiredDocs = [
    'Proposal',
    'Contract / Agreement',
    'Work Order',
    'Survey Report',
    'Final Deliverables',
    'As-Built Drawings / Maps',
    'Project Closeout Report',
  ];

  @override
  void initState() {
    super.initState();
    _selectedProjectId = widget.initialProjectId;
    _tabIndex = _resolveInitialTab(widget.initialTab);
    WidgetsBinding.instance.addPostFrameCallback((_) => _reload());
  }

  int _resolveInitialTab(String? key) {
    switch ((key ?? '').toLowerCase()) {
      case 'documents':
        return 1;
      case 'milestones':
      case 'tasks':
        return 2;
      case 'progress':
        return 3;
      case 'deliverables':
        return 4;
      case 'costs':
        return 5;
      default:
        return 0;
    }
  }

  void _reload() {
    ref
        .read(projectTrackingProvider.notifier)
        .fetchTracking(projectId: _selectedProjectId);
  }

  @override
  Widget build(BuildContext context) {
    final user = ref.watch(authProvider.select((s) => s.currentUser));
    final role = user?.role ?? UserRole.projectMember;
    final isEmp = role == UserRole.projectMember;
    final canAdminDocs = role.canAccessProjectDocumentsRepo;
    final config = ref.watch(companyConfigProvider);
    final projects = ref.watch(projectProvider);
    final tasks = ref.watch(taskProvider);
    final trackingState = ref.watch(projectTrackingProvider);
    final bundle = trackingState.bundle;

    final tabs =
        isEmp
            ? const [
              'My Projects',
              'My Tasks & Progress',
              'Deliverables & Documents',
              'Cost & Expenditure',
            ]
            : [
              'Overview',
              if (canAdminDocs) 'Documents & Repository',
              'Tasks & Milestones',
              'Progress Tracking',
              'Deliverables & Submission',
              'Costs & Finance',
            ];

    final clampedTab = _tabIndex.clamp(0, tabs.length - 1);
    final tabLabel = tabs[clampedTab];

    final visibleProjects =
        user == null
            ? projects
            : (role.canViewAllProjects
                ? projects
                : projects.where((p) => p.hasMember(user.id)).toList());

    return ErpModuleScaffold(
      title: isEmp ? 'My Project Tracking' : 'Project Tracking & Documentation',
      subtitle: 'Projects',
      currentRoute: RoutePaths.projectTracking,
      bottomNavIndex: 2,
      body: RefreshIndicator(
        onRefresh: () async => _reload(),
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 28),
          children: [
            // Project switcher
            DropdownButtonFormField<String?>(
              initialValue:
                  visibleProjects.any((p) => p.id == _selectedProjectId)
                      ? _selectedProjectId
                      : null,
              decoration: const InputDecoration(
                labelText: 'Project Scope',
                isDense: true,
              ),
              items: [
                const DropdownMenuItem<String?>(
                  value: null,
                  child: Text('All Projects (Portfolio View)'),
                ),
                ...visibleProjects.map(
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
            const SizedBox(height: 10),

            ErpPillTabBar(
              tabs: tabs,
              selectedIndex: clampedTab,
              onChanged: (i) => setState(() => _tabIndex = i),
            ),
            const SizedBox(height: 10),

            ErpStateWrapper(
              isLoading: trackingState.isLoading,
              error: trackingState.error,
              isEmpty: false,
              onRetry: _reload,
              child: _buildTabBody(
                context,
                tabLabel,
                bundle: bundle,
                role: role,
                projects: visibleProjects,
                tasks: tasks,
                currency: config.currencyCode,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildTabBody(
    BuildContext context,
    String tabLabel, {
    required ProjectTrackingBundle bundle,
    required UserRole role,
    required List<ProjectModel> projects,
    required List<TaskModel> tasks,
    required String currency,
  }) {
    final completedTasks =
        tasks
            .where((t) => t.status.name.toLowerCase() == 'completed')
            .length;
    final overdueTasks =
        tasks.where((t) => t.dueDate.isBefore(DateTime.now()) && t.status.name.toLowerCase() != 'completed').length;

    if (tabLabel == 'Overview' || tabLabel == 'My Projects') {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          ErpKpiGrid(
            cards: [
              ErpKpiCard(
                label: 'Total Projects',
                value: '${projects.length}',
                icon: Icons.folder_outlined,
              ),
              ErpKpiCard(
                label: 'Active Projects',
                value:
                    '${projects.where((p) => p.status == ProjectStatus.ongoing).length}',
                icon: Icons.play_circle_outline_rounded,
                accentColor: AppColors.statusApprovedText,
                iconBgColor: AppColors.statusApprovedBg,
              ),
              ErpKpiCard(
                label: 'Total Tasks',
                value: '${tasks.length}',
                icon: Icons.task_alt_rounded,
                accentColor: AppColors.statusInfoText,
                iconBgColor: AppColors.statusInfoBg,
              ),
              ErpKpiCard(
                label: 'Completed Tasks',
                value: '$completedTasks',
                icon: Icons.check_circle_outline_rounded,
                accentColor: AppColors.statusApprovedText,
                iconBgColor: AppColors.statusApprovedBg,
              ),
              ErpKpiCard(
                label: 'Pending Tasks',
                value: '${(tasks.length - completedTasks - overdueTasks).clamp(0, tasks.length)}',
                icon: Icons.pending_outlined,
                accentColor: AppColors.statusPendingText,
                iconBgColor: AppColors.statusPendingBg,
              ),
              ErpKpiCard(
                label: 'Overdue Tasks',
                value: '$overdueTasks',
                icon: Icons.warning_amber_rounded,
                accentColor: AppColors.statusRejectedText,
                iconBgColor: AppColors.statusRejectedBg,
              ),
            ],
          ),
          const SizedBox(height: 12),
          ErpSectionCard(
            title: 'Upcoming Milestones (${bundle.milestones.length})',
            icon: Icons.flag_outlined,
            child:
                bundle.milestones.isEmpty
                    ? const Text('No milestones recorded yet.')
                    : Column(
                      children:
                          bundle.milestones.take(5).map((m) {
                            return ListTile(
                              dense: true,
                              contentPadding: EdgeInsets.zero,
                              title: Text('${m.milestoneCode} — ${m.title}'),
                              subtitle: Text('Due ${m.dueDate} • ${m.progressPct}%'),
                              trailing: ErpStatusChip(label: m.status),
                            );
                          }).toList(),
                    ),
          ),
        ],
      );
    }

    if (tabLabel == 'Documents & Repository') {
      // Strictly Admin-only per 02-project/slide-18.jpg
      final filteredDocs =
          _selectedFolder == 'All'
              ? bundle.documents
              : bundle.documents
                  .where((d) => d.folderCategory == _selectedFolder)
                  .toList();
      final totalBytes = bundle.documents.fold<int>(
        0,
        (s, d) => s + d.fileSizeBytes,
      );
      final doneChecklist =
          _requiredDocs
              .where(
                (req) => bundle.documents.any(
                  (d) =>
                      (d.checklistKey ?? d.documentName)
                          .toLowerCase()
                          .contains(req.toLowerCase()),
                ),
              )
              .length;

      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: AppColors.activePill,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: AppColors.indigoBorder),
            ),
            child: const Text(
              'ADMIN-ONLY MASTER REPOSITORY — New uploads create a new version (v1.0 → v1.1) and never overwrite prior files.',
              style: TextStyle(
                fontSize: 11.5,
                fontWeight: FontWeight.w700,
                color: AppColors.deepBrand,
              ),
            ),
          ),
          const SizedBox(height: 10),
          ErpKpiGrid(
            cards: [
              ErpKpiCard(
                label: 'Total Documents',
                value: '${bundle.documents.length}',
                icon: Icons.folder_copy_outlined,
              ),
              ErpKpiCard(
                label: 'Approved',
                value:
                    '${bundle.documents.where((d) => d.status == 'approved').length}',
                icon: Icons.verified_outlined,
                accentColor: AppColors.statusApprovedText,
                iconBgColor: AppColors.statusApprovedBg,
              ),
              ErpKpiCard(
                label: 'Under Review',
                value:
                    '${bundle.documents.where((d) => d.status == 'under_review' || d.status == 'submitted').length}',
                icon: Icons.rate_review_outlined,
                accentColor: AppColors.statusPendingText,
                iconBgColor: AppColors.statusPendingBg,
              ),
              ErpKpiCard(
                label: 'Storage Used',
                value: '${(totalBytes / (1024 * 1024)).toStringAsFixed(2)} MB',
                icon: Icons.cloud_outlined,
              ),
            ],
          ),
          const SizedBox(height: 10),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children:
                  _folders.map((f) {
                    return Padding(
                      padding: const EdgeInsets.only(right: 8),
                      child: ChoiceChip(
                        selected: _selectedFolder == f,
                        label: Text(f),
                        onSelected: (_) => setState(() => _selectedFolder = f),
                      ),
                    );
                  }).toList(),
            ),
          ),
          const SizedBox(height: 10),
          ErpSectionCard(
            title: 'Project Documents (${filteredDocs.length})',
            icon: Icons.description_outlined,
            trailing: TextButton.icon(
              onPressed: () => _openUploadDocDialog(context),
              icon: const Icon(Icons.upload_file_rounded, size: 17),
              label: const Text('Upload'),
            ),
            child:
                filteredDocs.isEmpty
                    ? const Text('No documents in this folder yet.')
                    : Column(
                      children:
                          filteredDocs.map((doc) {
                            return ListTile(
                              contentPadding: EdgeInsets.zero,
                              leading: const Icon(
                                Icons.insert_drive_file_outlined,
                              ),
                              title: Text(
                                '${doc.documentName} (${doc.versionLabel})',
                                softWrap: true,
                                style: const TextStyle(
                                  fontWeight: FontWeight.w700,
                                  fontSize: 13,
                                ),
                              ),
                              subtitle: Text(
                                '${doc.folderCategory} • ${doc.uploadedByName}',
                              ),
                              trailing: PopupMenuButton<String>(
                                child: ErpStatusChip(label: doc.status),
                                onSelected: (status) {
                                  ref
                                      .read(projectTrackingProvider.notifier)
                                      .mutate(
                                        (r) => r.reviewDocument(doc.id, {
                                          'status': status,
                                        }),
                                      );
                                },
                                itemBuilder:
                                    (_) => const [
                                      PopupMenuItem(
                                        value: 'approved',
                                        child: Text('Approve'),
                                      ),
                                      PopupMenuItem(
                                        value: 'under_review',
                                        child: Text('Request Revision'),
                                      ),
                                      PopupMenuItem(
                                        value: 'rejected',
                                        child: Text('Reject'),
                                      ),
                                    ],
                              ),
                            );
                          }).toList(),
                    ),
          ),
          const SizedBox(height: 12),
          ErpSectionCard(
            title: 'Required Documents Checklist',
            subtitle:
                '$doneChecklist of ${_requiredDocs.length} Completed (${((doneChecklist / _requiredDocs.length) * 100).round()}%)',
            icon: Icons.checklist_rounded,
            child: Column(
              children:
                  _requiredDocs.map((req) {
                    final present = bundle.documents.any(
                      (d) => (d.checklistKey ?? d.documentName)
                          .toLowerCase()
                          .contains(req.toLowerCase()),
                    );
                    return ListTile(
                      dense: true,
                      contentPadding: EdgeInsets.zero,
                      leading: Icon(
                        present
                            ? Icons.check_circle_rounded
                            : Icons.radio_button_unchecked_rounded,
                        color:
                            present
                                ? AppColors.statusApprovedText
                                : AppColors.textMuted,
                        size: 20,
                      ),
                      title: Text(req),
                    );
                  }).toList(),
            ),
          ),
        ],
      );
    }

    if (tabLabel == 'Tasks & Milestones' || tabLabel == 'My Tasks & Progress') {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              ChoiceChip(
                selected: _milestoneGanttView,
                label: const Text('Gantt'),
                onSelected: (_) => setState(() => _milestoneGanttView = true),
              ),
              const SizedBox(width: 8),
              ChoiceChip(
                selected: !_milestoneGanttView,
                label: const Text('List'),
                onSelected: (_) => setState(() => _milestoneGanttView = false),
              ),
              const Spacer(),
              if (role.isAdmin || role == UserRole.projectManager)
                TextButton.icon(
                  onPressed: () => _openAddMilestoneDialog(context),
                  icon: const Icon(Icons.add_rounded, size: 17),
                  label: const Text('Milestone'),
                ),
            ],
          ),
          const SizedBox(height: 8),
          ErpSectionCard(
            title: 'Milestone Timeline (${bundle.milestones.length})',
            icon: Icons.timeline_rounded,
            child:
                bundle.milestones.isEmpty
                    ? const Text('No milestones defined yet.')
                    : Column(
                      children:
                          bundle.milestones.map((m) {
                            return Padding(
                              padding: const EdgeInsets.only(bottom: 10),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Row(
                                    mainAxisAlignment:
                                        MainAxisAlignment.spaceBetween,
                                    children: [
                                      Expanded(
                                        child: Text(
                                          '${m.milestoneCode} — ${m.title}',
                                          softWrap: true,
                                          style: const TextStyle(
                                            fontWeight: FontWeight.w700,
                                            fontSize: 13,
                                          ),
                                        ),
                                      ),
                                      ErpStatusChip(label: m.status),
                                    ],
                                  ),
                                  const SizedBox(height: 4),
                                  if (_milestoneGanttView) ...[
                                    ClipRRect(
                                      borderRadius: BorderRadius.circular(6),
                                      child: LinearProgressIndicator(
                                        value: m.progressPct / 100.0,
                                        minHeight: 10,
                                        backgroundColor: AppColors.activePill,
                                        color: AppColors.primary,
                                      ),
                                    ),
                                    const SizedBox(height: 2),
                                  ],
                                  Text(
                                    '${m.startDate} → ${m.dueDate} • ${m.progressPct}%${m.blockerNote != null && m.blockerNote!.isNotEmpty ? ' • Blocker: ${m.blockerNote}' : ''}',
                                    style: TextStyle(
                                      fontSize: 11.5,
                                      color: AppColors.getTextMuted(context),
                                    ),
                                  ),
                                ],
                              ),
                            );
                          }).toList(),
                    ),
          ),
          const SizedBox(height: 12),
          ErpSectionCard(
            title: 'Assigned Tasks (${tasks.length})',
            icon: Icons.task_alt_rounded,
            trailing: TextButton(
              onPressed: () => context.push(RoutePaths.tasks),
              child: const Text('Open Tasks'),
            ),
            child:
                tasks.isEmpty
                    ? const Text('No tasks assigned.')
                    : Column(
                      children:
                          tasks.take(6).map((t) {
                            return ListTile(
                              dense: true,
                              contentPadding: EdgeInsets.zero,
                              title: Text(t.title),
                              subtitle: Text(
                                'Status: ${t.status.displayName} • Priority: ${t.priority}',
                              ),
                              onTap: () => context.push('/tasks/${t.id}'),
                            );
                          }).toList(),
                    ),
          ),
        ],
      );
    }

    if (tabLabel == 'Progress Tracking') {
      final highRisks =
          bundle.risks
              .where(
                (r) =>
                    r.severity.toLowerCase() == 'high' ||
                    r.severity.toLowerCase() == 'critical',
              )
              .length;
      final health =
          highRisks > 1
              ? 'Critical'
              : (highRisks == 1 ? 'At Risk' : 'Good');
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          ErpKpiGrid(
            cards: [
              ErpKpiCard(
                label: 'Project Health',
                value: health,
                icon: Icons.health_and_safety_outlined,
                accentColor:
                    health == 'Good'
                        ? AppColors.statusApprovedText
                        : (health == 'At Risk'
                            ? AppColors.statusPendingText
                            : AppColors.statusRejectedText),
              ),
              ErpKpiCard(
                label: 'Active Risks',
                value: '${bundle.risks.length}',
                icon: Icons.warning_amber_rounded,
                accentColor: AppColors.statusPendingText,
                iconBgColor: AppColors.statusPendingBg,
              ),
            ],
          ),
          const SizedBox(height: 12),
          ErpSectionCard(
            title: 'Risk & Delay Register (${bundle.risks.length})',
            icon: Icons.shield_outlined,
            trailing:
                role.isAdmin || role == UserRole.projectManager
                    ? TextButton.icon(
                      onPressed: () => _openAddRiskDialog(context),
                      icon: const Icon(Icons.add_rounded, size: 17),
                      label: const Text('Add Risk'),
                    )
                    : null,
            child:
                bundle.risks.isEmpty
                    ? const Text('No active project risks recorded.')
                    : Column(
                      children:
                          bundle.risks.map((r) {
                            return ListTile(
                              contentPadding: EdgeInsets.zero,
                              title: Text(
                                r.area,
                                style: const TextStyle(
                                  fontWeight: FontWeight.w700,
                                  fontSize: 13,
                                ),
                              ),
                              subtitle: Text(
                                '${r.causeDescription}\nMitigation: ${r.mitigationPlan.isNotEmpty ? r.mitigationPlan : '—'}',
                              ),
                              trailing: ErpStatusChip(label: r.severity),
                            );
                          }).toList(),
                    ),
          ),
        ],
      );
    }

    if (tabLabel == 'Deliverables & Submission' ||
        tabLabel == 'Deliverables & Documents') {
      return ErpSectionCard(
        title: 'Deliverables Register (${bundle.deliverables.length})',
        icon: Icons.inventory_outlined,
        trailing: TextButton.icon(
          onPressed: () => _openAddDeliverableDialog(context),
          icon: const Icon(Icons.add_rounded, size: 17),
          label: const Text('Submit'),
        ),
        child:
            bundle.deliverables.isEmpty
                ? const Text('No deliverables submitted yet.')
                : Column(
                  children:
                      bundle.deliverables.map((d) {
                        return Container(
                          margin: const EdgeInsets.only(bottom: 10),
                          padding: const EdgeInsets.all(10),
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(
                              color: AppColors.getBorder(context),
                            ),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                '${d.deliverableCode} — ${d.title}',
                                softWrap: true,
                                style: const TextStyle(
                                  fontWeight: FontWeight.w700,
                                  fontSize: 13,
                                ),
                              ),
                              const SizedBox(height: 4),
                              Text(
                                '${d.deliverableType} • Planned: ${d.plannedDate}',
                                style: TextStyle(
                                  fontSize: 11.5,
                                  color: AppColors.getTextMuted(context),
                                ),
                              ),
                              const SizedBox(height: 6),
                              Wrap(
                                spacing: 6,
                                runSpacing: 4,
                                children: [
                                  ErpStatusChip(
                                    label: 'Internal: ${d.internalStatus}',
                                  ),
                                  ErpStatusChip(
                                    label: 'Client: ${d.clientApprovalStatus}',
                                  ),
                                ],
                              ),
                              if (d.clientFeedback != null &&
                                  d.clientFeedback!.isNotEmpty) ...[
                                const SizedBox(height: 6),
                                Text(
                                  'Client Feedback: ${d.clientFeedback}',
                                  style: const TextStyle(fontSize: 12),
                                ),
                              ],
                            ],
                          ),
                        );
                      }).toList(),
                ),
      );
    }

    // Costs & Finance / Cost & Expenditure
    return ErpSectionCard(
      title: 'Project Cost Breakdown',
      icon: Icons.account_balance_wallet_outlined,
      trailing:
          role.canAccessProfitability
              ? TextButton.icon(
                onPressed:
                    () => context.push(RoutePaths.projectProfitability),
                icon: const Icon(Icons.trending_up_rounded, size: 17),
                label: const Text('Profitability'),
              )
              : null,
      child:
          bundle.costHeads.isEmpty
              ? Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Cost breakdown populates live from GET /api/v1/erp/project-tracking.',
                  ),
                  const SizedBox(height: 10),
                  ElevatedButton.icon(
                    onPressed: () => context.push(RoutePaths.submitExpense),
                    icon: const Icon(Icons.add_rounded, size: 17),
                    label: const Text('Add Project Expense'),
                  ),
                ],
              )
              : Column(
                children:
                    bundle.costHeads.entries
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
    );
  }

  Future<void> _openUploadDocDialog(BuildContext context) async {
    final nameCtrl = TextEditingController();
    final urlCtrl = TextEditingController();
    String folder = 'Contracts';
    await showDialog<void>(
      context: context,
      builder: (ctx) {
        return StatefulBuilder(
          builder: (ctx, setModalState) => AlertDialog(
            title: const Text('Upload Project Document'),
            content: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  TextField(
                    controller: nameCtrl,
                    decoration: const InputDecoration(
                      labelText: 'Document Name',
                    ),
                  ),
                  const SizedBox(height: 10),
                  DropdownButtonFormField<String>(
                    initialValue: folder,
                    decoration: const InputDecoration(labelText: 'Folder'),
                    items:
                        _folders
                            .where((f) => f != 'All')
                            .map(
                              (f) => DropdownMenuItem(value: f, child: Text(f)),
                            )
                            .toList(),
                    onChanged: (v) {
                      if (v != null) setModalState(() => folder = v);
                    },
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: urlCtrl,
                    decoration: const InputDecoration(
                      labelText: 'Uploaded File URL',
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
                  await ref.read(projectTrackingProvider.notifier).mutate(
                    (r) => r.createDocument({
                      'projectId': _selectedProjectId,
                      'folderCategory': folder,
                      'documentName': nameCtrl.text.trim(),
                      'fileUrl': urlCtrl.text.trim(),
                    }),
                  );
                  if (ctx.mounted) Navigator.of(ctx).pop();
                },
                child: const Text('Save'),
              ),
            ],
          ),
        );
      },
    );
  }

  Future<void> _openAddMilestoneDialog(BuildContext context) async {
    final codeCtrl = TextEditingController();
    final titleCtrl = TextEditingController();
    final dueCtrl = TextEditingController(
      text: DateFormat('yyyy-MM-dd').format(
        DateTime.now().add(const Duration(days: 14)),
      ),
    );
    await showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Add Milestone'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: codeCtrl,
              decoration: const InputDecoration(labelText: 'Code (e.g. M1)'),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: titleCtrl,
              decoration: const InputDecoration(labelText: 'Title'),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: dueCtrl,
              decoration: const InputDecoration(
                labelText: 'Due Date (YYYY-MM-DD)',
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
              if (titleCtrl.text.trim().isEmpty) return;
              await ref.read(projectTrackingProvider.notifier).mutate(
                (r) => r.createMilestone({
                  'projectId': _selectedProjectId,
                  'milestoneCode': codeCtrl.text.trim(),
                  'title': titleCtrl.text.trim(),
                  'startDate': DateFormat('yyyy-MM-dd').format(DateTime.now()),
                  'dueDate': dueCtrl.text.trim(),
                }),
              );
              if (ctx.mounted) Navigator.of(ctx).pop();
            },
            child: const Text('Create'),
          ),
        ],
      ),
    );
  }

  Future<void> _openAddRiskDialog(BuildContext context) async {
    final areaCtrl = TextEditingController();
    final causeCtrl = TextEditingController();
    final planCtrl = TextEditingController();
    String severity = 'medium';
    await showDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setModalState) => AlertDialog(
          title: const Text('Add Project Risk'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextField(
                  controller: areaCtrl,
                  decoration: const InputDecoration(labelText: 'Risk Area'),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: causeCtrl,
                  decoration: const InputDecoration(labelText: 'Cause'),
                ),
                const SizedBox(height: 10),
                DropdownButtonFormField<String>(
                  initialValue: severity,
                  decoration: const InputDecoration(labelText: 'Severity'),
                  items: const [
                    DropdownMenuItem(value: 'low', child: Text('Low')),
                    DropdownMenuItem(value: 'medium', child: Text('Medium')),
                    DropdownMenuItem(value: 'high', child: Text('High')),
                    DropdownMenuItem(
                      value: 'critical',
                      child: Text('Critical'),
                    ),
                  ],
                  onChanged: (v) {
                    if (v != null) setModalState(() => severity = v);
                  },
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: planCtrl,
                  decoration: const InputDecoration(
                    labelText: 'Mitigation Plan',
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
                if (areaCtrl.text.trim().isEmpty) return;
                await ref.read(projectTrackingProvider.notifier).mutate(
                  (r) => r.createRisk({
                    'projectId': _selectedProjectId,
                    'area': areaCtrl.text.trim(),
                    'causeDescription': causeCtrl.text.trim(),
                    'severity': severity,
                    'mitigationPlan': planCtrl.text.trim(),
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

  Future<void> _openAddDeliverableDialog(BuildContext context) async {
    final titleCtrl = TextEditingController();
    final typeCtrl = TextEditingController(text: 'Report');
    final dateCtrl = TextEditingController(
      text: DateFormat('yyyy-MM-dd').format(DateTime.now()),
    );
    await showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Submit Deliverable'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: titleCtrl,
              decoration: const InputDecoration(labelText: 'Deliverable Title'),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: typeCtrl,
              decoration: const InputDecoration(labelText: 'Type'),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: dateCtrl,
              decoration: const InputDecoration(
                labelText: 'Planned Date (YYYY-MM-DD)',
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
              if (titleCtrl.text.trim().isEmpty) return;
              await ref.read(projectTrackingProvider.notifier).mutate(
                (r) => r.createDeliverable({
                  'projectId': _selectedProjectId,
                  'title': titleCtrl.text.trim(),
                  'deliverableType': typeCtrl.text.trim(),
                  'plannedDate': dateCtrl.text.trim(),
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
