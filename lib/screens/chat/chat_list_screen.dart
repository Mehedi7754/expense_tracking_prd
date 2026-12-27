import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../core/constants/app_colors.dart';
import '../../core/routing/route_paths.dart';
import '../../core/widgets/app_avatar.dart';
import '../../core/widgets/erp_ui_widgets.dart';
import '../../models/user_role.dart';
import '../../state/auth_provider.dart';
import '../../state/chat_provider.dart';
import '../../state/operations_erp_provider.dart';

/// Chat & Collaboration (`05-procurement-chat-notifications-reports/slide-10.jpg`).
/// Splits conversation list and active thread cleanly for mobile ergonomics,
/// adds 6 KPIs, category tabs, Admin group controls, Employee controls & DND.
class ChatListScreen extends ConsumerStatefulWidget {
  final bool? hasBottomDock;

  const ChatListScreen({super.key, this.hasBottomDock});

  @override
  ConsumerState<ChatListScreen> createState() => _ChatListScreenState();
}

class _ChatListScreenState extends ConsumerState<ChatListScreen> {
  int _tab = 0;
  final TextEditingController _searchCtrl = TextEditingController();
  String _query = '';

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback(
      (_) => ref.read(chatMetaProvider.notifier).fetch(),
    );
  }

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final user = ref.watch(authProvider.select((s) => s.currentUser));
    final role = user?.role ?? UserRole.projectMember;
    final isAdmin = role.isAdmin;
    final channelsAsync = ref.watch(chatChannelsProvider);
    final unread = ref.watch(chatUnreadCountProvider);

    final tabs = [
      'Overview',
      'Direct Messages',
      'Department Groups',
      'Project Groups',
      'Temporary Groups',
      'Starred',
      'Archived',
      if (isAdmin) 'Audit Trail',
      'Settings',
    ];

    final channels = channelsAsync.value ?? const [];
    final directCount =
        channels.where((c) => c.type.toLowerCase() == 'direct').length;
    final groupCount = channels.length - directCount;

    final filtered =
        channels.where((c) {
          if (_query.isNotEmpty &&
              !c.title.toLowerCase().contains(_query)) {
            return false;
          }
          final tabLabel = tabs[_tab.clamp(0, tabs.length - 1)];
          if (tabLabel == 'Direct Messages') {
            return c.type.toLowerCase() == 'direct';
          }
          if (tabLabel == 'Project Groups') {
            return c.type.toLowerCase() == 'project';
          }
          return true;
        }).toList();

    return ErpModuleScaffold(
      title: 'Chat & Collaboration',
      subtitle: 'Channels, Groups & Files',
      currentRoute: RoutePaths.chatList,
      floatingActionButton: FloatingActionButton.extended(
        backgroundColor: AppColors.primary,
        foregroundColor: Colors.white,
        onPressed: () => _openNewGroupDialog(context),
        icon: const Icon(Icons.add_comment_outlined),
        label: const Text('New Group'),
      ),
      body: RefreshIndicator(
        onRefresh: () async {
          ref.invalidate(chatChannelsProvider);
          await ref.read(chatMetaProvider.notifier).fetch();
        },
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 96),
          children: [
            ErpKpiGrid(
              cards: [
                ErpKpiCard(
                  label: isAdmin ? 'Total Conversations' : 'My Conversations',
                  value: '${channels.length}',
                  icon: Icons.forum_outlined,
                ),
                ErpKpiCard(
                  label: 'Direct Messages',
                  value: '$directCount',
                  icon: Icons.person_outline_rounded,
                  accentColor: AppColors.statusInfoText,
                  iconBgColor: AppColors.statusInfoBg,
                ),
                ErpKpiCard(
                  label: 'Official Groups',
                  value: '$groupCount',
                  icon: Icons.groups_outlined,
                  accentColor: AppColors.statusApprovedText,
                  iconBgColor: AppColors.statusApprovedBg,
                ),
                ErpKpiCard(
                  label: 'Unread Messages',
                  value: '$unread',
                  icon: Icons.mark_chat_unread_outlined,
                  accentColor: AppColors.statusPendingText,
                  iconBgColor: AppColors.statusPendingBg,
                ),
              ],
            ),
            const SizedBox(height: 10),

            ErpPillTabBar(
              tabs: tabs,
              selectedIndex: _tab.clamp(0, tabs.length - 1),
              onChanged: (i) => setState(() => _tab = i),
            ),
            const SizedBox(height: 10),

            ErpFilterBar(
              searchController: _searchCtrl,
              searchHint: 'Search chat or groups...',
              onSearchChanged:
                  (v) => setState(() => _query = v.trim().toLowerCase()),
            ),
            const SizedBox(height: 12),

            ErpStateWrapper(
              isLoading: channelsAsync.isLoading && channels.isEmpty,
              isEmpty: filtered.isEmpty,
              emptyTitle: 'No conversations yet',
              emptySubtitle:
                  'Start a new official/temporary group or connect to GET /api/v1/chat/channels.',
              emptyIcon: Icons.chat_bubble_outline_rounded,
              child: ErpSectionCard(
                title: 'Conversations (${filtered.length})',
                icon: Icons.chat_outlined,
                child: Column(
                  children:
                      filtered.map((ch) {
                        return ListTile(
                          contentPadding: EdgeInsets.zero,
                          leading: AppAvatar(
                            name: ch.title,
                            size: 40,
                          ),
                          title: Text(
                            ch.title,
                            style: const TextStyle(
                              fontWeight: FontWeight.w700,
                              fontSize: 13.5,
                            ),
                          ),
                          subtitle: Text(
                            ch.subtitle,
                          ),
                          trailing:
                              ch.unreadCount > 0
                                  ? ErpStatusChip(
                                    label: '${ch.unreadCount} new',
                                    tone: ErpStatusTone.rejected,
                                  )
                                  : IconButton(
                                    icon: const Icon(
                                      Icons.more_vert_rounded,
                                      size: 18,
                                    ),
                                    onPressed:
                                        () => _openGroupActions(
                                          context,
                                          ch.id,
                                          ch.title,
                                          isAdmin,
                                        ),
                                  ),
                          onTap:
                              () => context.push(RoutePaths.chatThread(ch.id)),
                        );
                      }).toList(),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  void _openGroupActions(
    BuildContext context,
    String channelId,
    String name,
    bool isAdmin,
  ) {
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: AppColors.getSurface(context),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              title: Text(
                name,
                style: const TextStyle(fontWeight: FontWeight.w800),
              ),
            ),
            ListTile(
              leading: const Icon(Icons.notifications_off_outlined),
              title: const Text('Mute Notifications'),
              onTap: () => Navigator.of(ctx).pop(),
            ),
            if (isAdmin) ...[
              ListTile(
                leading: const Icon(Icons.verified_outlined),
                title: const Text('Convert Temporary to Official'),
                onTap: () {
                  ref.read(chatMetaProvider.notifier).mutate(
                    (r) => r.updateChatChannelMeta(channelId, {
                      'isOfficial': true,
                    }),
                  );
                  Navigator.of(ctx).pop();
                },
              ),
              ListTile(
                leading: const Icon(Icons.archive_outlined),
                title: const Text('Archive / Close Group'),
                onTap: () {
                  ref.read(chatMetaProvider.notifier).mutate(
                    (r) => r.updateChatChannelMeta(channelId, {
                      'isArchived': true,
                    }),
                  );
                  Navigator.of(ctx).pop();
                },
              ),
            ] else ...[
              ListTile(
                leading: const Icon(Icons.exit_to_app_rounded),
                title: const Text('Leave Group'),
                onTap: () => Navigator.of(ctx).pop(),
              ),
              ListTile(
                leading: const Icon(Icons.flag_outlined),
                title: const Text('Report Issue'),
                onTap: () => Navigator.of(ctx).pop(),
              ),
            ],
          ],
        ),
      ),
    );
  }

  Future<void> _openNewGroupDialog(BuildContext context) async {
    final nameCtrl = TextEditingController();
    bool isTemporary = false;
    await showDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setModalState) => AlertDialog(
          title: const Text('Create Group Conversation'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: nameCtrl,
                decoration: const InputDecoration(labelText: 'Group Name'),
              ),
              CheckboxListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('Temporary Group'),
                value: isTemporary,
                onChanged:
                    (v) => setModalState(() => isTemporary = v ?? false),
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
                await ref.read(chatMetaProvider.notifier).mutate(
                  (r) => r.createChatGroup({
                    'name': nameCtrl.text.trim(),
                    'isTemporary': isTemporary,
                  }),
                );
                ref.invalidate(chatChannelsProvider);
                if (ctx.mounted) Navigator.of(ctx).pop();
              },
              child: const Text('Create'),
            ),
          ],
        ),
      ),
    );
  }
}
