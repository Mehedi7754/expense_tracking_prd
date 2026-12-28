import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:expense_tracking_prd/core/config/app_env.dart';
import 'package:expense_tracking_prd/core/network/api_client.dart';
import 'package:expense_tracking_prd/core/routing/app_router.dart';
import 'package:expense_tracking_prd/core/routing/route_paths.dart';
import 'package:expense_tracking_prd/core/services/realtime_sync_service.dart';
import 'package:expense_tracking_prd/core/widgets/erp_navigation_drawer.dart';
import 'package:expense_tracking_prd/core/widgets/erp_ui_widgets.dart';
import 'package:expense_tracking_prd/models/user_model.dart';
import 'package:expense_tracking_prd/models/user_role.dart';
import 'package:expense_tracking_prd/screens/auth/login_screen.dart';
import 'package:expense_tracking_prd/screens/expenses/my_expenses_screen.dart';
import 'package:expense_tracking_prd/screens/main_shell_screen.dart';
import 'package:expense_tracking_prd/state/auth_provider.dart';

class _ControlledAuth extends AuthNotifier {
  final AuthState _initial;
  _ControlledAuth(this._initial);

  @override
  AuthState build() => _initial;

  @override
  Future<void> restoreSession() async {}

  void setSession(UserModel user) {
    state = AuthState(currentUser: user, isAuthenticated: true);
  }

  void clearSession() {
    state = const AuthState();
  }
}

ApiClient _createDynamicCoolifyMockClient() {
  return ApiClient(
    baseUrl: 'https://api.example.com/api/v1',
    httpClient: MockClient((req) async {
      final path = req.url.path;
      if (path.endsWith('/erp/company-settings')) {
        return http.Response(
          jsonEncode({
            'companyName': 'Geospatial Works Ltd.',
            'baseCurrency': 'BDT',
            'dailyFoodAllowance': 900,
            'defaultOfficeBenefitRate': 30,
            'vatReturnDay': 15,
          }),
          200,
        );
      }
      if (path.endsWith('/erp/executive-dashboard')) {
        return http.Response(
          jsonEncode({
            'totalReceivables': 1850000,
            'totalCollected': 5950000,
            'totalPendingApprovals': 4,
          }),
          200,
        );
      }
      if (path.endsWith('/erp/approvals')) {
        return http.Response(
          jsonEncode({'items': const [], 'rules': const []}),
          200,
        );
      }
      if (path.endsWith('/erp/approval-rules')) {
        return http.Response(jsonEncode(const []), 200);
      }
      if (path.endsWith('/departments/overview') ||
          path.endsWith('/erp/departments/overview') ||
          path.endsWith('/users/departments/overview')) {
        return http.Response(
          jsonEncode({
            'departments': [
              {'id': 'd-1', 'name': 'Field Survey', 'code': 'FSRV', 'memberCount': 6},
            ],
          }),
          200,
        );
      }
      if (path.contains('/chat') ||
          path.contains('/notifications') ||
          path.contains('/projects') ||
          path.contains('/expenses') ||
          path.contains('/tasks') ||
          path.contains('/users') ||
          path.contains('/categories') ||
          path.endsWith('/departments')) {
        return http.Response(jsonEncode(const []), 200);
      }
      return http.Response(jsonEncode(const {}), 200);
    }),
  );
}

UserModel _mkUser(UserRole role) => UserModel(
  id: 'usr-${role.name}',
  name: 'User ${role.displayName}',
  email: '${role.name}@geospatialworks.test',
  role: role,
  department: role == UserRole.financeManager ? 'Finance' : 'Field Survey',
  homeLatitude: 23.8103,
  homeLongitude: 90.4125,
);

Future<void> _pumpStable(WidgetTester tester) async {
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 500));
  await tester.pump();
}

