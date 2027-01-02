import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../core/constants/app_colors.dart';
import '../../core/routing/route_paths.dart';
import '../../core/widgets/app_avatar.dart';
import '../../core/widgets/erp_ui_widgets.dart';
import '../../core/widgets/role_badge.dart';
import '../../models/department_model.dart';
import '../../models/user_role.dart';
import '../../state/auth_provider.dart';
import '../../state/department_provider.dart';
import '../../state/user_management_provider.dart';

/// Departments screen matching `01-home-hr/slide-19.jpg`:
/// - Admin View: 4 live KPIs, + Add Department, Directory, Selected Detail
///   (Head, Members, Assigned Projects, Edit & Merge actions).
/// - Employee View (`My Department`): Own department overview + team directory
///   + non-confidential summary of other departments (NO salary/HR secrets,
///   NO add/edit/merge controls).
class DepartmentsScreen extends ConsumerStatefulWidget {
  final bool embeddedInShell;

  const DepartmentsScreen({super.key, this.embeddedInShell = false});

  @override
  ConsumerState<DepartmentsScreen> createState() => _DepartmentsScreenState();
}

class _DepartmentsScreenState extends ConsumerState<DepartmentsScreen> {
  final TextEditingController _searchCtrl = TextEditingController();
  String _query = '';

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final user = ref.watch(authProvider.select((s) => s.currentUser));
    final role = user?.role ?? UserRole.projectMember;
    final canManage = role.isAdmin;
    final deptState = ref.watch(departmentProvider);

    final filtered =
        deptState.departments.where((d) {
          if (_query.isEmpty) return true;
          return d.name.toLowerCase().contains(_query) ||
              (d.code ?? '').toLowerCase().contains(_query) ||
              (d.headName ?? '').toLowerCase().contains(_query);
        }).toList();

    final totalMembers = deptState.departments.fold<int>(
      0,
      (sum, d) => sum + d.memberCount,
    );
    final totalProjects = deptState.departments.fold<int>(
      0,
      (sum, d) => sum + d.activeProjectsCount,
    );
    final avgTeamSize =
        deptState.departments.isEmpty
            ? '0'
            : (totalMembers / deptState.departments.length).toStringAsFixed(1);

    final myDept =
        user != null && user.department.isNotEmpty
            ? deptState.departments
                .where(
                  (d) =>
                      d.name.toLowerCase() == user.department.toLowerCase(),
                )
                .firstOrNull
            : null;

    final selected =
        canManage
            ? (deptState.selectedDepartment ??
                (filtered.isNotEmpty ? filtered.first : null))
            : (myDept ?? (filtered.isNotEmpty ? filtered.first : null));

