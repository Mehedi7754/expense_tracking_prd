import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../core/network/api_client.dart';
import '../core/network/api_endpoints.dart';
import '../models/executive_dashboard_model.dart';

class ExecutiveDashboardState {
  final ExecutiveDashboardModel data;
  final bool isLoading;
  final String? error;

  const ExecutiveDashboardState({
    this.data = const ExecutiveDashboardModel(),
    this.isLoading = false,
    this.error,
  });

  ExecutiveDashboardState copyWith({
    ExecutiveDashboardModel? data,
    bool? isLoading,
    String? error,
    bool clearError = false,
  }) {
    return ExecutiveDashboardState(
      data: data ?? this.data,
      isLoading: isLoading ?? this.isLoading,
      error: clearError ? null : (error ?? this.error),
    );
  }
}

class ExecutiveDashboardNotifier extends Notifier<ExecutiveDashboardState> {
  @override
  ExecutiveDashboardState build() => const ExecutiveDashboardState();

  Future<void> fetchDashboard() async {
    state = state.copyWith(isLoading: true, clearError: true);
    try {
      final client = ref.read(apiClientProvider);
      final response = await client.get(ApiEndpoints.executiveDashboard);
      if (response is Map<String, dynamic>) {
        state = state.copyWith(
          data: ExecutiveDashboardModel.fromJson(response),
          isLoading: false,
        );
      } else {
        state = state.copyWith(isLoading: false);
      }
    } catch (e) {
      state = state.copyWith(isLoading: false, error: e.toString());
    }
  }
}

final executiveDashboardProvider =
    NotifierProvider<ExecutiveDashboardNotifier, ExecutiveDashboardState>(
      ExecutiveDashboardNotifier.new,
    );
