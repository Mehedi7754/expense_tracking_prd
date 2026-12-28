import '../core/network/api_client.dart';
import '../core/network/api_endpoints.dart';
import '../models/finance_erp_models.dart';

class FinanceErpRepository {
  final ApiClient _client;

  FinanceErpRepository(this._client);

  // ==================== Office Expenses Analytics ====================
  Future<ExpenseAnalyticsModel> fetchExpenseAnalytics({String? period}) async {
    final res = await _client.get(
      ApiEndpoints.expenseAnalytics,
      queryParams: period != null ? {'period': period} : null,
    );
    List<Map<String, dynamic>> budgets = const [];
    try {
      final bRes = await _client.get(ApiEndpoints.expenseBudgets);
      if (bRes is List) {
        budgets =
            bRes
                .whereType<Map>()
                .map((e) => e.map((k, v) => MapEntry(k.toString(), v)))
                .toList();
      }
    } catch (_) {}
    if (res is Map<String, dynamic>) {
      return ExpenseAnalyticsModel.fromJson(res, budgets: budgets);
    }
    return ExpenseAnalyticsModel(budgets: budgets);
  }

  Future<void> recordExpensePayment(
    String expenseId,
    Map<String, dynamic> payload,
  ) async {
    await _client.patch(ApiEndpoints.expensePayment(expenseId), body: payload);
  }

  // ==================== VAT, Tax & Audit ====================
  Future<TaxComplianceWorkspaceModel> fetchTaxCompliance({
    String? period,
  }) async {
    final res = await _client.get(
      ApiEndpoints.taxCompliance,
      queryParams: period != null ? {'period': period} : null,
    );
    if (res is Map<String, dynamic>) {
      final merged = Map<String, dynamic>.from(
        res['data'] is Map<String, dynamic>
            ? res['data'] as Map<String, dynamic>
            : res,
      );
      final needCal =
          merged['calendar'] == null && merged['calendar_items'] == null;
      final needDocs =
          merged['auditDocuments'] == null && merged['audit_documents'] == null;
      if (needCal || needDocs) {
        final results = await Future.wait([
          if (needCal)
            _client
                .get(
                  ApiEndpoints.taxComplianceCalendar,
                  queryParams: period != null ? {'period': period} : null,
                )
                .catchError((_) => null)
          else
            Future.value(null),
          if (needDocs)
            _client
                .get(ApiEndpoints.taxComplianceAuditDocs)
                .catchError((_) => null)
          else
            Future.value(null),
        ]);
        if (needCal && results[0] is List) {
          merged['calendar'] = results[0];
        }
        if (needDocs && results[1] is List) {
          merged['auditDocuments'] = results[1];
        }
      }
      return TaxComplianceWorkspaceModel.fromJson(merged);
    }
    return const TaxComplianceWorkspaceModel();
  }

  Future<void> createTaxTransaction(Map<String, dynamic> payload) async {
    await _client.post(ApiEndpoints.taxComplianceTransactions, body: payload);
  }

  Future<void> reverseTaxTransaction(String id, String reason) async {
    await _client.post(
      ApiEndpoints.taxComplianceReverse(id),
      body: {'reason': reason},
    );
  }

  // ==================== Banking ====================
  Future<BankingWorkspaceModel> fetchBankingAdmin() async {
    final res = await _client.get(ApiEndpoints.bankingOverview);
    if (res is Map<String, dynamic>) {
      return BankingWorkspaceModel.fromJson(res);
    }
    return const BankingWorkspaceModel();
  }

  Future<BankingWorkspaceModel> fetchMyBanking() async {
    final res = await _client.get(ApiEndpoints.myBankPayments);
    if (res is Map<String, dynamic>) {
      return BankingWorkspaceModel.fromJson(res);
    }
    if (res is List) {
      return BankingWorkspaceModel(
        myPayments:
            res
                .whereType<Map>()
                .map((e) => e.map((k, v) => MapEntry(k.toString(), v)))
                .toList(),
      );
    }
    return const BankingWorkspaceModel();
  }

  Future<void> createBankAccount(Map<String, dynamic> payload) async {
    await _client.post(ApiEndpoints.bankingAccounts, body: payload);
  }

  Future<void> reconcileTransaction(String id) async {
    await _client.patch(ApiEndpoints.bankingReconcile(id), body: const {});
  }

  Future<void> createMyPaymentRequest(Map<String, dynamic> payload) async {
    await _client.post(ApiEndpoints.myBankPaymentRequests, body: payload);
  }

  Future<void> updateMyBankDetails(Map<String, dynamic> payload) async {
    await _client.put(ApiEndpoints.myBankDetails, body: payload);
  }

  // ==================== Monthly Financial Summary ====================
  Future<MonthlyFinancialSummaryModel> fetchFinancialSummary({
    String? month,
    bool employeeSelf = false,
  }) async {
    final url =
        employeeSelf
            ? ApiEndpoints.myFinanceSummary
            : ApiEndpoints.financeSummary;
    final res = await _client.get(
      url,
      queryParams: month != null ? {'period': month, 'month': month} : null,
    );
    if (res is Map<String, dynamic>) {
      return MonthlyFinancialSummaryModel.fromJson(res);
    }
    return const MonthlyFinancialSummaryModel();
  }

  Future<void> lockPeriod(String period, {bool unlock = false}) async {
    final url =
        unlock
            ? ApiEndpoints.unlockFinancePeriod(period)
            : ApiEndpoints.lockFinancePeriod(period);
    await _client.post(url, body: const {});
  }
}