    final body = RefreshIndicator(
      onRefresh: () => ref.read(departmentProvider.notifier).fetchDepartments(),
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(16, 14, 16, 96),
        children: [
          if (canManage) ...[
            ErpKpiGrid(
              cards: [
                ErpKpiCard(
                  label: 'Total Departments',
                  value: '${deptState.departments.length}',
                  icon: Icons.account_tree_rounded,
                ),
                ErpKpiCard(
                  label: 'Total Employees',
                  value: '$totalMembers',
                  icon: Icons.people_outline_rounded,
                  accentColor: AppColors.statusInfoText,
                  iconBgColor: AppColors.statusInfoBg,
                ),
                ErpKpiCard(
                  label: 'Active Projects',
                  value: '$totalProjects',
                  icon: Icons.folder_outlined,
                  accentColor: AppColors.statusApprovedText,
                  iconBgColor: AppColors.statusApprovedBg,
                ),
                ErpKpiCard(
                  label: 'Avg Team Size',
                  value: avgTeamSize,
                  icon: Icons.groups_outlined,
                  accentColor: AppColors.statusPendingText,
                  iconBgColor: AppColors.statusPendingBg,
                ),
              ],
            ),
            const SizedBox(height: 14),
          ],

          ErpFilterBar(
            searchController: _searchCtrl,
            searchHint: 'Search departments or head...',
            onSearchChanged: (v) => setState(() => _query = v.trim().toLowerCase()),
            actions: [
              if (canManage)
                ElevatedButton.icon(
                  onPressed: () => _openCreateOrEditDialog(context),
                  icon: const Icon(Icons.add_rounded, size: 18),
                  label: const Text('Add Department'),
                ),
              OutlinedButton.icon(
                onPressed:
                    () =>
                        ref.read(departmentProvider.notifier).fetchDepartments(),
                icon: const Icon(Icons.refresh_rounded, size: 17),
                label: const Text('Refresh'),
              ),
            ],
          ),
          const SizedBox(height: 14),

          ErpStateWrapper(
            isLoading: deptState.isLoading,
            error: deptState.error,
            isEmpty: filtered.isEmpty,
            onRetry:
                () => ref.read(departmentProvider.notifier).fetchDepartments(),
            emptyTitle: 'No departments loaded',
            emptySubtitle:
                'Department records load live from GET /api/v1/users/departments/overview.',
            emptyIcon: Icons.account_tree_outlined,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (!canManage && myDept != null) ...[
                  _buildDepartmentDetailCard(
                    context,
                    myDept,
                    canManage: false,
                    titleOverride: 'My Department — ${myDept.name}',
                  ),
                  const SizedBox(height: 14),
                ],
                ErpSectionCard(
                  title:
                      canManage
                          ? 'Department Directory (${filtered.length})'
                          : 'All Departments (${filtered.length})',
                  subtitle:
                      canManage
                          ? 'Tap a department to inspect members, projects, and controls'
                          : 'Public team counts & active projects only',
                  icon: Icons.apartment_rounded,
                  child: Column(
                    children:
                        filtered.map((dept) {
                          final isSelected = selected?.id == dept.id;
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
                                      .read(departmentProvider.notifier)
                                      .selectDepartment(dept.id),
                              contentPadding: const EdgeInsets.symmetric(
                                horizontal: 12,
                                vertical: 4,
                              ),
                              title: Text(
                                dept.name,
                                softWrap: true,
                                style: TextStyle(
                                  fontSize: 13.5,
                                  fontWeight: FontWeight.w700,
                                  color: AppColors.getTextPrimary(context),
                                ),
                              ),
                              subtitle: Padding(
                                padding: const EdgeInsets.only(top: 3),
                                child: Text(
                                  [
                                    if (dept.headName != null &&
                                        dept.headName!.isNotEmpty)
                                      'Head: ${dept.headName}',
                                    '${dept.memberCount} Members',
                                    '${dept.activeProjectsCount} Projects',
                                  ].join(' • '),
                                  softWrap: true,
                                  style: TextStyle(
                                    fontSize: 11.5,
                                    color: AppColors.getTextMuted(context),
                                  ),
                                ),
                              ),
                              trailing:
                                  canManage
                                      ? PopupMenuButton<String>(
                                        icon: const Icon(
                                          Icons.more_vert_rounded,
                                          size: 20,
                                        ),
                                        onSelected: (value) {
                                          if (value == 'edit') {
                                            _openCreateOrEditDialog(
                                              context,
                                              existing: dept,
                                            );
                                          } else if (value == 'merge') {
                                            _openMergeDialog(context, dept);
                                          }
                                        },
                                        itemBuilder:
                                            (_) => const [
                                              PopupMenuItem(
                                                value: 'edit',
                                                child: Text('Edit Department'),
                                              ),
                                              PopupMenuItem(
                                                value: 'merge',
                                                child: Text('Merge Into...'),
                                              ),
                                            ],
                                      )
                                      : const Icon(
                                        Icons.chevron_right_rounded,
                                        size: 18,
                                      ),
                            ),
                          );
                        }).toList(),
                  ),
                ),
                if (selected != null && (canManage || selected.id != myDept?.id)) ...[
                  const SizedBox(height: 14),
                  _buildDepartmentDetailCard(
                    context,
                    selected,
                    canManage: canManage,
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );

    if (widget.embeddedInShell) {
      return body;
    }

    return ErpModuleScaffold(
      title: canManage ? 'Departments' : 'My Department',
      subtitle: 'HR & Employees',
      currentRoute: RoutePaths.departments,
      showHrQuickAction: true,
      bottomNavIndex: 1,
      body: body,
    );
  }

  Widget _buildDepartmentDetailCard(
    BuildContext context,
    DepartmentModel dept, {
    required bool canManage,
    String? titleOverride,
  }) {
    return ErpSectionCard(
      title: titleOverride ?? dept.name,
      subtitle:
          dept.headName != null && dept.headName!.isNotEmpty
              ? 'Department Head: ${dept.headName}'
              : 'No department head assigned',
      icon: Icons.groups_rounded,
      trailing:
          canManage
              ? TextButton.icon(
                onPressed:
                    () => _openCreateOrEditDialog(context, existing: dept),
                icon: const Icon(Icons.edit_outlined, size: 16),
                label: const Text('Edit'),
              )
              : null,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              ErpStatusChip(
                label: '${dept.memberCount} Members',
                tone: ErpStatusTone.info,
              ),
              ErpStatusChip(
                label: '${dept.activeProjectsCount} Active Projects',
                tone: ErpStatusTone.approved,
              ),
              if (dept.code != null && dept.code!.isNotEmpty)
                ErpStatusChip(
                  label: dept.code!,
                  tone: ErpStatusTone.neutral,
                ),
            ],
          ),
          if (dept.description != null && dept.description!.isNotEmpty) ...[
            const SizedBox(height: 10),
            Text(
              dept.description!,
              style: TextStyle(
                fontSize: 12.5,
                color: AppColors.getTextSecondary(context),
              ),
            ),
          ],
          const SizedBox(height: 14),
          Text(
            'Team Members',
            style: TextStyle(
              fontSize: 12.5,
              fontWeight: FontWeight.w700,
              color: AppColors.getTextPrimary(context),
            ),
          ),
          const SizedBox(height: 8),
          if (dept.members.isEmpty)
            Text(
              'No member records returned for this department.',
              style: TextStyle(
                fontSize: 12,
                color: AppColors.getTextMuted(context),
              ),
            )
          else
            ...dept.members.map((m) {
              final mName = (m['name'] ?? m['full_name'] ?? '').toString();
              final mDesignation = (m['designation'] ?? '').toString();
              final mRole = UserRole.fromString(
                (m['role'] ?? 'project_member').toString(),
              );
              final mId = (m['id'] ?? '').toString();
              return ListTile(
                contentPadding: EdgeInsets.zero,
                dense: true,
                leading: AppAvatar(
                  name: mName,
                  imageUrl: m['avatar_url']?.toString(),
                  size: 34,
                ),
                title: Text(
                  mName.isNotEmpty ? mName : 'Unnamed Employee',
                  style: const TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                subtitle:
                    mDesignation.isNotEmpty ? Text(mDesignation) : null,
                trailing: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (canManage) RoleBadge(role: mRole, compact: true),
                    IconButton(
                      tooltip: 'Message',
                      icon: const Icon(
                        Icons.chat_bubble_outline_rounded,
                        size: 18,
                      ),
                      onPressed: () => context.push(RoutePaths.chatList),
                    ),
                  ],
                ),
                onTap:
                    canManage && mId.isNotEmpty
                        ? () => context.push(RoutePaths.employeeDetailPath(mId))
                        : null,
              );
            }),
          const SizedBox(height: 12),
          Text(
            'Department Projects',
            style: TextStyle(
              fontSize: 12.5,
              fontWeight: FontWeight.w700,
              color: AppColors.getTextPrimary(context),
            ),
          ),
          const SizedBox(height: 6),
          if (dept.projects.isEmpty)
            Text(
              'No active projects linked to this department.',
              style: TextStyle(
                fontSize: 12,
                color: AppColors.getTextMuted(context),
              ),
            )
          else
            Wrap(
              spacing: 8,
              runSpacing: 6,
              children:
                  dept.projects.map((p) {
                    final pName =
                        (p['name'] ?? p['project_name'] ?? p['code'] ?? '')
                            .toString();
                    final pId = (p['id'] ?? '').toString();
                    return ActionChip(
                      label: Text(pName.isNotEmpty ? pName : 'Project'),
                      onPressed:
                          pId.isNotEmpty
                              ? () =>
                                  context.push(RoutePaths.projectDetail(pId))
                              : null,
                    );
                  }).toList(),
            ),
        ],
      ),
    );
  }

  Future<void> _openCreateOrEditDialog(
    BuildContext context, {
    DepartmentModel? existing,
  }) async {
    final nameCtrl = TextEditingController(text: existing?.name ?? '');
    final descCtrl = TextEditingController(text: existing?.description ?? '');
    String? selectedHeadId = existing?.headUserId;
    final users = ref.read(userManagementProvider);

    await showDialog<void>(
      context: context,
      builder: (ctx) {
        return StatefulBuilder(
          builder: (ctx, setModalState) {
            return AlertDialog(
              title: Text(
                existing == null ? 'Add Department' : 'Edit Department',
              ),
              content: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    TextField(
                      controller: nameCtrl,
                      decoration: const InputDecoration(
                        labelText: 'Department Name',
                      ),
                    ),
                    const SizedBox(height: 12),
                    TextField(
                      controller: descCtrl,
                      maxLines: 2,
                      decoration: const InputDecoration(
                        labelText: 'Description',
                      ),
                    ),
                    const SizedBox(height: 12),
                    DropdownButtonFormField<String?>(
                      initialValue:
                          users.any((u) => u.id == selectedHeadId)
                              ? selectedHeadId
                              : null,
                      decoration: const InputDecoration(
                        labelText: 'Department Head',
                      ),
                      items: [
                        const DropdownMenuItem<String?>(
                          value: null,
                          child: Text('Unassigned'),
                        ),
                        ...users.map(
                          (u) => DropdownMenuItem<String?>(
                            value: u.id,
                            child: Text(u.name),
                          ),
                        ),
                      ],
                      onChanged:
                          (v) => setModalState(() => selectedHeadId = v),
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
                    final name = nameCtrl.text.trim();
                    if (name.isEmpty) return;
                    final payload = <String, dynamic>{
                      'name': name,
                      'description': descCtrl.text.trim(),
                      if (selectedHeadId != null)
                        'headUserId': selectedHeadId,
                    };
                    final notifier = ref.read(departmentProvider.notifier);
                    final ok =
                        existing == null
                            ? await notifier.createDepartment(payload)
                            : await notifier.updateDepartment(
                              existing.id,
                              payload,
                            );
                    if (ctx.mounted) {
                      Navigator.of(ctx).pop();
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(
                          content: Text(
                            ok
                                ? 'Department saved.'
                                : 'Could not save department.',
                          ),
                        ),
                      );
                    }
                  },
                  child: const Text('Save'),
                ),
              ],
            );
          },
        );
      },
    );
  }

  Future<void> _openMergeDialog(
    BuildContext context,
    DepartmentModel source,
  ) async {
    final targets =
        ref
            .read(departmentProvider)
            .departments
            .where((d) => d.id != source.id)
            .toList();
    if (targets.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('At least two departments are required to merge.'),
        ),
      );
      return;
    }

    String targetId = targets.first.id;
    await showDialog<void>(
      context: context,
      builder: (ctx) {
        return StatefulBuilder(
          builder: (ctx, setModalState) {
            return AlertDialog(
              title: Text('Merge "${source.name}"'),
              content: DropdownButtonFormField<String>(
                initialValue: targetId,
                decoration: const InputDecoration(
                  labelText: 'Target Department',
                ),
                items:
                    targets
                        .map(
                          (d) => DropdownMenuItem(
                            value: d.id,
                            child: Text(d.name),
                          ),
                        )
                        .toList(),
                onChanged: (v) {
                  if (v != null) setModalState(() => targetId = v);
                },
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.of(ctx).pop(),
                  child: const Text('Cancel'),
                ),
                ElevatedButton(
                  onPressed: () async {
                    final ok = await ref
                        .read(departmentProvider.notifier)
                        .mergeDepartment(source.id, targetId);
                    if (ctx.mounted) {
                      Navigator.of(ctx).pop();
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(
                          content: Text(
                            ok
                                ? 'Department merged.'
                                : 'Could not merge department.',
                          ),
                        ),
                      );
                    }
                  },
                  child: const Text('Merge'),
                ),
              ],
            );
          },
        );
      },
    );
  }
}
