import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../core/constants/app_colors.dart';
import '../core/routing/route_paths.dart';
import '../core/services/app_update_service.dart';
import '../core/services/realtime_sync_service.dart';
import '../core/widgets/erp_hr_quick_action_sheet.dart';
import '../core/widgets/erp_navigation_drawer.dart';
import '../core/widgets/erp_project_submenu_sheet.dart';
import '../core/widgets/erp_ui_widgets.dart';
import '../core/widgets/home_location_setup_modal.dart';
import '../models/user_model.dart';
import '../models/user_role.dart';
import '../state/auth_provider.dart';
import '../state/chat_provider.dart';
import '../state/company_config_provider.dart';
import '../state/department_provider.dart';
import '../state/project_provider.dart';
import 'home/home_dashboard_screen.dart';
import 'hr/departments_screen.dart';
import 'projects/projects_list_screen.dart';

/// Canonical mobile shell strictly following `00-layout` (L2 & L4):
/// - Bottom bar (4 tabs): `Home`, `Departments`, `Project`, `More`
/// - Tapping `Project` switches to Projects (and tapping while active opens
///   the role-scoped Project pop-up submenu per `00-layout/slide-4.jpg`).
/// - Tapping `More` opens the full 10-parent expandable navigation drawer.
/// - Inside HR & Employees routes, `ErpModuleScaffold(showHrQuickAction: true)`
///   adds the 5th `Quick Action` tab per `L3`.
class MainShellScreen extends ConsumerStatefulWidget {
  const MainShellScreen({super.key});

  static void resetSessionFlags() {
    _MainShellScreenState._hasPromptedHomeLocationThisSession = false;
  }

  @override
  ConsumerState<MainShellScreen> createState() => _MainShellScreenState();
}

class _MainShellScreenState extends ConsumerState<MainShellScreen> {
  final GlobalKey<ScaffoldState> _scaffoldKey = GlobalKey<ScaffoldState>();
  int _currentIndex = 0; // 0: Home, 1: Departments, 2: Project
  UserRole? _lastRole;
  static bool _hasPromptedHomeLocationThisSession = false;

  void _checkEmployeeHomeLocationPrompt(UserModel user) {
    if (_hasPromptedHomeLocationThisSession) return;
    if (user.role != UserRole.projectMember) return;

    final hasLocation =
        user.homeLatitude != null &&
        user.homeLongitude != null &&
        !(user.homeLatitude == 0.0 && user.homeLongitude == 0.0);

    if (!hasLocation) {
      _hasPromptedHomeLocationThisSession = true;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        HomeLocationSetupModal.show(context, user, isMandatoryPrompt: true);
      });
    }
  }

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        AppUpdateService.instance.checkForUpdate(context);
        ref.read(companyConfigProvider.notifier).fetchConfig();
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final authState = ref.watch(authProvider);
    final user = authState.currentUser;

    if (user == null || !authState.isAuthenticated) {
      return const Scaffold(body: Center(child: SizedBox.shrink()));
    }

    _checkEmployeeHomeLocationPrompt(user);
    RealtimeSyncService.instance.initialize(ref);

    // Pre-warm live badge providers
    ref.watch(chatChannelsProvider);
    ref.watch(chatUnreadCountProvider);

    final role = user.role;
    if (_lastRole != role) {
      _lastRole = role;
      _currentIndex = 0;
    }

    final titles = [
      'Geospatial Works',
      role.isAdmin ? 'Departments' : 'My Department',
      role == UserRole.projectMember ? 'My Projects' : 'Projects',
    ];
    final routes = [
      RoutePaths.home,
      RoutePaths.departments,
      RoutePaths.projects,
    ];

    const screens = [
      HomeDashboardScreen(),
      DepartmentsScreen(embeddedInShell: true),
      ProjectsListScreen(),
    ];

    return Scaffold(
      key: _scaffoldKey,
      backgroundColor: AppColors.getBackground(context),
      drawer: ErpNavigationDrawer(currentRoute: routes[_currentIndex]),
      appBar:
          _currentIndex == 1
              ? ErpTopAppBar(
                title: titles[1],
                subtitle: 'HR & Employees',
                onMenuTap: () => _scaffoldKey.currentState?.openDrawer(),
              )
              : null,
      body: IndexedStack(
        index: _currentIndex,
        children: screens,
      ),
      bottomNavigationBar: ErpBottomNavBar(
        activeIndex: _currentIndex,
        showHrQuickAction: _currentIndex == 1,
        onQuickActionTap: () => ErpHrQuickActionSheet.show(context, role),
        onTap: (index) {
          final moreIndex = _currentIndex == 1 ? 4 : 3;
          if (index == moreIndex) {
            _scaffoldKey.currentState?.openDrawer();
            return;
          }
          if (index == 2 && _currentIndex == 2) {
            ErpProjectSubmenuSheet.show(context, role);
            return;
          }
          setState(() => _currentIndex = index);
          if (index == 1) {
            ref.read(departmentProvider.notifier).fetchDepartments();
          } else if (index == 2) {
            ref.read(projectProvider.notifier).fetchProjects(force: true);
          }
        },
      ),
    );
  }
}
