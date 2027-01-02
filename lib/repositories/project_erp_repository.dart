import '../core/network/api_client.dart';
import '../core/network/api_endpoints.dart';
import '../models/project_tracking_models.dart';

class ProjectErpRepository {
  final ApiClient _client;

  ProjectErpRepository(this._client);

  Future<ProjectTrackingBundle> fetchTracking({String? projectId}) async {
    final response = await _client.get(
      ApiEndpoints.projectTracking,
      queryParams:
          projectId != null && projectId.isNotEmpty
              ? {'projectId': projectId}
              : null,
    );
    if (response is Map<String, dynamic>) {
      return ProjectTrackingBundle.fromJson(response);
    }
    return const ProjectTrackingBundle();
  }

  Future<void> createDocument(Map<String, dynamic> payload) async {
    await _client.post(ApiEndpoints.projectDocuments, body: payload);
  }

  Future<void> reviewDocument(String id, Map<String, dynamic> payload) async {
    await _client.patch(ApiEndpoints.reviewProjectDocument(id), body: payload);
  }

  Future<void> createMilestone(Map<String, dynamic> payload) async {
    await _client.post(ApiEndpoints.projectMilestones, body: payload);
  }

  Future<void> updateMilestone(String id, Map<String, dynamic> payload) async {
    await _client.patch(ApiEndpoints.projectMilestoneById(id), body: payload);
  }

  Future<void> createDeliverable(Map<String, dynamic> payload) async {
    await _client.post(ApiEndpoints.projectDeliverables, body: payload);
  }

  Future<void> updateDeliverable(
    String id,
    Map<String, dynamic> payload,
  ) async {
    await _client.patch(ApiEndpoints.projectDeliverableById(id), body: payload);
  }

  Future<void> createRisk(Map<String, dynamic> payload) async {
    await _client.post(ApiEndpoints.projectRisks, body: payload);
  }

  Future<ProjectProfitabilityModel> fetchProfitability({
    String? projectId,
  }) async {
    final response = await _client.get(
      ApiEndpoints.projectProfitability,
      queryParams:
          projectId != null && projectId.isNotEmpty
              ? {'projectId': projectId}
              : null,
    );
    if (response is Map<String, dynamic>) {
      return ProjectProfitabilityModel.fromJson(response);
    }
    return const ProjectProfitabilityModel();
  }
}
