import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../core/network/api_client.dart';
import '../core/utils/environment_utils.dart';
import '../models/department_model.dart';
import '../repositories/department_repository.dart';

class DepartmentState {
  final List<DepartmentModel> departments;
  final bool isLoading;
  final String? error;
  final String? selectedDepartmentId;

  const DepartmentState({
    this.departments = const [],
    this.isLoading = false,
    this.error,
    this.selectedDepartmentId,
  });

  DepartmentModel? get selectedDepartment {
    if (departments.isEmpty) return null;
    if (selectedDepartmentId != null) {
      for (final d in departments) {
        if (d.id == selectedDepartmentId) return d;
      }
    }
    return departments.first;
  }

  DepartmentState copyWith({
    List<DepartmentModel>? departments,
    bool? isLoading,
    String? error,
    bool clearError = false,
    String? selectedDepartmentId,
  }) {
    return DepartmentState(
      departments: departments ?? this.departments,
      isLoading: isLoading ?? this.isLoading,
      error: clearError ? null : (error ?? this.error),
      selectedDepartmentId: selectedDepartmentId ?? this.selectedDepartmentId,
    );
  }
}

class DepartmentNotifier extends Notifier<DepartmentState> {
  @override
  DepartmentState build() {
    if (!EnvironmentUtils.isTestEnvironment) {
      Future.microtask(fetchDepartments);
    }
    return const DepartmentState();
  }

  DepartmentRepository get _repo =>
      DepartmentRepository(ref.read(apiClientProvider));

  Future<void> fetchDepartments() async {
    state = state.copyWith(isLoading: true, clearError: true);
    try {
      final list = await _repo.fetchOverview();
      state = state.copyWith(
        departments: list,
        isLoading: false,
        selectedDepartmentId:
            state.selectedDepartmentId ??
            (list.isNotEmpty ? list.first.id : null),
      );
    } catch (e) {
      state = state.copyWith(
        isLoading: false,
        error: e.toString(),
      );
    }
  }

  void selectDepartment(String id) {
    state = state.copyWith(selectedDepartmentId: id);
  }

  Future<bool> createDepartment(Map<String, dynamic> payload) async {
    try {
      final created = await _repo.createDepartment(payload);
      await fetchDepartments();
      if (created != null) {
        state = state.copyWith(selectedDepartmentId: created.id);
      }
      return true;
    } catch (e) {
      state = state.copyWith(error: e.toString());
      return false;
    }
  }

  Future<bool> updateDepartment(
    String id,
    Map<String, dynamic> payload,
  ) async {
    try {
      await _repo.updateDepartment(id, payload);
      await fetchDepartments();
      return true;
    } catch (e) {
      state = state.copyWith(error: e.toString());
      return false;
    }
  }

  Future<bool> mergeDepartment(
    String sourceId,
    String targetDepartmentId,
  ) async {
    try {
      await _repo.mergeDepartment(sourceId, targetDepartmentId);
      await fetchDepartments();
      return true;
    } catch (e) {
      state = state.copyWith(error: e.toString());
      return false;
    }
  }
}

final departmentProvider =
    NotifierProvider<DepartmentNotifier, DepartmentState>(
      DepartmentNotifier.new,
    );
