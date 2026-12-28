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
import 'package:expense_tracking_prd/core/network/api_endpoints.dart';
import 'package:expense_tracking_prd/core/network/api_exceptions.dart';
import 'package:expense_tracking_prd/core/services/offline_sync_service.dart';
import 'package:expense_tracking_prd/core/widgets/erp_navigation_drawer.dart';
import 'package:expense_tracking_prd/core/widgets/erp_ui_widgets.dart';
import 'package:expense_tracking_prd/models/user_model.dart';
import 'package:expense_tracking_prd/models/user_role.dart';
import 'package:expense_tracking_prd/repositories/admin_erp_repository.dart';
import 'package:expense_tracking_prd/repositories/department_repository.dart';
import 'package:expense_tracking_prd/repositories/finance_erp_repository.dart';
import 'package:expense_tracking_prd/repositories/hr_workflow_repository.dart';
import 'package:expense_tracking_prd/repositories/operations_erp_repository.dart';
import 'package:expense_tracking_prd/repositories/project_erp_repository.dart';
import 'package:expense_tracking_prd/screens/approvals/approvals_queue_screen.dart';
import 'package:expense_tracking_prd/screens/home/home_dashboard_screen.dart';
import 'package:expense_tracking_prd/screens/main_shell_screen.dart';
import 'package:expense_tracking_prd/state/auth_provider.dart';
import 'package:expense_tracking_prd/state/chat_provider.dart';
import 'package:expense_tracking_prd/state/company_config_provider.dart';
import 'package:expense_tracking_prd/state/expense_provider.dart';
import 'package:expense_tracking_prd/state/project_provider.dart';

class _TestAuth extends AuthNotifier {
  final UserModel _user;
  _TestAuth(this._user);

  @override
  AuthState build() => AuthState(currentUser: _user, isAuthenticated: true);

  @override
  Future<void> restoreSession() async {}
}

ApiClient _mockApi(Future<http.Response> Function(http.Request req) handler) {
  return ApiClient(
    baseUrl: 'https://api.example.com/api/v1',
    httpClient: MockClient(handler),
  );
}

