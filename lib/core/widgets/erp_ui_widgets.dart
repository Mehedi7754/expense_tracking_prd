import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../models/user_role.dart';
import '../../state/auth_provider.dart';
import '../../state/chat_provider.dart';
import '../../state/company_config_provider.dart';
import '../../state/notification_provider.dart';
import '../constants/app_colors.dart';
import '../routing/route_paths.dart';
import 'app_avatar.dart';
import 'erp_hr_quick_action_sheet.dart';
import 'erp_navigation_drawer.dart';
import 'erp_project_submenu_sheet.dart';

/// Canonical top bar per 00-layout L2 & 01-home-hr/slide-6.jpg:
/// Hamburger menu, brand/title, optional search, notification bell, chat icon, user avatar.
class ErpTopAppBar extends ConsumerWidget implements PreferredSizeWidget {
  final String title;
  final String? subtitle;
  final VoidCallback? onMenuTap;
  final VoidCallback? onSearchTap;
  final List<Widget>? extraActions;
  final bool showBackButton;

  const ErpTopAppBar({
    super.key,
    required this.title,
    this.subtitle,
    this.onMenuTap,
    this.onSearchTap,
    this.extraActions,
    this.showBackButton = false,
  });

  @override
  Size get preferredSize => const Size.fromHeight(60);

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final isDark = AppColors.isDark(context);
    final user = ref.watch(authProvider.select((s) => s.currentUser));
    final config = ref.watch(companyConfigProvider);
    final notifications = ref.watch(notificationProvider);
    final unreadChat = ref.watch(chatUnreadCountProvider);

    final unreadNotifs =
        notifications.where((n) {
          if (n.isRead) return false;
          if (user != null && n.userId.isNotEmpty) return n.userId == user.id;
          return user?.role.isAdminOrFinance ?? false;
        }).length;

    final effectiveSubtitle =
        subtitle ??
        (config.companyName.isNotEmpty ? config.companyName : null);

    return AppBar(
      backgroundColor: AppColors.getSurface(context),
      elevation: 0,
      scrolledUnderElevation: 0.5,
      surfaceTintColor: Colors.transparent,
      titleSpacing: 0,
      bottom: PreferredSize(
        preferredSize: const Size.fromHeight(1),
        child: Container(
          height: 1,
          color: AppColors.getBorder(context),
        ),
      ),
      leading:
          showBackButton
              ? IconButton(
                tooltip: 'Back',
                icon: const Icon(Icons.arrow_back_rounded),
                onPressed: () {
                  if (context.canPop()) {
                    context.pop();
                  } else {
                    context.go(RoutePaths.home);
                  }
                },
              )
              : IconButton(
                tooltip: 'Menu',
                icon: const Icon(Icons.menu_rounded),
                onPressed: onMenuTap ?? () => Scaffold.of(context).openDrawer(),
              ),
      title: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            title,
            style: TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.w800,
              color: AppColors.getTextPrimary(context),
              letterSpacing: -0.2,
            ),
            softWrap: true,
          ),
          if (effectiveSubtitle != null && effectiveSubtitle.isNotEmpty)
            Text(
              effectiveSubtitle,
              style: TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w500,
                color: AppColors.getTextMuted(context),
              ),
              softWrap: true,
            ),
        ],
      ),
      actions: [
        if (onSearchTap != null)
          IconButton(
            tooltip: 'Search',
            icon: Icon(
              Icons.search_rounded,
              color: AppColors.getTextSecondary(context),
              size: 22,
            ),
            onPressed: onSearchTap,
          ),
        if (extraActions != null) ...extraActions!,
        _BadgedIconButton(
          tooltip: 'Notifications & Announcements',
          icon: Icons.notifications_none_rounded,
          count: unreadNotifs,
          color: AppColors.getTextSecondary(context),
          onPressed: () => context.push(RoutePaths.notifications),
        ),
        _BadgedIconButton(
          tooltip: 'Chat & Collaboration',
          icon: Icons.chat_bubble_outline_rounded,
          count: unreadChat,
          color: AppColors.getTextSecondary(context),
          onPressed: () => context.push(RoutePaths.chatList),
        ),
        Padding(
          padding: const EdgeInsets.only(right: 12, left: 4),
          child: Center(
            child: AppAvatar(
              imageUrl: user?.avatarUrl,
              name: user?.name ?? 'User',
              size: 32,
              showBorder: true,
              borderColor:
                  isDark ? AppColors.darkBorder : AppColors.primarySubtle,
              onTap: () => context.push(RoutePaths.profile),
            ),
          ),
        ),
      ],
    );
  }
}

