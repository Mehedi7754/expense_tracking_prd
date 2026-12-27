import '../core/network/api_client.dart';
import '../core/network/api_endpoints.dart';
import '../models/department_model.dart';

class DepartmentRepository {
  final ApiClient _client;

  DepartmentRepository(this._client);

  Future<List<DepartmentModel>> fetchOverview() async {
    final response = await _client.get(ApiEndpoints.departmentsOverview);
    return _parseList(response);
  }

  Future<DepartmentModel?> createDepartment(
    Map<String, dynamic> payload,
  ) async {
    final response = await _client.post(
      ApiEndpoints.departments,
      body: payload,
    );
    if (response is Map<String, dynamic>) {
      final data =
          response['data'] is Map<String, dynamic>
              ? response['data'] as Map<String, dynamic>
              : response;
      return DepartmentModel.fromJson(data);
    }
    return null;
  }

  Future<DepartmentModel?> updateDepartment(
    String id,
    Map<String, dynamic> payload,
  ) async {
    final response = await _client.patch(
      ApiEndpoints.departmentById(id),
      body: payload,
    );
    if (response is Map<String, dynamic>) {
      final data =
          response['data'] is Map<String, dynamic>
              ? response['data'] as Map<String, dynamic>
              : response;
      return DepartmentModel.fromJson(data);
    }
    return null;
  }

  Future<bool> mergeDepartment(
    String sourceId,
    String targetDepartmentId,
  ) async {
    await _client.post(
      ApiEndpoints.mergeDepartment(sourceId),
      body: {'targetDepartmentId': targetDepartmentId},
    );
    return true;
  }

  List<DepartmentModel> _parseList(dynamic response) {
    dynamic raw = response;
    if (response is Map<String, dynamic>) {
      raw =
          response['departments'] ??
          response['data'] ??
          response['items'] ??
          const [];
    }
    if (raw is List) {
      return raw
          .whereType<Map>()
          .map(
            (m) => DepartmentModel.fromJson(
              m.map((k, v) => MapEntry(k.toString(), v)),
            ),
          )
          .toList();
    }
    return const [];
  }
}
