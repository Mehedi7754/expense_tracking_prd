import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../core/network/api_client.dart';
import '../models/project_tracking_models.dart';
import '../repositories/project_erp_repository.dart';

class ProjectTrackingState {
  final ProjectTrackingBundle bundle;
  final bool isLoading;
  final String? error;
  final String? selectedProjectId;

  const ProjectTrackingState({
    this.bundle = const ProjectTrackingBundle(),
    this.isLoading = false,
    this.error,
    this.selectedProjectId,
  });

  ProjectTrackingState copyWith({
    ProjectTrackingBundle? bundle,
    bool? isLoading,
    String? error,
    bool clearError = false,
    String? selectedProjectId,
    bool clearProject = false,
  }) {
    return ProjectTrackingState(
      bundle: bundle ?? this.bundle,
      isLoading: isLoading ?? this.isLoading,
      error: clearError ? null : (error ?? this.error),
      selectedProjectId:
          clearProject ? null : (selectedProjectId ?? this.selectedProjectId),
    );
  }
}

class ProjectTrackingNotifier extends Notifier<ProjectTrackingState> {
  @override
  ProjectTrackingState build() => const ProjectTrackingState();

  ProjectErpRepository get _repo =>
      ProjectErpRepository(ref.read(apiClientProvider));

  Future<void> fetchTracking({String? projectId}) async {
    state = state.copyWith(
      isLoading: true,
      clearError: true,
      selectedProjectId: projectId,
      clearProject: projectId == null || projectId.isEmpty,
    );
    try {
      final bundle = await _repo.fetchTracking(projectId: projectId);
      state = state.copyWith(bundle: bundle, isLoading: false);
    } catch (e) {
      state = state.copyWith(isLoading: false, error: e.toString());
    }
  }

  Future<bool> mutate(Future<void> Function(ProjectErpRepository) op) async {
    try {
      await op(_repo);
      await fetchTracking(projectId: state.selectedProjectId);
      return true;
    } catch (e) {
      state = state.copyWith(error: e.toString());
      return false;
    }
  }
}

final projectTrackingProvider =
    NotifierProvider<ProjectTrackingNotifier, ProjectTrackingState>(
      ProjectTrackingNotifier.new,
    );

class ProjectProfitabilityState {
  final ProjectProfitabilityModel data;
  final bool isLoading;
  final String? error;
  final String? selectedProjectId;

  const ProjectProfitabilityState({
    this.data = const ProjectProfitabilityModel(),
    this.isLoading = false,
    this.error,
    this.selectedProjectId,
  });

  ProjectProfitabilityState copyWith({
    ProjectProfitabilityModel? data,
    bool? isLoading,
    String? error,
    bool clearError = false,
    String? selectedProjectId,
    bool clearProject = false,
  }) {
    return ProjectProfitabilityState(
      data: data ?? this.data,
      isLoading: isLoading ?? this.isLoading,
      error: clearError ? null : (error ?? this.error),
      selectedProjectId:
          clearProject ? null : (selectedProjectId ?? this.selectedProjectId),
    );
  }
}

class ProjectProfitabilityNotifier extends Notifier<ProjectProfitabilityState> {
  @override
  ProjectProfitabilityState build() => const ProjectProfitabilityState();

  Future<void> fetchProfitability({String? projectId}) async {
    state = state.copyWith(
      isLoading: true,
      clearError: true,
      selectedProjectId: projectId,
      clearProject: projectId == null || projectId.isEmpty,
    );
    try {
      final repo = ProjectErpRepository(ref.read(apiClientProvider));
      final data = await repo.fetchProfitability(projectId: projectId);
      state = state.copyWith(data: data, isLoading: false);
    } catch (e) {
      state = state.copyWith(isLoading: false, error: e.toString());
    }
  }
}

final projectProfitabilityProvider =
    NotifierProvider<ProjectProfitabilityNotifier, ProjectProfitabilityState>(
      ProjectProfitabilityNotifier.new,
    );
