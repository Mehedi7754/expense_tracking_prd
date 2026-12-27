import '../core/network/api_client.dart';
import '../core/network/api_endpoints.dart';
import '../models/operations_erp_models.dart';

class OperationsErpRepository {
  final ApiClient _client;

  OperationsErpRepository(this._client);

  // ==================== Procurement & Inventory ====================
  Future<ProcurementWorkspaceModel> fetchProcurement({
    bool employeeSelf = false,
  }) async {
    final res = await _client.get(
      employeeSelf
          ? ApiEndpoints.myProcurementInventory
          : ApiEndpoints.procurementOverview,
    );
    if (res is Map<String, dynamic>) {
      return ProcurementWorkspaceModel.fromJson(res);
    }
    return const ProcurementWorkspaceModel();
  }

  Future<void> createItem(Map<String, dynamic> payload) async {
    await _client.post(ApiEndpoints.procurementItems, body: payload);
  }

  Future<void> createPurchaseRequest(
    Map<String, dynamic> payload, {
    bool employeeSelf = false,
  }) async {
    await _client.post(
      employeeSelf
          ? ApiEndpoints.myProcurementRequests
          : ApiEndpoints.procurementRequests,
      body: payload,
    );
  }

  Future<void> requestAction(String id, String action) async {
    await _client.post(
      ApiEndpoints.procurementRequestAction(id, action),
      body: const {},
    );
  }

  Future<void> createMovement(Map<String, dynamic> payload) async {
    await _client.post(ApiEndpoints.procurementMovements, body: payload);
  }

  Future<void> acknowledgeMovement(String id) async {
    await _client.post(
      ApiEndpoints.myProcurementAcknowledge(id),
      body: const {},
    );
  }

  Future<void> requestReturn(Map<String, dynamic> payload) async {
    await _client.post(
      ApiEndpoints.myProcurementReturnRequest,
      body: payload,
    );
  }

  // ==================== Communications Hub ====================
  Future<CommunicationsHubModel> fetchCommunications() async {
    final res = await _client.get(ApiEndpoints.communicationsHub);
    if (res is Map<String, dynamic>) {
      return CommunicationsHubModel.fromJson(res);
    }
    return const CommunicationsHubModel();
  }

  Future<void> createAnnouncement(Map<String, dynamic> payload) async {
    await _client.post(ApiEndpoints.announcements, body: payload);
  }

  Future<void> createCalendarEvent(Map<String, dynamic> payload) async {
    await _client.post(ApiEndpoints.calendarEvents, body: payload);
  }

  // ==================== Reports Hub & Schedules ====================
  Future<ReportsHubModel> fetchReportsHub() async {
    final res = await _client.get(ApiEndpoints.reportsHub);
    if (res is Map<String, dynamic>) {
      return ReportsHubModel.fromJson(res);
    }
    return const ReportsHubModel();
  }

  Future<void> createReportSchedule(Map<String, dynamic> payload) async {
    await _client.post(ApiEndpoints.reportSchedules, body: payload);
  }

  Future<void> toggleReportSchedule(String id, bool isActive) async {
    await _client.patch(
      ApiEndpoints.reportScheduleById(id),
      body: {'isActive': isActive},
    );
  }

  // ==================== Chat Metadata & Groups ====================
  Future<List<Map<String, dynamic>>> fetchChatMeta() async {
    final res = await _client.get(ApiEndpoints.chatChannelsMeta);
    if (res is List) {
      return res
          .whereType<Map>()
          .map((e) => e.map((k, v) => MapEntry(k.toString(), v)))
          .toList();
    }
    return const [];
  }

  Future<void> createChatGroup(Map<String, dynamic> payload) async {
    await _client.post(ApiEndpoints.chatCustomGroups, body: payload);
  }

  Future<void> updateChatChannelMeta(
    String id,
    Map<String, dynamic> payload,
  ) async {
    await _client.patch(ApiEndpoints.chatChannelMetaById(id), body: payload);
  }
}
