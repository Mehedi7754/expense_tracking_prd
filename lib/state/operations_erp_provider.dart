import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../core/network/api_client.dart';
import '../models/operations_erp_models.dart';
import '../repositories/operations_erp_repository.dart';

class OpsBoxState<T> {
  final T data;
  final bool isLoading;
  final String? error;

  const OpsBoxState({required this.data, this.isLoading = false, this.error});

  OpsBoxState<T> copyWith({
    T? data,
    bool? isLoading,
    String? error,
    bool clearError = false,
  }) {
    return OpsBoxState<T>(
      data: data ?? this.data,
      isLoading: isLoading ?? this.isLoading,
      error: clearError ? null : (error ?? this.error),
    );
  }
}

class ProcurementNotifier
    extends Notifier<OpsBoxState<ProcurementWorkspaceModel>> {
  @override
  OpsBoxState<ProcurementWorkspaceModel> build() =>
      const OpsBoxState(data: ProcurementWorkspaceModel());

  OperationsErpRepository get _repo =>
      OperationsErpRepository(ref.read(apiClientProvider));

  Future<void> fetch({bool employeeSelf = false}) async {
    state = state.copyWith(isLoading: true, clearError: true);
    try {
      final d = await _repo.fetchProcurement(employeeSelf: employeeSelf);
      state = state.copyWith(data: d, isLoading: false);
    } catch (e) {
      state = state.copyWith(isLoading: false, error: e.toString());
    }
  }

  Future<bool> mutate(
    Future<void> Function(OperationsErpRepository) op, {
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

final procurementProvider =
    NotifierProvider<
      ProcurementNotifier,
      OpsBoxState<ProcurementWorkspaceModel>
    >(ProcurementNotifier.new);

class CommunicationsHubNotifier
    extends Notifier<OpsBoxState<CommunicationsHubModel>> {
  @override
  OpsBoxState<CommunicationsHubModel> build() =>
      const OpsBoxState(data: CommunicationsHubModel());

  OperationsErpRepository get _repo =>
      OperationsErpRepository(ref.read(apiClientProvider));

  Future<void> fetch() async {
    state = state.copyWith(isLoading: true, clearError: true);
    try {
      final d = await _repo.fetchCommunications();
      state = state.copyWith(data: d, isLoading: false);
    } catch (e) {
      state = state.copyWith(isLoading: false, error: e.toString());
    }
  }

  Future<bool> mutate(Future<void> Function(OperationsErpRepository) op) async {
    try {
      await op(_repo);
      await fetch();
      return true;
    } catch (e) {
      state = state.copyWith(error: e.toString());
      return false;
    }
  }
}

final communicationsHubProvider =
    NotifierProvider<
      CommunicationsHubNotifier,
      OpsBoxState<CommunicationsHubModel>
    >(CommunicationsHubNotifier.new);

class ReportsHubNotifier extends Notifier<OpsBoxState<ReportsHubModel>> {
  @override
  OpsBoxState<ReportsHubModel> build() =>
      const OpsBoxState(data: ReportsHubModel());

  OperationsErpRepository get _repo =>
      OperationsErpRepository(ref.read(apiClientProvider));

  Future<void> fetch() async {
    state = state.copyWith(isLoading: true, clearError: true);
    try {
      final d = await _repo.fetchReportsHub();
      state = state.copyWith(data: d, isLoading: false);
    } catch (e) {
      state = state.copyWith(isLoading: false, error: e.toString());
    }
  }

  Future<bool> mutate(Future<void> Function(OperationsErpRepository) op) async {
    try {
      await op(_repo);
      await fetch();
      return true;
    } catch (e) {
      state = state.copyWith(error: e.toString());
      return false;
    }
  }
}

final reportsHubProvider =
    NotifierProvider<ReportsHubNotifier, OpsBoxState<ReportsHubModel>>(
      ReportsHubNotifier.new,
    );

class ChatMetaNotifier
    extends Notifier<OpsBoxState<List<Map<String, dynamic>>>> {
  @override
  OpsBoxState<List<Map<String, dynamic>>> build() =>
      const OpsBoxState(data: []);

  OperationsErpRepository get _repo =>
      OperationsErpRepository(ref.read(apiClientProvider));

  Future<void> fetch() async {
    state = state.copyWith(isLoading: true, clearError: true);
    try {
      final d = await _repo.fetchChatMeta();
      state = state.copyWith(data: d, isLoading: false);
    } catch (e) {
      state = state.copyWith(isLoading: false, error: e.toString());
    }
  }

  Future<bool> mutate(Future<void> Function(OperationsErpRepository) op) async {
    try {
      await op(_repo);
      await fetch();
      return true;
    } catch (e) {
      state = state.copyWith(error: e.toString());
      return false;
    }
  }
}

final chatMetaProvider =
    NotifierProvider<
      ChatMetaNotifier,
      OpsBoxState<List<Map<String, dynamic>>>
    >(ChatMetaNotifier.new);
