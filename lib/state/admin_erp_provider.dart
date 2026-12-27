import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../core/network/api_client.dart';
import '../models/admin_erp_models.dart';
import '../repositories/admin_erp_repository.dart';

class AsyncListState<T> {
  final List<T> items;
  final bool isLoading;
  final String? error;
  final String? selectedId;

  const AsyncListState({
    this.items = const [],
    this.isLoading = false,
    this.error,
    this.selectedId,
  });

  AsyncListState<T> copyWith({
    List<T>? items,
    bool? isLoading,
    String? error,
    bool clearError = false,
    String? selectedId,
  }) {
    return AsyncListState<T>(
      items: items ?? this.items,
      isLoading: isLoading ?? this.isLoading,
      error: clearError ? null : (error ?? this.error),
      selectedId: selectedId ?? this.selectedId,
    );
  }
}

class EquipmentNotifier extends Notifier<AsyncListState<EquipmentAssetModel>> {
  @override
  AsyncListState<EquipmentAssetModel> build() => const AsyncListState();

  AdminErpRepository get _repo =>
      AdminErpRepository(ref.read(apiClientProvider));

  Future<void> fetchEquipment() async {
    state = state.copyWith(isLoading: true, clearError: true);
    try {
      final list = await _repo.fetchEquipment();
      state = state.copyWith(
        items: list,
        isLoading: false,
        selectedId:
            state.selectedId ?? (list.isNotEmpty ? list.first.id : null),
      );
    } catch (e) {
      state = state.copyWith(isLoading: false, error: e.toString());
    }
  }

  void select(String id) => state = state.copyWith(selectedId: id);

  Future<bool> mutate(Future<void> Function(AdminErpRepository) op) async {
    try {
      await op(_repo);
      await fetchEquipment();
      return true;
    } catch (e) {
      state = state.copyWith(error: e.toString());
      return false;
    }
  }
}

final equipmentProvider =
    NotifierProvider<EquipmentNotifier, AsyncListState<EquipmentAssetModel>>(
      EquipmentNotifier.new,
    );

class SurveyLogsNotifier extends Notifier<AsyncListState<SurveyLogModel>> {
  @override
  AsyncListState<SurveyLogModel> build() => const AsyncListState();

  AdminErpRepository get _repo =>
      AdminErpRepository(ref.read(apiClientProvider));

  Future<void> fetchLogs() async {
    state = state.copyWith(isLoading: true, clearError: true);
    try {
      final list = await _repo.fetchSurveyLogs();
      state = state.copyWith(
        items: list,
        isLoading: false,
        selectedId:
            state.selectedId ?? (list.isNotEmpty ? list.first.id : null),
      );
    } catch (e) {
      state = state.copyWith(isLoading: false, error: e.toString());
    }
  }

  void select(String id) => state = state.copyWith(selectedId: id);

  Future<bool> mutate(Future<void> Function(AdminErpRepository) op) async {
    try {
      await op(_repo);
      await fetchLogs();
      return true;
    } catch (e) {
      state = state.copyWith(error: e.toString());
      return false;
    }
  }
}

final surveyLogsProvider =
    NotifierProvider<SurveyLogsNotifier, AsyncListState<SurveyLogModel>>(
      SurveyLogsNotifier.new,
    );

class CrmState {
  final CrmWorkspaceModel workspace;
  final bool isLoading;
  final String? error;
  final String? selectedClientId;

  const CrmState({
    this.workspace = const CrmWorkspaceModel(),
    this.isLoading = false,
    this.error,
    this.selectedClientId,
  });

  CrmState copyWith({
    CrmWorkspaceModel? workspace,
    bool? isLoading,
    String? error,
    bool clearError = false,
    String? selectedClientId,
  }) {
    return CrmState(
      workspace: workspace ?? this.workspace,
      isLoading: isLoading ?? this.isLoading,
      error: clearError ? null : (error ?? this.error),
      selectedClientId: selectedClientId ?? this.selectedClientId,
    );
  }
}

class CrmNotifier extends Notifier<CrmState> {
  @override
  CrmState build() => const CrmState();

  AdminErpRepository get _repo =>
      AdminErpRepository(ref.read(apiClientProvider));

  Future<void> fetchCrm() async {
    state = state.copyWith(isLoading: true, clearError: true);
    try {
      final ws = await _repo.fetchCrm();
      state = state.copyWith(
        workspace: ws,
        isLoading: false,
        selectedClientId:
            state.selectedClientId ??
            (ws.clients.isNotEmpty
                ? (ws.clients.first['id'] ?? '').toString()
                : null),
      );
    } catch (e) {
      state = state.copyWith(isLoading: false, error: e.toString());
    }
  }

  void selectClient(String id) => state = state.copyWith(selectedClientId: id);

  Future<bool> mutate(Future<void> Function(AdminErpRepository) op) async {
    try {
      await op(_repo);
      await fetchCrm();
      return true;
    } catch (e) {
      state = state.copyWith(error: e.toString());
      return false;
    }
  }
}

final crmProvider = NotifierProvider<CrmNotifier, CrmState>(CrmNotifier.new);

class CentralApprovalsState {
  final List<CentralApprovalItemModel> items;
  final List<ApprovalRuleModel> rules;
  final bool isLoading;
  final String? error;
  final String? selectedId;

  const CentralApprovalsState({
    this.items = const [],
    this.rules = const [],
    this.isLoading = false,
    this.error,
    this.selectedId,
  });

  CentralApprovalsState copyWith({
    List<CentralApprovalItemModel>? items,
    List<ApprovalRuleModel>? rules,
    bool? isLoading,
    String? error,
    bool clearError = false,
    String? selectedId,
  }) {
    return CentralApprovalsState(
      items: items ?? this.items,
      rules: rules ?? this.rules,
      isLoading: isLoading ?? this.isLoading,
      error: clearError ? null : (error ?? this.error),
      selectedId: selectedId ?? this.selectedId,
    );
  }
}

class CentralApprovalsNotifier extends Notifier<CentralApprovalsState> {
  @override
  CentralApprovalsState build() => const CentralApprovalsState();

  AdminErpRepository get _repo =>
      AdminErpRepository(ref.read(apiClientProvider));

  Future<void> fetchApprovals() async {
    state = state.copyWith(isLoading: true, clearError: true);
    try {
      final (items, rules) = await _repo.fetchCentralApprovals();
      state = state.copyWith(
        items: items,
        rules: rules,
        isLoading: false,
        selectedId:
            state.selectedId ?? (items.isNotEmpty ? items.first.id : null),
      );
    } catch (e) {
      state = state.copyWith(isLoading: false, error: e.toString());
    }
  }

  void select(String id) => state = state.copyWith(selectedId: id);

  Future<bool> decide(Map<String, dynamic> payload) async {
    try {
      await _repo.executeApprovalDecision(payload);
      await fetchApprovals();
      return true;
    } catch (e) {
      state = state.copyWith(error: e.toString());
      return false;
    }
  }

  Future<bool> saveRule(Map<String, dynamic> payload) async {
    try {
      await _repo.saveApprovalRule(payload);
      await fetchApprovals();
      return true;
    } catch (e) {
      state = state.copyWith(error: e.toString());
      return false;
    }
  }
}

final centralApprovalsProvider =
    NotifierProvider<CentralApprovalsNotifier, CentralApprovalsState>(
      CentralApprovalsNotifier.new,
    );