class _BadgedIconButton extends StatelessWidget {
  final String tooltip;
  final IconData icon;
  final int count;
  final Color color;
  final VoidCallback onPressed;

  const _BadgedIconButton({
    required this.tooltip,
    required this.icon,
    required this.count,
    required this.color,
    required this.onPressed,
  });

  @override
  Widget build(BuildContext context) {
    return IconButton(
      tooltip: tooltip,
      onPressed: onPressed,
      constraints: const BoxConstraints.tightFor(width: 38, height: 38),
      padding: EdgeInsets.zero,
      icon: Stack(
        clipBehavior: Clip.none,
        children: [
          Icon(icon, color: color, size: 21),
          if (count > 0)
            Positioned(
              top: -5,
              right: -6,
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 1),
                decoration: BoxDecoration(
                  color: AppColors.crimson,
                  borderRadius: BorderRadius.circular(10),
                ),
                constraints: const BoxConstraints(minWidth: 15, minHeight: 14),
                child: Text(
                  count > 99 ? '99+' : '$count',
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 9,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

/// Zero-truncation KPI card used across all ERP dashboards and module headers.
class ErpKpiCard extends StatelessWidget {
  final String label;
  final String value;
  final IconData icon;
  final Color? accentColor;
  final Color? iconBgColor;
  final String? subtitle;
  final VoidCallback? onTap;

  const ErpKpiCard({
    super.key,
    required this.label,
    required this.value,
    required this.icon,
    this.accentColor,
    this.iconBgColor,
    this.subtitle,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = AppColors.isDark(context);
    final accent = accentColor ?? AppColors.getPrimary(context);
    final bg =
        iconBgColor ??
        (isDark
            ? accent.withValues(alpha: 0.16)
            : AppColors.activePill);

    return Material(
      color: AppColors.getSurface(context),
      borderRadius: BorderRadius.circular(14),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(14),
        child: Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: AppColors.getBorder(context), width: 1),
            boxShadow: isDark ? null : AppColors.cardShadow,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    width: 32,
                    height: 32,
                    decoration: BoxDecoration(
                      color: bg,
                      borderRadius: BorderRadius.circular(9),
                    ),
                    child: Icon(icon, size: 17, color: accent),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      label,
                      softWrap: true,
                      style: TextStyle(
                        fontSize: 11.5,
                        fontWeight: FontWeight.w600,
                        color: AppColors.getTextSecondary(context),
                        height: 1.25,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              Text(
                value,
                softWrap: true,
                style: TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.w800,
                  color: AppColors.getTextPrimary(context),
                  letterSpacing: -0.3,
                ),
              ),
              if (subtitle != null && subtitle!.isNotEmpty) ...[
                const SizedBox(height: 3),
                Text(
                  subtitle!,
                  softWrap: true,
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w500,
                    color: AppColors.getTextMuted(context),
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

/// Responsive 2-column KPI grid wrapping cleanly without fixed height overflow.
class ErpKpiGrid extends StatelessWidget {
  final List<ErpKpiCard> cards;
  final double spacing;

  const ErpKpiGrid({super.key, required this.cards, this.spacing = 10});

  @override
  Widget build(BuildContext context) {
    final rows = <Widget>[];
    for (int i = 0; i < cards.length; i += 2) {
      final hasSecond = i + 1 < cards.length;
      rows.add(
        IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Expanded(child: cards[i]),
              SizedBox(width: spacing),
              Expanded(child: hasSecond ? cards[i + 1] : const SizedBox.shrink()),
            ],
          ),
        ),
      );
      if (i + 2 < cards.length) {
        rows.add(SizedBox(height: spacing));
      }
    }
    return Column(children: rows);
  }
}

/// Scrollable horizontal pill tabs matching the client's purple active pill pattern.
class ErpPillTabBar extends StatelessWidget {
  final List<String> tabs;
  final int selectedIndex;
  final ValueChanged<int> onChanged;

  const ErpPillTabBar({
    super.key,
    required this.tabs,
    required this.selectedIndex,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = AppColors.isDark(context);
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
      child: Row(
        children: List.generate(tabs.length, (i) {
          final selected = i == selectedIndex;
          return Padding(
            padding: EdgeInsets.only(right: i == tabs.length - 1 ? 0 : 8),
            child: Material(
              color:
                  selected
                      ? AppColors.getPrimary(context)
                      : AppColors.getSurface(context),
              borderRadius: BorderRadius.circular(10),
              child: InkWell(
                borderRadius: BorderRadius.circular(10),
                onTap: () => onChanged(i),
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 9,
                  ),
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(
                      color:
                          selected
                              ? AppColors.getPrimary(context)
                              : (isDark
                                  ? AppColors.darkBorder
                                  : AppColors.border),
                    ),
                  ),
                  child: Text(
                    tabs[i],
                    style: TextStyle(
                      fontSize: 12.5,
                      fontWeight: selected ? FontWeight.w700 : FontWeight.w600,
                      color:
                          selected
                              ? (isDark ? AppColors.darkBackground : Colors.white)
                              : AppColors.getTextSecondary(context),
                    ),
                  ),
                ),
              ),
            ),
          );
        }),
      ),
    );
  }
}

enum ErpStatusTone { approved, pending, rejected, info, neutral }

/// Semantic status chip displaying full words without truncation.
class ErpStatusChip extends StatelessWidget {
  final String label;
  final ErpStatusTone? tone;

  const ErpStatusChip({super.key, required this.label, this.tone});

  static ErpStatusTone inferTone(String status) {
    final s = status.toLowerCase();
    if (s.contains('approv') ||
        s.contains('active') ||
        s.contains('paid') ||
        s.contains('complet') ||
        s.contains('verified') ||
        s.contains('matched') ||
        s.contains('in stock') ||
        s.contains('settled') ||
        s.contains('won') ||
        s.contains('present') ||
        s.contains('good')) {
      return ErpStatusTone.approved;
    }
    if (s.contains('reject') ||
        s.contains('overdue') ||
        s.contains('fail') ||
        s.contains('reorder') ||
        s.contains('damage') ||
        s.contains('loss') ||
        s.contains('critical') ||
        s.contains('cancel') ||
        s.contains('absent') ||
        s.contains('lost')) {
      return ErpStatusTone.rejected;
    }
    if (s.contains('pend') ||
        s.contains('review') ||
        s.contains('partial') ||
        s.contains('low') ||
        s.contains('late') ||
        s.contains('risk') ||
        s.contains('revision') ||
        s.contains('return') ||
        s.contains('maint') ||
        s.contains('draft') ||
        s.contains('hold')) {
      return ErpStatusTone.pending;
    }
    if (s.contains('submit') ||
        s.contains('transit') ||
        s.contains('progress') ||
        s.contains('field') ||
        s.contains('delegat') ||
        s.contains('official') ||
        s.contains('sent') ||
        s.contains('assign')) {
      return ErpStatusTone.info;
    }
    return ErpStatusTone.neutral;
  }

  @override
  Widget build(BuildContext context) {
    final isDark = AppColors.isDark(context);
    final effectiveTone = tone ?? inferTone(label);

    Color bg;
    Color fg;
    switch (effectiveTone) {
      case ErpStatusTone.approved:
        bg = isDark ? AppColors.darkEmeraldLight : AppColors.statusApprovedBg;
        fg = isDark ? AppColors.emeraldAccent : AppColors.statusApprovedText;
        break;
      case ErpStatusTone.pending:
        bg = isDark ? AppColors.darkAmberLight : AppColors.statusPendingBg;
        fg = isDark ? AppColors.amberAccent : AppColors.statusPendingText;
        break;
      case ErpStatusTone.rejected:
        bg = isDark ? AppColors.darkCrimsonLight : AppColors.statusRejectedBg;
        fg = isDark ? AppColors.crimsonAccent : AppColors.statusRejectedText;
        break;
      case ErpStatusTone.info:
        bg = isDark ? AppColors.darkIndigoLight : AppColors.statusInfoBg;
        fg = isDark ? const Color(0xFF93C5FD) : AppColors.statusInfoText;
        break;
      case ErpStatusTone.neutral:
        bg = isDark ? AppColors.darkSurfaceSubtle : AppColors.surfaceSubtle;
        fg = AppColors.getTextSecondary(context);
        break;
    }

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Text(
        label,
        softWrap: true,
        style: TextStyle(
          fontSize: 11,
          fontWeight: FontWeight.w700,
          color: fg,
        ),
      ),
    );
  }
}

/// Clean bordered section card matching the client white-on-lavender aesthetic.
class ErpSectionCard extends StatelessWidget {
  final String title;
  final String? subtitle;
  final IconData? icon;
  final Widget? trailing;
  final Widget child;
  final EdgeInsetsGeometry padding;

  const ErpSectionCard({
    super.key,
    required this.title,
    this.subtitle,
    this.icon,
    this.trailing,
    required this.child,
    this.padding = const EdgeInsets.all(14),
  });

  @override
  Widget build(BuildContext context) {
    final isDark = AppColors.isDark(context);
    return Container(
      width: double.infinity,
      padding: padding,
      decoration: BoxDecoration(
        color: AppColors.getSurface(context),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.getBorder(context), width: 1),
        boxShadow: isDark ? null : AppColors.cardShadow,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (icon != null) ...[
                Container(
                  width: 30,
                  height: 30,
                  decoration: BoxDecoration(
                    color:
                        isDark
                            ? AppColors.darkIndigoLight
                            : AppColors.activePill,
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Icon(
                    icon,
                    size: 16,
                    color: AppColors.getPrimary(context),
                  ),
                ),
                const SizedBox(width: 10),
              ],
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      title,
                      softWrap: true,
                      style: TextStyle(
                        fontSize: 14.5,
                        fontWeight: FontWeight.w700,
                        color: AppColors.getTextPrimary(context),
                      ),
                    ),
                    if (subtitle != null && subtitle!.isNotEmpty) ...[
                      const SizedBox(height: 2),
                      Text(
                        subtitle!,
                        softWrap: true,
                        style: TextStyle(
                          fontSize: 11.5,
                          color: AppColors.getTextMuted(context),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              if (trailing != null) ...[
                const SizedBox(width: 8),
                trailing!,
              ],
            ],
          ),
          const SizedBox(height: 12),
          child,
        ],
      ),
    );
  }
}

/// Reusable search + action toolbar.
class ErpFilterBar extends StatelessWidget {
  final TextEditingController? searchController;
  final String searchHint;
  final ValueChanged<String>? onSearchChanged;
  final List<Widget> actions;

  const ErpFilterBar({
    super.key,
    this.searchController,
    this.searchHint = 'Search records...',
    this.onSearchChanged,
    this.actions = const [],
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        TextField(
          controller: searchController,
          onChanged: onSearchChanged,
          decoration: InputDecoration(
            hintText: searchHint,
            prefixIcon: const Icon(Icons.search_rounded, size: 20),
            isDense: true,
            contentPadding: const EdgeInsets.symmetric(
              horizontal: 12,
              vertical: 11,
            ),
          ),
        ),
        if (actions.isNotEmpty) ...[
          const SizedBox(height: 8),
          Wrap(spacing: 8, runSpacing: 8, children: actions),
        ],
      ],
    );
  }
}

/// Unified loading / error / empty state wrapper so zero fake filler is shown.
class ErpStateWrapper extends StatelessWidget {
  final bool isLoading;
  final String? error;
  final bool isEmpty;
  final VoidCallback? onRetry;
  final String emptyTitle;
  final String emptySubtitle;
  final IconData emptyIcon;
  final Widget child;

  const ErpStateWrapper({
    super.key,
    required this.isLoading,
    this.error,
    required this.isEmpty,
    this.onRetry,
    this.emptyTitle = 'No live records yet',
    this.emptySubtitle =
        'Connect to the backend API or add a record to view live data here.',
    this.emptyIcon = Icons.inbox_outlined,
    required this.child,
  });

  @override
  Widget build(BuildContext context) {
    if (isLoading) {
      return const Padding(
        padding: EdgeInsets.symmetric(vertical: 48),
        child: Center(child: CircularProgressIndicator()),
      );
    }

    if (error != null && error!.isNotEmpty) {
      return ErpSectionCard(
        title: 'Unable to load data',
        icon: Icons.cloud_off_rounded,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              error!,
              style: TextStyle(
                fontSize: 12.5,
                color: AppColors.getTextSecondary(context),
              ),
            ),
            if (onRetry != null) ...[
              const SizedBox(height: 12),
              ElevatedButton.icon(
                onPressed: onRetry,
                icon: const Icon(Icons.refresh_rounded, size: 17),
                label: const Text('Retry'),
              ),
            ],
          ],
        ),
      );
    }