Finder _inDrawer(String text) => find.descendant(
  of: find.byType(ErpNavigationDrawer),
  matching: find.text(text),
);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    GoogleFonts.config.allowRuntimeFetching = false;
    MainShellScreen.resetSessionFlags();
    SharedPreferences.setMockInitialValues({});
    AppEnv.initializeForTesting({
      'ENVIRONMENT': 'staging',
      'API_BASE_URL': 'https://api.example.com/api/v1',
      'ENFORCE_HTTPS': 'true',
    });
  });

  tearDown(() {
    RealtimeSyncService.instance.dispose();
  });

  group('Geospatial Works ERP — End-to-End Integration Journeys', () {
    testWidgets('Journey 1: Unauthenticated -> /login -> Admin Executive flow -> Logout', (tester) async {
      tester.view.physicalSize = const Size(430, 932);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      final auth = _ControlledAuth(const AuthState());
      final container = ProviderContainer(
        overrides: [
          authProvider.overrideWith(() => auth),
          apiClientProvider.overrideWithValue(_createDynamicCoolifyMockClient()),
        ],
      );
      addTearDown(container.dispose);

      final router = container.read(routerProvider);
      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: MaterialApp.router(routerConfig: router),
        ),
      );
      await _pumpStable(tester);

      // Unauthenticated protected navigation redirects to LoginScreen
      router.go(RoutePaths.home);
      await _pumpStable(tester);
      expect(find.byType(LoginScreen), findsOneWidget);

      // Sign in as Super Admin
      auth.setSession(_mkUser(UserRole.mainAdmin));
      await _pumpStable(tester);
      expect(find.text('Executive Dashboard'), findsOneWidget);

      // Verify canonical 4-tab global bottom bar (no global Quick Action)
      expect(find.text('Home'), findsWidgets);
      expect(find.text('Departments'), findsWidgets);
      expect(find.text('Project'), findsWidgets);
      expect(find.text('More'), findsWidgets);
      expect(find.text('Quick Action'), findsNothing);

      // Open drawer via More and confirm Admin-only menus are visible
      await tester.tap(find.text('More').last);
      await tester.pumpAndSettle();
      await tester.ensureVisible(_inDrawer('Administration'));
      await tester.tap(_inDrawer('Administration'));
      await tester.pumpAndSettle();
      expect(_inDrawer('CRM (Clients & Billing)'), findsOneWidget);

      await tester.ensureVisible(_inDrawer('Finance & Accounts'));
      await tester.tap(_inDrawer('Finance & Accounts'));
      await tester.pumpAndSettle();
      expect(_inDrawer('VAT & Tax'), findsOneWidget);

      // Logout routes back to LoginScreen
      auth.clearSession();
      await _pumpStable(tester);
      expect(find.byType(LoginScreen), findsOneWidget);
    });

    testWidgets('Journey 2: Finance Manager sees Finance Dashboard, VAT & Tax, and is blocked from CRM', (tester) async {
      tester.view.physicalSize = const Size(430, 932);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      final auth = _ControlledAuth(
        AuthState(
          currentUser: _mkUser(UserRole.financeManager),
          isAuthenticated: true,
        ),
      );
      final container = ProviderContainer(
        overrides: [
          authProvider.overrideWith(() => auth),
          apiClientProvider.overrideWithValue(_createDynamicCoolifyMockClient()),
        ],
      );
      addTearDown(container.dispose);

      final router = container.read(routerProvider);
      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: MaterialApp.router(routerConfig: router),
        ),
      );
      router.go(RoutePaths.home);
      await _pumpStable(tester);

      expect(find.text('Finance & Accounts Dashboard'), findsOneWidget);

      // Direct deep-link to Admin-only CRM bounces back to /home
      router.go(RoutePaths.crm);
      await _pumpStable(tester);
      expect(find.text('Finance & Accounts Dashboard'), findsOneWidget);

      // Drawer shows VAT & Tax, hides CRM
      await tester.tap(find.text('More').last);
      await tester.pumpAndSettle();
      await tester.ensureVisible(_inDrawer('Administration'));
      await tester.tap(_inDrawer('Administration'));
      await tester.pumpAndSettle();
      expect(_inDrawer('CRM (Clients & Billing)'), findsNothing);
      await tester.ensureVisible(_inDrawer('Finance & Accounts'));
      await tester.tap(_inDrawer('Finance & Accounts'));
      await tester.pumpAndSettle();
      expect(_inDrawer('VAT & Tax'), findsOneWidget);
    });

    testWidgets('Journey 3: Employee isolation, route guards, office->myExpenses redirect, and HR Quick Action tab', (tester) async {
      tester.view.physicalSize = const Size(430, 932);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      final auth = _ControlledAuth(
        AuthState(
          currentUser: _mkUser(UserRole.mainAdmin),
          isAuthenticated: true,
        ),
      );
      final container = ProviderContainer(
        overrides: [
          authProvider.overrideWith(() => auth),
          apiClientProvider.overrideWithValue(_createDynamicCoolifyMockClient()),
        ],
      );
      addTearDown(container.dispose);

      final router = container.read(routerProvider);
      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: MaterialApp.router(routerConfig: router),
        ),
      );
      router.go(RoutePaths.home);
      await _pumpStable(tester);
      expect(find.text('Executive Dashboard'), findsOneWidget);

      // Switch session Admin -> Logout -> Employee
      auth.clearSession();
      await _pumpStable(tester);
      auth.setSession(_mkUser(UserRole.projectMember));
      await _pumpStable(tester);

      expect(find.text('Executive Dashboard'), findsNothing);
      expect(find.text('Employee Dashboard'), findsOneWidget);

      // Restricted deep-links bounce Employee safely back to /home
      for (final restricted in [
        RoutePaths.crm,
        RoutePaths.vatTax,
        RoutePaths.projectProfitability,
      ]) {
        router.go(restricted);
        await _pumpStable(tester);
        expect(find.text('Employee Dashboard'), findsOneWidget);
      }

      // Office Expenses redirects Employee to MyExpensesScreen
      router.go(RoutePaths.officeExpenses);
      await _pumpStable(tester);
      expect(find.byType(MyExpensesScreen), findsOneWidget);

      // HR module bottom bar shows 5th Quick Action tab
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            bottomNavigationBar: ErpBottomNavBar(
              activeIndex: 1,
              showHrQuickAction: true,
              onTap: (_) {},
            ),
          ),
        ),
      );
      expect(find.text('Quick Action'), findsOneWidget);
    });
  });
}
