import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import '../../core/constants/app_colors.dart';
import '../../core/network/api_client.dart';
import '../../core/routing/route_paths.dart';
import '../../core/services/offline_sync_service.dart';
import '../../core/widgets/erp_ui_widgets.dart';
import '../../models/user_role.dart';
import '../../state/auth_provider.dart';
import '../../state/notification_provider.dart';
import '../../state/operations_erp_provider.dart';

enum NotificationCategoryFilter {
  all,
  unread,
  expenses,
  projects,
  tasks,
  leaves,
  attendance,
}

/// Combined Notifications, Official Announcements & Shared Calendar panel
/// (`05-procurement-chat-notifications-reports/slide-15.jpg`, `X13`).
class NotificationsScreen extends ConsumerStatefulWidget {
  const NotificationsScreen({super.key});

  @override
  ConsumerState<NotificationsScreen> createState() =>
      _NotificationsScreenState();
}

class _NotificationsScreenState extends ConsumerState<NotificationsScreen> {
  int _tab = 0; // 0: Overview, 1: Notifications, 2: Announcements, 3: Calendar
  bool _muteGroups = false;
  bool _dnd = false;
  bool _priorityEmergencyOnly = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      ref.read(communicationsHubProvider.notifier).fetch();
    });
  }

  @override
  Widget build(BuildContext context) {
    final user = ref.watch(authProvider.select((s) => s.currentUser));
    final role = user?.role ?? UserRole.projectMember;
    final isEmp = role == UserRole.projectMember;
    final canPublish = role.canPublishAnnouncements;
    final notifications = ref.watch(notificationProvider);
    final hubState = ref.watch(communicationsHubProvider);
    final hub = hubState.data;
    final syncState = ref.watch(offlineSyncProvider);

    final unreadCount = notifications.where((n) => !n.isRead).length;

    return ErpModuleScaffold(
      title:
          isEmp
              ? 'My Notifications & Updates'
              : 'Notifications & Announcements',
      subtitle: 'Single Combined Hub • Alerts, Notices & Calendar',
      currentRoute: RoutePaths.notifications,
      floatingActionButton:
          canPublish
              ? FloatingActionButton.extended(
                backgroundColor: AppColors.primary,
                foregroundColor: Colors.white,
                onPressed:
                    () =>
                        _tab == 3
                            ? _openAddEventDialog(context)
                            : _openPublishAnnouncementDialog(context),
                icon: const Icon(Icons.campaign_outlined),
                label: Text(_tab == 3 ? 'Add Event' : 'Publish'),
              )
              : null,
      body: RefreshIndicator(
        onRefresh: () => ref.read(communicationsHubProvider.notifier).fetch(),
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 96),
          children: [
            if (syncState.pendingCount > 0 || syncState.failedCount > 0) ...[
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: AppColors.statusPendingBg,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Row(
                  children: [
                    const Icon(
                      Icons.sync_rounded,
                      size: 18,
                      color: AppColors.statusPendingText,
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        'Offline Sync: ${syncState.pendingCount} pending, ${syncState.failedCount} failed',
                        style: const TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                    TextButton(
                      onPressed:
                          () => ref
                              .read(offlineSyncProvider.notifier)
                              .syncAll(ref.read(apiClientProvider)),
                      child: const Text('Sync Now'),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 10),
            ],

            ErpKpiGrid(
              cards: [
                ErpKpiCard(
                  label: 'New Notifications',
                  value: '$unreadCount',
                  icon: Icons.notifications_active_outlined,
                ),
                ErpKpiCard(
                  label: 'Active Announcements',
                  value: '${hub.announcements.length}',
                  icon: Icons.campaign_outlined,
                  accentColor: AppColors.statusInfoText,
                  iconBgColor: AppColors.statusInfoBg,
                ),
                ErpKpiCard(
                  label: 'Upcoming Events',
                  value: '${hub.calendarEvents.length}',
                  icon: Icons.calendar_month_outlined,
                  accentColor: AppColors.statusApprovedText,
                  iconBgColor: AppColors.statusApprovedBg,
                ),
                ErpKpiCard(
                  label: 'Reminders',
                  value: '${hub.reminders.length}',
                  icon: Icons.alarm_outlined,
                  accentColor: AppColors.statusPendingText,
                  iconBgColor: AppColors.statusPendingBg,
                ),
              ],
            ),
            const SizedBox(height: 10),

            ErpPillTabBar(
              tabs: const [
                'Overview',
                'Notifications',
                'Announcements',
                'Calendar',
                'Controls',
              ],
              selectedIndex: _tab,
              onChanged: (i) => setState(() => _tab = i),
            ),
            const SizedBox(height: 10),

            if (_tab == 0 || _tab == 1) ...[
              ErpSectionCard(
                title: 'Notifications (${notifications.length})',
                icon: Icons.notifications_none_rounded,
                child:
                    notifications.isEmpty
                        ? const Text('No notifications yet.')
                        : Column(
                          children:
                              notifications
                                  .take(20)
                                  .map(
                                    (n) => ListTile(
                                      dense: true,
                                      contentPadding: EdgeInsets.zero,
                                      leading: Icon(
                                        n.isRead
                                            ? Icons.mark_email_read_outlined
                                            : Icons.circle,
                                        size: n.isRead ? 18 : 10,
                                        color:
                                            n.isRead
                                                ? AppColors.textMuted
                                                : AppColors.primary,
                                      ),
                                      title: Text(
                                        n.title,
                                        style: TextStyle(
                                          fontWeight:
                                              n.isRead
                                                  ? FontWeight.w500
                                                  : FontWeight.w700,
                                        ),
                                      ),
                                      subtitle: Text(n.message),
                                      onTap:
                                          () => ref
                                              .read(
                                                notificationProvider.notifier,
                                              )
                                              .markAsRead(n.id),
                                    ),
                                  )
                                  .toList(),
                        ),
              ),
              const SizedBox(height: 12),
            ],

            if (_tab == 0 || _tab == 2) ...[
              ErpSectionCard(
                title: 'Official Announcements (${hub.announcements.length})',
                icon: Icons.campaign_outlined,
                child:
                    hub.announcements.isEmpty
                        ? const Text(
                          'No official announcements published yet.',
                        )
                        : Column(
                          children:
                              hub.announcements
                                  .map(
                                    (a) => ListTile(
                                      dense: true,
                                      contentPadding: EdgeInsets.zero,
                                      title: Text(
                                        (a['title'] ?? 'Announcement')
                                            .toString(),
                                        style: const TextStyle(
                                          fontWeight: FontWeight.w700,
                                        ),
                                      ),
                                      subtitle: Text(
                                        (a['body'] ?? '').toString(),
                                      ),
                                      trailing: ErpStatusChip(
                                        label:
                                            (a['category'] ?? 'Notice')
                                                .toString(),
                                      ),
                                    ),
                                  )
                                  .toList(),
                        ),
              ),
              const SizedBox(height: 12),
            ],

            if (_tab == 0 || _tab == 3) ...[
              ErpSectionCard(
                title: 'Shared Calendar (${hub.calendarEvents.length})',
                icon: Icons.calendar_month_outlined,
                child:
                    hub.calendarEvents.isEmpty
                        ? const Text('No upcoming events scheduled.')
                        : Column(
                          children:
                              hub.calendarEvents
                                  .map(
                                    (e) => ListTile(
                                      dense: true,
                                      contentPadding: EdgeInsets.zero,
                                      title: Text(
                                        (e['title'] ?? 'Event').toString(),
                                      ),
                                      subtitle: Text(
                                        (e['start_at'] ?? '').toString(),
                                      ),
                                      trailing: ErpStatusChip(
                                        label:
                                            (e['event_type'] ?? 'Event')
                                                .toString(),
                                      ),
                                    ),
                                  )
                                  .toList(),
                        ),
              ),
            ],

            if (_tab == 4)
              ErpSectionCard(
                title: 'Communication Controls & Privacy',
                subtitle: 'Minimal lock-screen payloads enabled by default.',
                icon: Icons.tune_rounded,
                child: Column(
                  children: [
                    SwitchListTile(
                      contentPadding: EdgeInsets.zero,
                      title: const Text('Mute Non-Urgent Groups'),
                      value: _muteGroups,
                      onChanged: (v) => setState(() => _muteGroups = v),
                    ),
                    SwitchListTile(
                      contentPadding: EdgeInsets.zero,
                      title: const Text('Do Not Disturb (Quiet Hours)'),
                      value: _dnd,
                      onChanged: (v) => setState(() => _dnd = v),
                    ),
                    SwitchListTile(
                      contentPadding: EdgeInsets.zero,
                      title: const Text('Priority Only (Allow Emergency)'),
                      value: _priorityEmergencyOnly,
                      onChanged:
                          (v) => setState(() => _priorityEmergencyOnly = v),
                    ),
                  ],
                ),
              ),
          ],
        ),
      ),
    );
  }

  Future<void> _openPublishAnnouncementDialog(BuildContext context) async {
    final titleCtrl = TextEditingController();
    final bodyCtrl = TextEditingController();
    String category = 'Management Notice';
    await showDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setModalState) => AlertDialog(
          title: const Text('Publish Official Announcement'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextField(
                  controller: titleCtrl,
                  decoration: const InputDecoration(labelText: 'Title'),
                ),
                const SizedBox(height: 10),
                DropdownButtonFormField<String>(
                  initialValue: category,
                  decoration: const InputDecoration(labelText: 'Category'),
                  items: const [
                    DropdownMenuItem(
                      value: 'Management Notice',
                      child: Text('Management Notice'),
                    ),
                    DropdownMenuItem(
                      value: 'Office Off',
                      child: Text('Office Off'),
                    ),
                    DropdownMenuItem(
                      value: 'Public Holiday',
                      child: Text('Public Holiday'),
                    ),
                    DropdownMenuItem(value: 'Meeting', child: Text('Meeting')),
                    DropdownMenuItem(
                      value: 'Emergency',
                      child: Text('Emergency'),
                    ),
                  ],
                  onChanged: (v) {
                    if (v != null) setModalState(() => category = v);
                  },
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: bodyCtrl,
                  maxLines: 3,
                  decoration: const InputDecoration(labelText: 'Message'),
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
                if (titleCtrl.text.trim().isEmpty) return;
                await ref.read(communicationsHubProvider.notifier).mutate(
                  (r) => r.createAnnouncement({
                    'title': titleCtrl.text.trim(),
                    'body': bodyCtrl.text.trim(),
                    'category': category,
                  }),
                );
                if (ctx.mounted) Navigator.of(ctx).pop();
              },
              child: const Text('Publish'),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _openAddEventDialog(BuildContext context) async {
    final titleCtrl = TextEditingController();
    final dateCtrl = TextEditingController(
      text: DateFormat('yyyy-MM-dd').format(DateTime.now()),
    );
    await showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Add Calendar Event'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: titleCtrl,
              decoration: const InputDecoration(labelText: 'Event Title'),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: dateCtrl,
              decoration: const InputDecoration(labelText: 'Date (YYYY-MM-DD)'),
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
              await ref.read(communicationsHubProvider.notifier).mutate(
                (r) => r.createCalendarEvent({
                  'title': titleCtrl.text.trim(),
                  'startAt': '${dateCtrl.text.trim()}T09:00:00+06:00',
                  'eventType': 'Meeting',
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
}
