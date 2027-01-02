import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import '../../core/constants/app_colors.dart';
import '../../core/routing/route_paths.dart';
import '../../core/widgets/erp_ui_widgets.dart';
import '../../models/hr_workflow_models.dart';
import '../../models/user_role.dart';
import '../../state/auth_provider.dart';
import '../../state/hr_workflow_provider.dart';

/// Timesheet & Task Management screen (`01-home-hr/slide-57.jpg` & `slide-59.jpg`).
/// Preserves separation between employee work summary and manager review,
/// supports manual & auto-generated correction requests, and computes the
/// canonical Final Verdict score (40% Attendance + 40% Tasks + 20% On-Time).
class TimesheetsScreen extends ConsumerStatefulWidget {
  const TimesheetsScreen({super.key});

  @override
  ConsumerState<TimesheetsScreen> createState() => _TimesheetsScreenState();
}

class _TimesheetsScreenState extends ConsumerState<TimesheetsScreen> {
  String _selectedMonth = DateFormat('yyyy-MM').format(DateTime.now());
  int _detailTab = 0;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _reload());
  }

  void _reload() {
    final user = ref.read(authProvider).currentUser;
    final isEmp = user?.role == UserRole.projectMember;
    ref
        .read(timesheetProvider.notifier)
        .fetchTimesheets(
          month: _selectedMonth,
          userId: isEmp ? user?.id : null,
        );
  }

  void _shiftMonth(int delta) {
    final parsed = DateFormat('yyyy-MM').parse(_selectedMonth);
    final next = DateTime(parsed.year, parsed.month + delta, 1);
    setState(() => _selectedMonth = DateFormat('yyyy-MM').format(next));
    _reload();
  }

  @override
  Widget build(BuildContext context) {
    final user = ref.watch(authProvider.select((s) => s.currentUser));
    final role = user?.role ?? UserRole.projectMember;
    final isEmp = role == UserRole.projectMember;
    final canReview = role.isAdmin || role == UserRole.projectManager;
    final state = ref.watch(timesheetProvider);
    final monthLabel = DateFormat(
      'MMMM yyyy',
    ).format(DateFormat('yyyy-MM').parse(_selectedMonth));

    final items =
        isEmp && user != null
            ? state.items.where((t) => t.userId == user.id).toList()
            : state.items;
    final totalHours = items.fold<double>(0.0, (s, t) => s + t.recordedHours);
    final totalExceptions = items.fold<int>(0, (s, t) => s + t.openExceptions);
    final pendingCorrections =
        items
            .where((t) => t.status.toLowerCase().contains('correction'))
            .length;
    final selected =
        items.isEmpty
            ? null
            : (items.where((t) => t.id == state.selectedId).firstOrNull ??
                items.first);

    return ErpModuleScaffold(
      title: isEmp ? 'My Timesheet' : 'Timesheet Management',
      subtitle: 'HR & Employees • $monthLabel',
      currentRoute: RoutePaths.timesheets,
      showHrQuickAction: true,
      bottomNavIndex: 1,
      floatingActionButton: FloatingActionButton.extended(
        backgroundColor: AppColors.primary,
        foregroundColor: Colors.white,
        onPressed: () => _openSubmitTimesheetDialog(context),
        icon: const Icon(Icons.add_rounded),
        label: Text(isEmp ? 'Submit / Correct' : 'Add Timesheet'),
      ),
      body: RefreshIndicator(
        onRefresh: () async => _reload(),
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 96),
          children: [
            _monthSelector(monthLabel),
            const SizedBox(height: 12),

            ErpKpiGrid(
              cards:
                  isEmp
                      ? [
                        ErpKpiCard(
                          label: 'This Month Hours',
                          value: '${totalHours.toStringAsFixed(1)} h',
                          icon: Icons.schedule_rounded,
                        ),
                        ErpKpiCard(
                          label: 'Submitted Timesheets',
                          value: '${items.length}',
                          icon: Icons.assignment_turned_in_outlined,
                          accentColor: AppColors.statusApprovedText,
                          iconBgColor: AppColors.statusApprovedBg,
                        ),
                        ErpKpiCard(
                          label: 'Pending Corrections',
                          value: '$pendingCorrections',
                          icon: Icons.edit_note_rounded,
                          accentColor: AppColors.statusPendingText,
                          iconBgColor: AppColors.statusPendingBg,
                        ),
                      ]
                      : [
                        ErpKpiCard(
                          label: 'Submitted Timesheets',
                          value: '${items.length}',
                          icon: Icons.assignment_turned_in_outlined,
                        ),
                        ErpKpiCard(
                          label: 'Open Exceptions',
                          value: '$totalExceptions',
                          icon: Icons.error_outline_rounded,
                          accentColor: AppColors.statusRejectedText,
                          iconBgColor: AppColors.statusRejectedBg,
                        ),
                        ErpKpiCard(
                          label: 'Recorded Hours',
                          value: '${totalHours.toStringAsFixed(1)} h',
                          icon: Icons.schedule_rounded,
                          accentColor: AppColors.statusInfoText,
                          iconBgColor: AppColors.statusInfoBg,
                        ),
                        ErpKpiCard(
                          label: 'Export Ready Reports',
                          value:
                              '${items.where((t) => t.status.toLowerCase() == 'approved').length}',
                          icon: Icons.download_outlined,
                          accentColor: AppColors.statusApprovedText,
                          iconBgColor: AppColors.statusApprovedBg,
                        ),
                      ],
            ),
            const SizedBox(height: 12),

            // Quick Actions strip (01-home-hr/slide-57.jpg)
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                ActionChip(
                  avatar: const Icon(Icons.add_task_rounded, size: 16),
                  label: const Text('Add Timesheet'),
                  onPressed: () => _openSubmitTimesheetDialog(context),
                ),
                ActionChip(
                  avatar: const Icon(Icons.task_alt_rounded, size: 16),
                  label: Text(isEmp ? 'My Tasks' : 'Task Management'),
                  onPressed: () => context.push(RoutePaths.tasks),
                ),
                ActionChip(
                  avatar: const Icon(Icons.edit_note_rounded, size: 16),
                  label: const Text('Submit Correction'),
                  onPressed:
                      () => _openSubmitTimesheetDialog(
                        context,
                        isCorrection: true,
                      ),
                ),
                ActionChip(
                  avatar: const Icon(Icons.analytics_outlined, size: 16),
                  label: const Text('Export Reports'),
                  onPressed: () => context.push(RoutePaths.reports),
                ),
              ],
            ),
            const SizedBox(height: 12),

            ErpStateWrapper(
              isLoading: state.isLoading,
              error: state.error,
              isEmpty: items.isEmpty,
              onRetry: _reload,
              emptyTitle: 'No timesheet records for $monthLabel',
              emptySubtitle:
                  'Timesheets load live from GET /api/v1/hr-workflows/timesheets.',
              emptyIcon: Icons.schedule_rounded,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  ErpSectionCard(
                    title: 'Monthly Timesheet Register (${items.length})',
                    icon: Icons.calendar_view_month_rounded,
                    child: Column(
                      children:
                          items.map((ts) {
                            final isSelected = selected?.id == ts.id;
                            return Container(
                              margin: const EdgeInsets.only(bottom: 8),
                              decoration: BoxDecoration(
                                color:
                                    isSelected
                                        ? AppColors.selectedRow
                                        : AppColors.getSurface(context),
                                borderRadius: BorderRadius.circular(12),
                                border: Border.all(
                                  color:
                                      isSelected
                                          ? AppColors.primary
                                          : AppColors.getBorder(context),
                                ),
                              ),
                              child: ListTile(
                                onTap:
                                    () => ref
                                        .read(timesheetProvider.notifier)
                                        .selectTimesheet(ts.id),
                                title: Text(
                                  ts.employeeName.isNotEmpty
                                      ? '${ts.employeeName}${ts.employeeCode.isNotEmpty ? ' (${ts.employeeCode})' : ''}'
                                      : ts.month,
                                  softWrap: true,
                                  style: const TextStyle(
                                    fontSize: 13.5,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                                subtitle: Text(
                                  '${ts.recordedHours.toStringAsFixed(1)} h • Verdict: ${ts.verdictLabel} (${ts.compositeScore.toStringAsFixed(1)}%)',
                                  softWrap: true,
                                  style: TextStyle(
                                    fontSize: 11.5,
                                    color: AppColors.getTextMuted(context),
                                  ),
                                ),
                                trailing: ErpStatusChip(label: ts.status),
                              ),
                            );
                          }).toList(),
                    ),
                  ),
                  if (selected != null) ...[
                    const SizedBox(height: 12),
                    _buildTimesheetDetail(
                      context,
                      selected,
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

  Widget _monthSelector(String monthLabel) {
    return Container(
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
          Text(
            monthLabel,
            style: TextStyle(
              fontSize: 14.5,
              fontWeight: FontWeight.w700,
              color: AppColors.getTextPrimary(context),
            ),
          ),
          IconButton(
            onPressed: () => _shiftMonth(1),
            icon: const Icon(Icons.chevron_right_rounded),
          ),
        ],
      ),
    );
  }

  Widget _buildTimesheetDetail(
    BuildContext context,
    TimesheetModel ts, {
    required bool canReview,
  }) {
    return ErpSectionCard(
      title:
          'Timesheet Details — ${ts.employeeName.isNotEmpty ? ts.employeeName : ts.month}',
      subtitle:
          'Final Verdict: ${ts.verdictLabel} (${ts.compositeScore.toStringAsFixed(1)}%)',
      icon: Icons.fact_check_outlined,
      trailing: ErpStatusChip(label: ts.status),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          ErpPillTabBar(
            tabs: const [
              'Sessions',
              'Performance',
              'Manager Review',
              'Corrections',
            ],
            selectedIndex: _detailTab,
            onChanged: (i) => setState(() => _detailTab = i),
          ),
          const SizedBox(height: 10),
          if (_detailTab == 0) ...[
            Text(
              'Employee Work Summary (preserved separately from manager review)',
              style: TextStyle(
                fontSize: 11.5,
                fontWeight: FontWeight.w700,
                color: AppColors.getTextMuted(context),
              ),
            ),
            const SizedBox(height: 4),
            Text(
              ts.employeeWorkSummary.isNotEmpty
                  ? ts.employeeWorkSummary
                  : 'No summary recorded yet.',
              style: const TextStyle(fontSize: 13),
            ),
            const SizedBox(height: 10),
            if (ts.sessions.isEmpty)
              const Text('No daily sessions attached to this timesheet yet.')
            else
              ...ts.sessions.map(
                (s) => ListTile(
                  dense: true,
                  contentPadding: EdgeInsets.zero,
                  leading: const Icon(Icons.access_time_rounded, size: 18),
                  title: Text(
                    '${s['date'] ?? ''} — ${s['work_context'] ?? s['context'] ?? 'Session'}',
                  ),
                  subtitle: Text(
                    '${s['check_in'] ?? ''} → ${s['check_out'] ?? ''} • ${s['summary'] ?? ''}',
                  ),
                ),
              ),
          ] else if (_detailTab == 1) ...[
            _metricBar('Attendance Rate (40%)', ts.attendanceRate),
            _metricBar('Task Completion (40%)', ts.taskCompletionPct),
            _metricBar('On-Time Compliance (20%)', ts.onTimeCompliancePct),
            const SizedBox(height: 8),
            Text(
              'Composite Score: ${ts.compositeScore.toStringAsFixed(1)}% — ${ts.verdictLabel}',
              style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 13.5),
            ),
          ] else if (_detailTab == 2) ...[
            Text(
              ts.managerReview.isNotEmpty
                  ? ts.managerReview
                  : 'No manager review comment recorded yet.',
              style: const TextStyle(fontSize: 13),
            ),
            if (canReview) ...[
              const SizedBox(height: 12),
              Wrap(
                spacing: 8,
                children: [
                  ElevatedButton.icon(
                    onPressed: () => _openReviewDialog(context, ts, 'approved'),
                    icon: const Icon(Icons.check_rounded, size: 17),
                    label: const Text('Approve Timesheet'),
                  ),
                  OutlinedButton.icon(
                    onPressed:
                        () => _openReviewDialog(
                          context,
                          ts,
                          'correction_requested',
                        ),
                    icon: const Icon(Icons.edit_note_rounded, size: 17),
                    label: const Text('Request Correction'),
                  ),
                ],
              ),
            ],
          ] else ...[
            if (ts.corrections.isEmpty)
              const Text('No correction audit entries yet.')
            else
              ...ts.corrections.map(
                (c) => ListTile(
                  dense: true,
                  contentPadding: EdgeInsets.zero,
                  leading: const Icon(Icons.history_rounded, size: 18),
                  title: Text(
                    'Original: ${c['original_value'] ?? '—'} → Corrected: ${c['corrected_value'] ?? '—'}',
                  ),
                  subtitle: Text(
                    'By ${c['updated_by'] ?? '—'} • ${c['reason'] ?? ''}',
                  ),
                ),
              ),
          ],
        ],
      ),
    );
  }

  Widget _metricBar(String label, double pct) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(label, style: const TextStyle(fontSize: 12.5)),
              Text(
                '${pct.toStringAsFixed(1)}%',
                style: const TextStyle(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ],
          ),
          const SizedBox(height: 4),
          ClipRRect(
            borderRadius: BorderRadius.circular(5),
            child: LinearProgressIndicator(
              value: (pct / 100).clamp(0.0, 1.0),
              minHeight: 7,
              backgroundColor: AppColors.activePill,
              color: AppColors.primary,
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _openSubmitTimesheetDialog(
    BuildContext context, {
    bool isCorrection = false,
  }) async {
    final hoursCtrl = TextEditingController();
    final summaryCtrl = TextEditingController();

    await showDialog<void>(
      context: context,
      builder: (ctx) {
        return AlertDialog(
          title: Text(
            isCorrection
                ? 'Submit Timesheet Correction'
                : 'Add Manual Timesheet Entry',
          ),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: hoursCtrl,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(
                  labelText: 'Recorded Hours',
                ),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: summaryCtrl,
                maxLines: 3,
                decoration: InputDecoration(
                  labelText:
                      isCorrection
                          ? 'Correction Reason & Work Summary'
                          : 'Work Summary',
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
                final ok = await ref
                    .read(timesheetProvider.notifier)
                    .submitTimesheet({
                      'month': _selectedMonth,
                      'recordedHours':
                          double.tryParse(hoursCtrl.text.trim()) ?? 0,
                      'employeeWorkSummary': summaryCtrl.text.trim(),
                      'entryType':
                          isCorrection ? 'correction_request' : 'manual',
                    }, reloadMonth: _selectedMonth);
                if (ctx.mounted) {
                  Navigator.of(ctx).pop();
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(
                      content: Text(
                        ok ? 'Timesheet submitted.' : 'Could not submit.',
                      ),
                    ),
                  );
                }
              },
              child: const Text('Submit'),
            ),
          ],
        );
      },
    );
  }

  Future<void> _openReviewDialog(
    BuildContext context,
    TimesheetModel ts,
    String status,
  ) async {
    final noteCtrl = TextEditingController();
    await showDialog<void>(
      context: context,
      builder: (ctx) {
        return AlertDialog(
          title: Text(
            status == 'approved'
                ? 'Approve Timesheet'
                : 'Request Correction',
          ),
          content: TextField(
            controller: noteCtrl,
            maxLines: 3,
            decoration: const InputDecoration(labelText: 'Manager Review Note'),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(ctx).pop(),
              child: const Text('Cancel'),
            ),
            ElevatedButton(
              onPressed: () async {
                final ok = await ref
                    .read(timesheetProvider.notifier)
                    .reviewTimesheet(ts.id, {
                      'status': status,
                      'managerReview': noteCtrl.text.trim(),
                    }, reloadMonth: _selectedMonth);
                if (ctx.mounted) {
                  Navigator.of(ctx).pop();
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(
                      content: Text(
                        ok ? 'Review saved.' : 'Could not save review.',
                      ),
                    ),
                  );
                }
              },
              child: const Text('Submit'),
            ),
          ],
        );
      },
    );
  }
}