    if (isEmpty) {
      return Container(
        width: double.infinity,
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 32),
        decoration: BoxDecoration(
          color: AppColors.getSurface(context),
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: AppColors.getBorder(context)),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 48,
              height: 48,
              decoration: BoxDecoration(
                color: AppColors.activePill,
                borderRadius: BorderRadius.circular(14),
              ),
              child: Icon(emptyIcon, color: AppColors.primary, size: 24),
            ),
            const SizedBox(height: 12),
            Text(
              emptyTitle,
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 15,
                fontWeight: FontWeight.w700,
                color: AppColors.getTextPrimary(context),
              ),
            ),
            const SizedBox(height: 6),
            Text(
              emptySubtitle,
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 12.5,
                color: AppColors.getTextMuted(context),
              ),
            ),
            if (onRetry != null) ...[
              const SizedBox(height: 14),
              OutlinedButton.icon(
                onPressed: onRetry,
                icon: const Icon(Icons.refresh_rounded, size: 17),
                label: const Text('Refresh'),
              ),
            ],
          ],
        ),
      );
    }

    return child;
  }
}

/// Canonical bottom navigation bar per 00-layout L2 and L3:
/// - Default (4 tabs): Home, Departments, Project, More
/// - HR & Employees section (`showHrQuickAction: true`, 5 tabs):
///   Home, Departments, Project, Quick Action, More
class ErpBottomNavBar extends StatelessWidget {
  final int activeIndex;
  final bool showHrQuickAction;
  final ValueChanged<int> onTap;
  final VoidCallback? onQuickActionTap;

