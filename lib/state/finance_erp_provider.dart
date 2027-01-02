import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../core/network/api_client.dart';
import '../models/finance_erp_models.dart';
import '../repositories/finance_erp_repository.dart';

class FinanceBoxState<T> {
  final T data;
  final bool isLoading;
  final String? error;

  const FinanceBoxState({
    required this.data,
    this.isLoading = false,
    this.error,
  });

  FinanceBoxState<T> copyWith({
    T? data,
    bool? isLoading,
    String? error,
    bool clearError = false,
  }) {
    return FinanceBoxState<T>(
      data: data ?? this.data,
      isLoading: isLoading ?? this.isLoading,
      error: clearError ? null : (error ?? this.error),
    );
  }
}

class OfficeExpenseAnalyticsNotifier
    extends Notifier<FinanceBoxState<ExpenseAnalyticsModel>> {
  @override
  FinanceBoxState<ExpenseAnalyticsModel> build() =>
      const FinanceBoxState(data: ExpenseAnalyticsModel());

  FinanceErpRepository get _repo =>
      FinanceErpRepository(ref.read(apiClientProvider));

  Future<void> fetch({String? period}) async {
    state = state.copyWith(isLoading: true, clearError: true);
    try {
      final d = await _repo.fetchExpenseAnalytics(period: period);
      state = state.copyWith(data: d, isLoading: false);
    } catch (e) {
      state = state.copyWith(isLoading: false, error: e.toString());
    }
  }

  Future<bool> recordPayment(String id, Map<String, dynamic> payload) async {
    try {
      await _repo.recordExpensePayment(id, payload);
      await fetch();
      return true;
    } catch (e) {
      state = state.copyWith(error: e.toString());
      return false;
    }
  }
}

final officeExpenseAnalyticsProvider =
    NotifierProvider<
      OfficeExpenseAnalyticsNotifier,
      FinanceBoxState<ExpenseAnalyticsModel>
    >(OfficeExpenseAnalyticsNotifier.new);

class TaxComplianceNotifier
    extends Notifier<FinanceBoxState<TaxComplianceWorkspaceModel>> {
  @override
  FinanceBoxState<TaxComplianceWorkspaceModel> build() =>
      const FinanceBoxState(data: TaxComplianceWorkspaceModel());

  FinanceErpRepository get _repo =>
      FinanceErpRepository(ref.read(apiClientProvider));

  Future<void> fetch({String? period}) async {
    state = state.copyWith(isLoading: true, clearError: true);
    try {
      final d = await _repo.fetchTaxCompliance(period: period);
      state = state.copyWith(data: d, isLoading: false);
    } catch (e) {
      state = state.copyWith(isLoading: false, error: e.toString());
    }
  }

  Future<bool> mutate(
    Future<void> Function(FinanceErpRepository) op, {
    String? period,
  }) async {
    try {
      await op(_repo);
      await fetch(period: period);
      return true;
    } catch (e) {
      state = state.copyWith(error: e.toString());
      return false;
    }
  }
}

final taxComplianceProvider =
    NotifierProvider<
      TaxComplianceNotifier,
      FinanceBoxState<TaxComplianceWorkspaceModel>
    >(TaxComplianceNotifier.new);

class BankingNotifier extends Notifier<FinanceBoxState<BankingWorkspaceModel>> {
  @override
  FinanceBoxState<BankingWorkspaceModel> build() =>
      const FinanceBoxState(data: BankingWorkspaceModel());

  FinanceErpRepository get _repo =>
      FinanceErpRepository(ref.read(apiClientProvider));

  Future<void> fetch({bool employeeSelf = false}) async {
    state = state.copyWith(isLoading: true, clearError: true);
    try {
      final d =
          employeeSelf
              ? await _repo.fetchMyBanking()
              : await _repo.fetchBankingAdmin();
      state = state.copyWith(data: d, isLoading: false);
    } catch (e) {
      state = state.copyWith(isLoading: false, error: e.toString());
    }
  }

  Future<bool> mutate(
    Future<void> Function(FinanceErpRepository) op, {
    bool employeeSelf = false,
  }) async {
    try {
      await op(_repo);
      await fetch(employeeSelf: employeeSelf);
      return true;
    } catch (e) {
      state = state.copyWith(error: e.toString());
      return false;
    }
  }
}

final bankingProvider =
    NotifierProvider<BankingNotifier, FinanceBoxState<BankingWorkspaceModel>>(
      BankingNotifier.new,
    );

class FinanceSummaryNotifier
    extends Notifier<FinanceBoxState<MonthlyFinancialSummaryModel>> {
  @override
  FinanceBoxState<MonthlyFinancialSummaryModel> build() =>
      const FinanceBoxState(data: MonthlyFinancialSummaryModel());

  FinanceErpRepository get _repo =>
      FinanceErpRepository(ref.read(apiClientProvider));

  Future<void> fetch({String? month, bool employeeSelf = false}) async {
    state = state.copyWith(isLoading: true, clearError: true);
    try {
      final d = await _repo.fetchFinancialSummary(
        month: month,
        employeeSelf: employeeSelf,
      );
      state = state.copyWith(data: d, isLoading: false);
    } catch (e) {
      state = state.copyWith(isLoading: false, error: e.toString());
    }
  }

  Future<bool> toggleLock(String period, {required bool unlock}) async {
    try {
      await _repo.lockPeriod(period, unlock: unlock);
      await fetch(month: period);
      return true;
    } catch (e) {
      state = state.copyWith(error: e.toString());
      return false;
    }
  }
}

final financeSummaryProvider =
    NotifierProvider<
      FinanceSummaryNotifier,
      FinanceBoxState<MonthlyFinancialSummaryModel>
    >(FinanceSummaryNotifier.new);
