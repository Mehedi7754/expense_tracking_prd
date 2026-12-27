import '../core/network/api_client.dart';
import '../core/network/api_endpoints.dart';
import '../models/hr_workflow_models.dart';

class HrWorkflowRepository {
  final ApiClient _client;

  HrWorkflowRepository(this._client);

  // ==================== Salary Allocation ====================
  Future<List<SalaryAllocationModel>> fetchAllocations({
    String? month,
    String? projectId,
    String? userId,
  }) async {
    final params = <String, dynamic>{
      if (month != null && month.isNotEmpty) 'month': month,
      if (projectId != null && projectId.isNotEmpty) 'projectId': projectId,
      if (userId != null && userId.isNotEmpty) 'userId': userId,
    };
    final response = await _client.get(
      ApiEndpoints.salaryAllocations,
      queryParams: params.isEmpty ? null : params,
    );
    return _extractList(response)
        .map(SalaryAllocationModel.fromJson)
        .toList();
  }

  Future<void> saveAllocation(Map<String, dynamic> payload) async {
    await _client.post(ApiEndpoints.salaryAllocations, body: payload);
  }

  // ==================== Employee Advances ====================
  Future<List<EmployeeAdvanceModel>> fetchAdvances({
    String? status,
    String? department,
  }) async {
    final params = <String, dynamic>{
      if (status != null && status.isNotEmpty) 'status': status,
      if (department != null && department.isNotEmpty) 'department': department,
    };
    final response = await _client.get(
      ApiEndpoints.advances,
      queryParams: params.isEmpty ? null : params,
    );
    return _extractList(response)
        .map(EmployeeAdvanceModel.fromJson)
        .toList();
  }

  Future<void> createAdvance(Map<String, dynamic> payload) async {
    await _client.post(ApiEndpoints.advances, body: payload);
  }

  Future<void> updateAdvance(String id, Map<String, dynamic> payload) async {
    await _client.patch(ApiEndpoints.advanceById(id), body: payload);
  }

  Future<void> decideAdvance(String id, Map<String, dynamic> payload) async {
    await _client.patch(ApiEndpoints.advanceDecision(id), body: payload);
  }

  Future<void> settleAdvance(String id, Map<String, dynamic> payload) async {
    await _client.post(ApiEndpoints.advanceSettlements(id), body: payload);
  }

  // ==================== Timesheets ====================
  Future<List<TimesheetModel>> fetchTimesheets({
    String? month,
    String? userId,
    String? department,
  }) async {
    final params = <String, dynamic>{
      if (month != null && month.isNotEmpty) 'month': month,
      if (userId != null && userId.isNotEmpty) 'userId': userId,
      if (department != null && department.isNotEmpty) 'department': department,
    };
    final response = await _client.get(
      ApiEndpoints.timesheets,
      queryParams: params.isEmpty ? null : params,
    );
    return _extractList(response).map(TimesheetModel.fromJson).toList();
  }

  Future<void> submitTimesheet(Map<String, dynamic> payload) async {
    await _client.post(ApiEndpoints.timesheets, body: payload);
  }

  Future<void> reviewTimesheet(String id, Map<String, dynamic> payload) async {
    await _client.patch(ApiEndpoints.timesheetReview(id), body: payload);
  }

  List<Map<String, dynamic>> _extractList(dynamic response) {
    dynamic raw = response;
    if (response is Map<String, dynamic>) {
      raw =
          response['data'] ??
          response['items'] ??
          response['allocations'] ??
          response['advances'] ??
          response['timesheets'] ??
          const [];
    }
    if (raw is List) {
      return raw
          .whereType<Map>()
          .map((e) => e.map((k, v) => MapEntry(k.toString(), v)))
          .toList();
    }
    return const [];
  }
}