  const ErpBottomNavBar({
    super.key,
    required this.activeIndex,
    this.showHrQuickAction = false,
    required this.onTap,
    this.onQuickActionTap,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = AppColors.isDark(context);
    final primary = AppColors.getPrimary(context);
    final inactive = AppColors.getTextMuted(context);
    final bottomInset = MediaQuery.paddingOf(context).bottom;

    final items = <_ErpNavItem>[
      const _ErpNavItem(
        label: 'Home',
        icon: Icons.home_outlined,
        activeIcon: Icons.home_rounded,
      ),
      const _ErpNavItem(
        label: 'Departments',
        icon: Icons.account_tree_outlined,
        activeIcon: Icons.account_tree_rounded,
      ),
      const _ErpNavItem(
        label: 'Project',
        icon: Icons.folder_outlined,
        activeIcon: Icons.folder_rounded,
      ),
      if (showHrQuickAction)
        const _ErpNavItem(
          label: 'Quick Action',
          icon: Icons.bolt_outlined,
          activeIcon: Icons.bolt_rounded,
          isQuickAction: true,
        ),
      const _ErpNavItem(
        label: 'More',
        icon: Icons.grid_view_outlined,
        activeIcon: Icons.grid_view_rounded,
      ),
    ];

    return Container(
      decoration: BoxDecoration(
        color: AppColors.getSurface(context),
        border: Border(
          top: BorderSide(color: AppColors.getBorder(context), width: 1),
        ),
        boxShadow:
            isDark
                ? null
                : const [
                  BoxShadow(
                    color: Color(0x0A18181B),
                    blurRadius: 12,
                    offset: Offset(0, -3),
                  ),
                ],
      ),
      padding: EdgeInsets.only(bottom: bottomInset),
      child: SizedBox(
        height: 62,
        child: Row(
          children: List.generate(items.length, (i) {
            final item = items[i];
            final isSelected = !item.isQuickAction && i == activeIndex;
            final color =
                item.isQuickAction
                    ? primary
                    : (isSelected ? primary : inactive);

            return Expanded(
              child: InkWell(
                onTap: () {
                  if (item.isQuickAction) {
                    onQuickActionTap?.call();
                  } else {
                    onTap(i);
                  }
                },
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 4,
                      ),
                      decoration: BoxDecoration(
                        color:
                            item.isQuickAction
                                ? primary
                                : (isSelected
                                    ? (isDark
                                        ? AppColors.darkIndigoLight
                                        : AppColors.activePill)
                                    : Colors.transparent),
                        borderRadius: BorderRadius.circular(14),
                      ),
                      child: Icon(
                        isSelected ? item.activeIcon : item.icon,
                        size: item.isQuickAction ? 20 : 21,
                        color:
                            item.isQuickAction
                                ? (isDark
                                    ? AppColors.darkBackground
                                    : Colors.white)
                                : color,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      item.label,
                      softWrap: false,
                      overflow: TextOverflow.fade,
                      maxLines: 1,
                      style: TextStyle(
                        fontSize: 10.5,
                        fontWeight:
                            isSelected || item.isQuickAction
                                ? FontWeight.w700
                                : FontWeight.w500,
                        color: color,
                      ),
                    ),
                  ],
                ),
              ),
            );
          }),
        ),
      ),
    );
  }
}