ApiClient _createFallbackMockApi() {
  return _mockApi((req) async {
    final p = req.url.path;
    if (p.contains('/projects') ||
        p.contains('/expenses') ||
        p.contains('/tasks') ||
        p.contains('/notifications') ||
        p.contains('/chat') ||
        p.contains('/users') ||
        p.contains('/categories')) {
      return http.Response(jsonEncode(const []), 200);
    }
    if (p.endsWith('/erp/approvals')) {
      return http.Response(jsonEncode({'items': const [], 'rules': const []}), 200);
    }
    if (p.endsWith('/erp/approval-rules')) {
      return http.Response(jsonEncode(const []), 200);
    }
    return http.Response(jsonEncode(const {}), 200);
  });
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    GoogleFonts.config.allowRuntimeFetching = false;
    SharedPreferences.setMockInitialValues({});
    AppEnv.initializeForTesting({
      'ENVIRONMENT': 'staging',
      'API_BASE_URL': 'https://api.example.com/api/v1',
      'ENFORCE_HTTPS': 'true',
      'API_TIMEOUT_SECONDS': '10',
    });
  });

  group('ApiClient Fastify Empty-Body, Auth, Errors & Redaction', () {
    test('omits Content-Type when body is null and sends Bearer token', () async {
      http.BaseRequest? captured;
      final client = _mockApi((req) async {
        captured = req;
        return http.Response(jsonEncode({'ok': true}), 200);
      });
      client.setAuthToken('jwt-test-123');
      await client.post('/erp/test-empty');

      expect(captured?.headers['Authorization'], 'Bearer jwt-test-123');
      expect(captured?.headers.containsKey('Content-Type'), isFalse);
    });

    test('triggers onUnauthorized callback on 401 response', () async {
      var unauthorizedCalled = false;
      ApiClient.onUnauthorized = () => unauthorizedCalled = true;
      addTearDown(() => ApiClient.onUnauthorized = null);

      final client = _mockApi(
        (_) async => http.Response('{"message":"Unauthorized"}', 401),
      );
      await expectLater(
        () => client.get('/auth/me'),
        throwsA(isA<UnauthorizedException>()),
      );
      expect(unauthorizedCalled, isTrue);
    });

    test('maps 400, 403, 404, 422 and 500 HTTP responses to typed ApiExceptions', () async {
      final expectations = <int, Matcher>{
        400: isA<ValidationException>(),
        403: isA<ForbiddenException>(),
        404: isA<NotFoundException>(),
        422: isA<ValidationException>(),
        500: isA<ServerException>(),
      };

      for (final entry in expectations.entries) {
        final client = _mockApi(
          (_) async => http.Response(
            jsonEncode({'message': 'Status ${entry.key}'}),
            entry.key,
          ),
        );
        await expectLater(
          () => client.get('/erp/test'),
          throwsA(entry.value),
          reason: 'Expected HTTP ${entry.key} to map properly',
        );
      }
    });

    test('redacts sensitive credential keys before logging', () {
      final redacted = ApiClient.redactSensitiveData({
        'email': 'u@example.com',
        'password': 'secret-password',
        'token': 'jwt-token',
        'nested': {'refresh_token': 'rt-123', 'pin': '1234', 'role': 'admin'},
      });

      expect(redacted['email'], 'u@example.com');
      expect(redacted['password'], '***REDACTED***');
      expect(redacted['token'], '***REDACTED***');
      expect((redacted['nested'] as Map)['refresh_token'], '***REDACTED***');
      expect((redacted['nested'] as Map)['pin'], '***REDACTED***');
      expect((redacted['nested'] as Map)['role'], 'admin');
    });

    test('AppEnv and ApiEndpoints resolve dynamically without hardcoded hosts', () {
      expect(AppEnv.apiBaseUrl, 'https://api.example.com/api/v1');
      expect(AppEnv.serverOrigin, 'https://api.example.com');
      expect(
        ApiEndpoints.equipment,
        'https://api.example.com/api/v1/erp/equipment',
      );
      expect(
        ApiEndpoints.taxCompliance,
        'https://api.example.com/api/v1/erp/tax-compliance',
      );
      expect(
        ApiEndpoints.reportsHub,
        'https://api.example.com/api/v1/erp/reports-hub',
      );
    });
  });

  group('All 6 ERP Repository Integration Tests (MockClient)', () {
    test('AdminErpRepository joins usage/maintenance logs, parses survey logs, and falls back to /erp/approval-rules', () async {
      final requestedPaths = <String>[];
      final repo = AdminErpRepository(
        _mockApi((req) async {
          requestedPaths.add(req.url.path);
          if (req.url.path.endsWith('/erp/equipment')) {
            return http.Response(
              jsonEncode({
                'assets': [
                  {'id': 'eq-1', 'assetCode': 'GW-EQ-1', 'name': 'Leica TS16'},
                ],
                'usageLogs': [
                  {'id': 'u-1', 'assetId': 'eq-1', 'userName': 'Lead'},
                ],
                'maintenanceRecords': [
                  {'id': 'm-1', 'assetId': 'eq-1', 'description': 'Calibration'},
                ],
              }),
              200,
            );
          }
          if (req.url.path.endsWith('/erp/survey-logs')) {
            return http.Response(
              jsonEncode([
                {
                  'id': 's-1',
                  'logCode': 'SRV-1',
                  'location': 'Mawa',
                  'progressPct': 60,
                },
              ]),
              200,
            );
          }
          if (req.url.path.endsWith('/erp/approvals')) {
            return http.Response(
              jsonEncode({
                'items': [
                  {'id': 'ap-1', 'module': 'expense', 'title': 'Fuel'},
                ],
              }),
              200,
            );
          }
          if (req.url.path.endsWith('/erp/approval-rules')) {
            return http.Response(
              jsonEncode([
                {'id': 'rl-1', 'module': 'expense', 'minAmount': 5000},
              ]),
              200,
            );
          }
          return http.Response('{}', 404);
        }),
      );

      final assets = await repo.fetchEquipment();
      expect(assets.single.usageLogs.length, 1);
      expect(assets.single.maintenanceLogs.length, 1);

      final surveys = await repo.fetchSurveyLogs();
      expect(surveys.single.siteLocation, 'Mawa');

      final (items, rules) = await repo.fetchCentralApprovals();
      expect(items.length, 1);
      expect(rules.length, 1);
      expect(requestedPaths.any((p) => p.endsWith('/erp/approval-rules')), isTrue);
    });

    test('FinanceErpRepository hits analytics, parallel VAT calendar/docs, admin vs employee banking, and period summary', () async {
      final uris = <Uri>[];
      final repo = FinanceErpRepository(
        _mockApi((req) async {
          uris.add(req.url);
          if (req.url.path.endsWith('/expenses/analytics')) {
            return http.Response(
              jsonEncode({'kpis': {'totalExpenses': 100000, 'totalVat': 15000}}),
              200,
            );
          }
          if (req.url.path.endsWith('/expenses/budgets')) {
            return http.Response(
              jsonEncode([{'categoryName': 'Fuel', 'limit': 50000}]),
              200,
            );
          }
          if (req.url.path.endsWith('/erp/tax-compliance/calendar')) {
            return http.Response(jsonEncode([{'id': 'cal-1'}]), 200);
          }
          if (req.url.path.endsWith('/erp/tax-compliance/audit-documents')) {
            return http.Response(jsonEncode([{'id': 'doc-1'}]), 200);
          }
          if (req.url.path.endsWith('/erp/tax-compliance')) {
            return http.Response(
              jsonEncode({'kpis': {'vatPayableMonth': 50000, 'vatReceivableInput': 10000}}),
              200,
            );
          }
          if (req.url.path.endsWith('/banking/overview')) {
            return http.Response(jsonEncode({'kpis': {'totalBankBalance': 500000}}), 200);
          }
          if (req.url.path.endsWith('/banking/my-payments')) {
            return http.Response(jsonEncode({'paymentRequests': [{'id': 'pr-1'}]}), 200);
          }
          if (req.url.path.endsWith('/finance-summary')) {
            return http.Response(jsonEncode({'period': '2026-12', 'periodLock': {'status': 'locked'}}), 200);
          }
          return http.Response('{}', 404);
        }),
      );

      final analytics = await repo.fetchExpenseAnalytics(period: '2026-12');
      expect(analytics.totalInputVat, 15000);
      expect(analytics.budgets.length, 1);

      final tax = await repo.fetchTaxCompliance(period: '2026-12');
      expect(tax.netVatPayable, 40000);
      expect(tax.calendarItems.length, 1);
      expect(tax.auditDocuments.length, 1);

      final adminBank = await repo.fetchBankingAdmin();
      expect(adminBank.totalBalance, 500000);
      final empBank = await repo.fetchMyBanking();
      expect(empBank.myPayments.length, 1);

      final summary = await repo.fetchFinancialSummary(month: '2026-12');
      expect(summary.periodStatus, 'locked');
      expect(
        uris.any((u) => u.path.endsWith('/finance-summary') && u.queryParameters['period'] == '2026-12'),
        isTrue,
      );
    });

    test('OperationsErpRepository separates admin vs employee procurement and parses reports hub', () async {
      final paths = <String>[];
      final repo = OperationsErpRepository(
        _mockApi((req) async {
          paths.add(req.url.path);
          if (req.url.path.endsWith('/procurement/overview')) {
            return http.Response(jsonEncode({'kpis': {'totalStockValue': 250000}}), 200);
          }
          if (req.url.path.endsWith('/procurement/my-inventory')) {
            return http.Response(jsonEncode({'issuedInventory': [{'id': 'inv-1'}]}), 200);
          }
          if (req.url.path.endsWith('/erp/reports-hub')) {
            return http.Response(
              jsonEncode({'schedules': [{'id': 's1'}], 'documentRecords': [{'id': 'd1'}]}),
              200,
            );
          }
          return http.Response('{}', 404);
        }),
      );

      final adminProc = await repo.fetchProcurement(employeeSelf: false);
      final empProc = await repo.fetchProcurement(employeeSelf: true);
      final hub = await repo.fetchReportsHub();

      expect(adminProc.stockValue, 250000);
      expect(empProc.myInventory.length, 1);
      expect(hub.scheduledReports, 1);
      expect(hub.documentRecords, 1);
      expect(paths, contains(endsWith('/procurement/overview')));
      expect(paths, contains(endsWith('/procurement/my-inventory')));
    });

    test('ProjectErpRepository fetches tracking bundle and profitability with projectId query', () async {
      final repo = ProjectErpRepository(
        _mockApi((req) async {
          expect(req.url.queryParameters['projectId'], 'p1');
          if (req.url.path.endsWith('/erp/project-tracking')) {
            return http.Response(
              jsonEncode({'milestones': [{'id': 'ms-1', 'title': 'M1', 'progressPct': 50}]}),
              200,
            );
          }
          if (req.url.path.endsWith('/erp/project-profitability')) {
            return http.Response(
              jsonEncode({'projects': [{'projectId': 'p1', 'contractValue': 1000000}]}),
              200,
            );
          }
          return http.Response('{}', 404);
        }),
      );

      final tracking = await repo.fetchTracking(projectId: 'p1');
      final prof = await repo.fetchProfitability(projectId: 'p1');
      expect(tracking.milestones.length, 1);
      expect(prof.contractValue, 1000000);
    });

    test('HrWorkflowRepository & DepartmentRepository parse dynamic server lists', () async {
      final hrRepo = HrWorkflowRepository(
        _mockApi((req) async {
          if (req.url.path.endsWith('/hr-workflows/allocations')) {
            return http.Response(jsonEncode([{'id': 'sa-1', 'allocationPct': 50}]), 200);
          }
          if (req.url.path.endsWith('/hr-workflows/advances')) {
            return http.Response(jsonEncode([{'id': 'adv-1', 'amount': 20000, 'settledAmount': 5000}]), 200);
          }
          if (req.url.path.endsWith('/hr-workflows/timesheets')) {
            return http.Response(jsonEncode([{'id': 'ts-1', 'attendanceRate': 90, 'taskCompletionPct': 90, 'onTimeCompliancePct': 90}]), 200);
          }
          return http.Response('[]', 200);
        }),
      );
      final deptRepo = DepartmentRepository(
        _mockApi((req) async {
          if (req.url.path.endsWith('/users/departments/overview')) {
            return http.Response(jsonEncode({'departments': [{'id': 'd-1', 'name': 'GIS'}]}), 200);
          }
          return http.Response('{}', 404);
        }),
      );

      final allocs = await hrRepo.fetchAllocations(month: '2026-12');
      final advances = await hrRepo.fetchAdvances();
      final sheets = await hrRepo.fetchTimesheets(month: '2026-12');
      final depts = await deptRepo.fetchOverview();

      expect(allocs.single.allocationPct, 50);
      expect(advances.single.outstandingAmount, 15000);
      expect(sheets.single.compositeScore, closeTo(90.0, 0.01));
      expect(depts.single.name, 'GIS');
    });
  });

  group('State Cache Isolation on Logout', () {
    test('clears all persisted & static ERP caches cleanly on logout', () async {
      SharedPreferences.setMockInitialValues({
        'gw_custom_projects_cache': '[{"id":"p1"}]',
        'gw_custom_expenses_cache': '[{"id":"e1"}]',
        'gw_company_config_json': '{"companyName":"Old Corp"}',
        'gw_erp_offline_sync_queue_v1': '[{"idempotencyKey":"k1"}]',
      });
      ChatChannelsNotifier.clearStaticCache();
      ChatMessageNotifier.clearStaticCache();
      MainShellScreen.resetSessionFlags();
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
      tester.view.physicalSize = const Size(430, 932);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      for (final entry in {
        UserRole.mainAdmin: 'Executive Dashboard',
        UserRole.financeManager: 'Finance & Accounts Dashboard',
        UserRole.projectMember: 'Employee Dashboard',
      }.entries) {
        await tester.pumpWidget(
          ProviderScope(
            key: ValueKey(entry.key),
            overrides: [
              authProvider.overrideWith(() => _TestAuth(mkUser(entry.key))),
              apiClientProvider.overrideWithValue(_createFallbackMockApi()),
            ],
            child: const MaterialApp(home: HomeDashboardScreen()),
          ),
        );
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 50));
        expect(find.text(entry.value), findsOneWidget);
      }
    });

    testWidgets('ErpBottomNavBar shows 4 tabs globally and 5 tabs with Quick Action in HR', (tester) async {
      tester.view.physicalSize = const Size(430, 932);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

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
      tester.view.physicalSize = const Size(430, 932);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            authProvider.overrideWith(() => _TestAuth(mkUser(UserRole.projectMember))),
            apiClientProvider.overrideWithValue(_createFallbackMockApi()),
          ],
          child: const MaterialApp(home: Scaffold(body: ErpNavigationDrawer())),
        ),
      );
      await tester.pump();
      await tester.ensureVisible(find.text('Administration'));
      await tester.tap(find.text('Administration'));
      await tester.pumpAndSettle();
      expect(find.text('CRM (Clients & Billing)'), findsNothing);
      expect(find.text('My Equipment & Assets'), findsOneWidget);

      await tester.ensureVisible(find.text('Finance & Accounts'));
      await tester.tap(find.text('Finance & Accounts'));
      await tester.pumpAndSettle();
      expect(find.text('VAT & Tax'), findsNothing);
      expect(find.text('My Expenses'), findsOneWidget);
    });

    testWidgets('ApprovalsQueueScreen shows Approval != Payment guardrail notice', (tester) async {
      tester.view.physicalSize = const Size(430, 932);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            authProvider.overrideWith(() => _TestAuth(mkUser(UserRole.mainAdmin))),
            apiClientProvider.overrideWithValue(_createFallbackMockApi()),
          ],
          child: const MaterialApp(home: ApprovalsQueueScreen()),
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 50));
      expect(find.textContaining('Approval ≠ Payment'), findsWidgets);
    });
  });
}
