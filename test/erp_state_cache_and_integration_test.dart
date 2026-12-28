import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:expense_tracking_prd/core/network/api_client.dart';
import 'package:expense_tracking_prd/core/network/api_exceptions.dart';
import 'package:expense_tracking_prd/core/services/offline_sync_service.dart';
import 'package:expense_tracking_prd/core/widgets/erp_navigation_drawer.dart';
import 'package:expense_tracking_prd/core/widgets/erp_ui_widgets.dart';
import 'package:expense_tracking_prd/models/user_model.dart';
import 'package:expense_tracking_prd/models/user_role.dart';
import 'package:expense_tracking_prd/screens/approvals/approvals_queue_screen.dart';
import 'package:expense_tracking_prd/screens/home/home_dashboard_screen.dart';
import 'package:expense_tracking_prd/state/auth_provider.dart';
import 'package:expense_tracking_prd/state/company_config_provider.dart';
import 'package:expense_tracking_prd/state/expense_provider.dart';
import 'package:expense_tracking_prd/state/project_provider.dart';

class _TestAuth extends AuthNotifier {
  final UserModel _user;
  _TestAuth(this._user);

  @override
  AuthState build() => AuthState(currentUser: _user, isAuthenticated: true);
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  group('ApiClient Fastify Empty-Body & Auth Rules', () {
    test('omits Content-Type when body is null and sends Bearer token', () async {
      http.BaseRequest? captured;
      final client = ApiClient(
        baseUrl: 'https://api.example.com/api/v1',
        httpClient: MockClient((req) async {
          captured = req;
          return http.Response(jsonEncode({'ok': true}), 200);
        }),
      );
      client.setAuthToken('jwt-test-123');
      await client.post('/erp/test-empty');

      expect(captured?.headers['Authorization'], 'Bearer jwt-test-123');
      expect(captured?.headers.containsKey('Content-Type'), isFalse);
    });

    test('triggers onUnauthorized callback on 401 response', () async {
      var unauthorizedCalled = false;
      ApiClient.onUnauthorized = () => unauthorizedCalled = true;
      addTearDown(() => ApiClient.onUnauthorized = null);

      final client = ApiClient(
        baseUrl: 'https://api.example.com/api/v1',
        httpClient: MockClient((_) async => http.Response('{"message":"Unauthorized"}', 401)),
      );
      expect(
        () => client.get('/auth/me'),
        throwsA(isA<UnauthorizedException>()),
      );
      await Future<void>.delayed(Duration.zero);
      expect(unauthorizedCalled, isTrue);
    });
  });

  group('State Cache Isolation on Logout', () {
    test('clears all persisted ERP caches cleanly on logout', () async {
      SharedPreferences.setMockInitialValues({
        'gw_custom_projects_cache': '[{"id":"p1"}]',
        'gw_custom_expenses_cache': '[{"id":"e1"}]',
        'gw_company_config_json': '{"companyName":"Old Corp"}',
        'gw_erp_offline_sync_queue_v1': '[{"idempotencyKey":"k1"}]',
      });
      await Future.wait([
        ProjectNotifier.clearPersistedCache(),
        ExpenseNotifier.clearPersistedCache(),
        CompanyConfigNotifier.clearPersistedCache(),
        OfflineSyncNotifier.clearPersistedQueue(),
      ]);
      final prefs = await SharedPreferences.getInstance();
      expect(prefs.getString('gw_custom_projects_cache'), isNull);
      expect(prefs.getString('gw_custom_expenses_cache'), isNull);
      expect(prefs.getString('gw_company_config_json'), isNull);
      expect(prefs.getString('gw_erp_offline_sync_queue_v1'), isNull);
    });
  });

  group('Role-Scoped Dashboards, Drawer RBAC & Bottom Bar', () {
    UserModel mkUser(UserRole role) => UserModel(
      id: 'u-${role.name}',
      name: 'User ${role.name}',
      email: '${role.name}@example.com',
      role: role,
      department: 'Ops',
    );

    testWidgets('renders distinct Executive, Finance, and Employee dashboards', (tester) async {
      for (final entry in {
        UserRole.mainAdmin: 'Executive Dashboard',
        UserRole.financeManager: 'Finance & Accounts Dashboard',
        UserRole.projectMember: 'Employee Dashboard',
      }.entries) {
        await tester.pumpWidget(
          ProviderScope(
            overrides: [authProvider.overrideWith(() => _TestAuth(mkUser(entry.key)))],
            child: const MaterialApp(home: HomeDashboardScreen()),
          ),
        );
        await tester.pump();
        expect(find.text(entry.value), findsOneWidget);
      }
    });

    testWidgets('ErpBottomNavBar shows 4 tabs globally and 5 tabs with Quick Action in HR', (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            bottomNavigationBar: ErpBottomNavBar(
              activeIndex: 0,
              showHrQuickAction: false,
              onTap: (_) {},
            ),
          ),
        ),
      );
      expect(find.text('Quick Action'), findsNothing);
      expect(find.text('More'), findsOneWidget);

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

    testWidgets('ErpNavigationDrawer hides CRM for Employee & Finance and hides VAT & Tax for Employee', (tester) async {
      await tester.pumpWidget(
        ProviderScope(
          overrides: [authProvider.overrideWith(() => _TestAuth(mkUser(UserRole.projectMember)))],
          child: const MaterialApp(home: Scaffold(body: ErpNavigationDrawer())),
        ),
      );
      await tester.pump();
      await tester.tap(find.text('Administration'));
      await tester.pumpAndSettle();
      expect(find.text('CRM (Clients & Billing)'), findsNothing);
      expect(find.text('My Equipment & Assets'), findsOneWidget);

      await tester.tap(find.text('Finance & Accounts'));
      await tester.pumpAndSettle();
      expect(find.text('VAT & Tax'), findsNothing);
      expect(find.text('My Expenses'), findsOneWidget);
    });

    testWidgets('ApprovalsQueueScreen shows Approval != Payment guardrail notice', (tester) async {
      await tester.pumpWidget(
        ProviderScope(
          overrides: [authProvider.overrideWith(() => _TestAuth(mkUser(UserRole.mainAdmin)))],
          child: const MaterialApp(home: ApprovalsQueueScreen()),
        ),
      );
      await tester.pump();
      expect(find.textContaining('Approval ≠ Payment'), findsWidgets);
    });
  });
}