class _ErpNavItem {
  final String label;
  final IconData icon;
  final IconData activeIcon;
  final bool isQuickAction;

  const _ErpNavItem({
    required this.label,
    required this.icon,
    required this.activeIcon,
    this.isQuickAction = false,
  });
}

/// Shared scaffold for standalone ERP module screens enforcing canonical
/// top bar, 10-parent drawer, and L2/L3 bottom navigation bar.
class ErpModuleScaffold extends ConsumerStatefulWidget {
  final String title;
  final String? subtitle;
  final String currentRoute;
  final Widget body;
  final Widget? floatingActionButton;
  final List<Widget>? extraActions;
  final VoidCallback? onSearchTap;
  final bool showHrQuickAction;
  final int bottomNavIndex;
  final bool showBackButton;

  const ErpModuleScaffold({
    super.key,
    required this.title,
    this.subtitle,
    required this.currentRoute,
    required this.body,
    this.floatingActionButton,
    this.extraActions,
    this.onSearchTap,
    this.showHrQuickAction = false,
    this.bottomNavIndex = 3,
    this.showBackButton = false,
  });

  @override
  ConsumerState<ErpModuleScaffold> createState() => _ErpModuleScaffoldState();
}

class _ErpModuleScaffoldState extends ConsumerState<ErpModuleScaffold> {
  final GlobalKey<ScaffoldState> _scaffoldKey = GlobalKey<ScaffoldState>();

