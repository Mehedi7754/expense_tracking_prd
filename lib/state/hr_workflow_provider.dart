import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../core/network/api_client.dart';
import '../models/hr_workflow_models.dart';
import '../repositories/hr_workflow_repository.dart';

class HrListState<T> {
  final List<T> items;
  final bool isLoading;
  final String? error;
  final String? selectedId;

  const HrListState({
    this.items = const [],
    this.isLoading = false,
    this.error,
    this.selectedId,
  });

  HrListState<T> copyWith({
    List<T>? items,
    bool? isLoading,
    String? error,
    bool clearError = false,
    String? selectedId,
  }) {
    return HrListState<T>(
      items: items ?? this.items,
      isLoading: isLoading ?? this.isLoading,
      error: clearError ? null : (error ?? this.error),
      selectedId: selectedId ?? this.selectedId,
    );
  }
}

class SalaryAllocationNotifier
    extends Notifier<HrListState<SalaryAllocationModel>> {
  @override
  HrListState<SalaryAllocationModel> build() => const HrListState();

  HrWorkflowRepository get _repo =>
      HrWorkflowRepository(ref.read(apiClientProvider));

  Future<void> fetchAllocations({
    String? month,
    String? projectId,
    String? userId,
  }) async {
    state = state.copyWith(isLoading: true, clearError: true);
    try {
      final list = await _repo.fetchAllocations(
        month: month,
        projectId: projectId,
        userId: userId,
      );
      state = state.copyWith(items: list, isLoading: false);
    } catch (e) {
      state = state.copyWith(isLoading: false, error: e.toString());
    }
  }

  Future<bool> saveAllocation(
    Map<String, dynamic> payload, {
    String? reloadMonth,
  }) async {
    try {
      await _repo.saveAllocation(payload);
      await fetchAllocations(month: reloadMonth);
      return true;
    } catch (e) {
      state = state.copyWith(error: e.toString());
      return false;
    }
  }
}

final salaryAllocationProvider =
    NotifierProvider<
      SalaryAllocationNotifier,
      HrListState<SalaryAllocationModel>
    >(SalaryAllocationNotifier.new);

class EmployeeAdvanceNotifier
    extends Notifier<HrListState<EmployeeAdvanceModel>> {
  @override
  HrListState<EmployeeAdvanceModel> build() => const HrListState();

  HrWorkflowRepository get _repo =>
      HrWorkflowRepository(ref.read(apiClientProvider));

  Future<void> fetchAdvances({String? status, String? department}) async {
    state = state.copyWith(isLoading: true, clearError: true);
    try {
      final list = await _repo.fetchAdvances(
        status: status,
        department: department,
      );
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

  void selectAdvance(String id) => state = state.copyWith(selectedId: id);

  Future<bool> createAdvance(Map<String, dynamic> payload) async {
    try {
      await _repo.createAdvance(payload);
      await fetchAdvances();
      return true;
    } catch (e) {
      state = state.copyWith(error: e.toString());
      return false;
    }
  }

  Future<bool> updateAdvance(String id, Map<String, dynamic> payload) async {
    try {
      await _repo.updateAdvance(id, payload);
      await fetchAdvances();
      return true;
    } catch (e) {
      state = state.copyWith(error: e.toString());
      return false;
    }
  }

  Future<bool> decideAdvance(String id, Map<String, dynamic> payload) async {
    try {
      await _repo.decideAdvance(id, payload);
      await fetchAdvances();
      return true;
    } catch (e) {
      state = state.copyWith(error: e.toString());
      return false;
    }
  }

  Future<bool> settleAdvance(String id, Map<String, dynamic> payload) async {
    try {
      await _repo.settleAdvance(id, payload);
      await fetchAdvances();
      return true;
    } catch (e) {
      state = state.copyWith(error: e.toString());
      return false;
    }
  }
}

final employeeAdvanceProvider =
    NotifierProvider<
      EmployeeAdvanceNotifier,
      HrListState<EmployeeAdvanceModel>
    >(EmployeeAdvanceNotifier.new);

class TimesheetNotifier extends Notifier<HrListState<TimesheetModel>> {
  @override
  HrListState<TimesheetModel> build() => const HrListState();

  HrWorkflowRepository get _repo =>
      HrWorkflowRepository(ref.read(apiClientProvider));

  Future<void> fetchTimesheets({
    String? month,
    String? userId,
    String? department,
  }) async {
    state = state.copyWith(isLoading: true, clearError: true);
    try {
      final list = await _repo.fetchTimesheets(
        month: month,
        userId: userId,
        department: department,
      );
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

  void selectTimesheet(String id) => state = state.copyWith(selectedId: id);

  Future<bool> submitTimesheet(
    Map<String, dynamic> payload, {
    String? reloadMonth,
  }) async {
    try {
      await _repo.submitTimesheet(payload);
      await fetchTimesheets(month: reloadMonth);
      return true;
    } catch (e) {
      state = state.copyWith(error: e.toString());
      return false;
    }
  }

  Future<bool> reviewTimesheet(
    String id,
    Map<String, dynamic> payload, {
    String? reloadMonth,
  }) async {
    try {
      await _repo.reviewTimesheet(id, payload);
      await fetchTimesheets(month: reloadMonth);
      return true;
    } catch (e) {
      state = state.copyWith(error: e.toString());
      return false;
    }
  }
}

final timesheetProvider =
    NotifierProvider<TimesheetNotifier, HrListState<TimesheetModel>>(
      TimesheetNotifier.new,
    );