  @override
  Widget build(BuildContext context) {
    final user = ref.watch(authProvider.select((s) => s.currentUser));
    final role = user?.role ?? UserRole.projectMember;

    return Scaffold(
      key: _scaffoldKey,
      backgroundColor: AppColors.getBackground(context),
      drawer: ErpNavigationDrawer(currentRoute: widget.currentRoute),
      appBar: ErpTopAppBar(
        title: widget.title,
        subtitle: widget.subtitle,
        showBackButton: widget.showBackButton,
        onMenuTap: () => _scaffoldKey.currentState?.openDrawer(),
        onSearchTap: widget.onSearchTap,
        extraActions: widget.extraActions,
      ),
      body: widget.body,
      floatingActionButton: widget.floatingActionButton,
      bottomNavigationBar: ErpBottomNavBar(
        activeIndex: widget.bottomNavIndex,
        showHrQuickAction: widget.showHrQuickAction,
        onQuickActionTap: () => ErpHrQuickActionSheet.show(context, role),
        onTap: (index) {
          final moreIndex = widget.showHrQuickAction ? 4 : 3;
          if (index == 0) {
            context.go(RoutePaths.home);
          } else if (index == 1) {
            context.push(RoutePaths.departments);
          } else if (index == 2) {
            ErpProjectSubmenuSheet.show(context, role);
          } else if (index == moreIndex) {
            _scaffoldKey.currentState?.openDrawer();
          }
        },
      ),
    );
  }
}
