import '../core/network/api_client.dart';
import '../core/network/api_endpoints.dart';
import '../models/admin_erp_models.dart';

class AdminErpRepository {
  final ApiClient _client;

  AdminErpRepository(this._client);

  // ==================== Equipment Lifecycle ====================
  Future<List<EquipmentAssetModel>> fetchEquipment() async {
    final res = await _client.get(ApiEndpoints.equipment);
    if (res is Map<String, dynamic>) {
      final data =
          res['data'] is Map<String, dynamic>
              ? res['data'] as Map<String, dynamic>
              : res;
      final usageLogs = _extractList(data['usageLogs'] ?? data['usage_logs']);
      final maintLogs = _extractList(
        data['maintenanceRecords'] ?? data['maintenance_records'],
      );
      final usageByAsset = <String, List<Map<String, dynamic>>>{};
      for (final u in usageLogs) {
        final aid = (u['assetId'] ?? u['asset_id'] ?? '').toString();
        if (aid.isNotEmpty) usageByAsset.putIfAbsent(aid, () => []).add(u);
      }
      final maintByAsset = <String, List<Map<String, dynamic>>>{};
      for (final m in maintLogs) {
        final aid = (m['assetId'] ?? m['asset_id'] ?? '').toString();
        if (aid.isNotEmpty) maintByAsset.putIfAbsent(aid, () => []).add(m);
      }
      return _extractList(res).map((raw) {
        final id = (raw['id'] ?? '').toString();
        final merged = Map<String, dynamic>.from(raw);
        if (merged['usage_logs'] == null &&
            merged['usageLogs'] == null &&
            usageByAsset.containsKey(id)) {
          merged['usageLogs'] = usageByAsset[id];
        }
        if (merged['maintenance_logs'] == null &&
            merged['maintenanceLogs'] == null &&
            maintByAsset.containsKey(id)) {
          merged['maintenanceLogs'] = maintByAsset[id];
        }
        return EquipmentAssetModel.fromJson(merged);
      }).toList();
    }
    return _extractList(res).map(EquipmentAssetModel.fromJson).toList();
  }

  Future<void> createEquipment(Map<String, dynamic> payload) async {
    await _client.post(ApiEndpoints.equipment, body: payload);
  }

  Future<void> updateEquipment(String id, Map<String, dynamic> payload) async {
    await _client.patch(ApiEndpoints.equipmentById(id), body: payload);
  }

  Future<void> checkoutEquipment(
    String id,
    Map<String, dynamic> payload,
  ) async {
    await _client.post(ApiEndpoints.equipmentCheckout(id), body: payload);
  }

  Future<void> checkinEquipment(String id, Map<String, dynamic> payload) async {
    await _client.post(ApiEndpoints.equipmentCheckin(id), body: payload);
  }

  Future<void> addMaintenance(String id, Map<String, dynamic> payload) async {
    await _client.post(ApiEndpoints.equipmentMaintenance(id), body: payload);
  }

  Future<Map<String, dynamic>?> verifyAssetTag(String code) async {
    final res = await _client.get(ApiEndpoints.assetVerifyTag(code));
    if (res is Map<String, dynamic>) return res;
    return null;
  }

  // ==================== Survey Activity Logs ====================
  Future<List<SurveyLogModel>> fetchSurveyLogs() async {
    final res = await _client.get(ApiEndpoints.surveyLogs);
    return _extractList(res).map(SurveyLogModel.fromJson).toList();
  }

  Future<void> createSurveyLog(Map<String, dynamic> payload) async {
    await _client.post(ApiEndpoints.surveyLogs, body: payload);
  }

  Future<void> decideSurveyLog(String id, String status) async {
    await _client.patch(
      ApiEndpoints.surveyLogDecision(id),
      body: {'status': status},
    );
  }

  // ==================== CRM, Clients & Billing (Admin Only) ====================
  Future<CrmWorkspaceModel> fetchCrm() async {
    final res = await _client.get(ApiEndpoints.crmWorkspace);
    if (res is Map<String, dynamic>) {
      return CrmWorkspaceModel.fromJson(res);
    }
    return const CrmWorkspaceModel();
  }

  Future<void> createClient(Map<String, dynamic> payload) async {
    await _client.post(ApiEndpoints.clients, body: payload);
  }

  Future<void> createContract(Map<String, dynamic> payload) async {
    await _client.post(ApiEndpoints.crmContracts, body: payload);
  }

  Future<void> createInvoice(Map<String, dynamic> payload) async {
    await _client.post(ApiEndpoints.crmInvoices, body: payload);
  }

  Future<void> recordClientPayment(Map<String, dynamic> payload) async {
    await _client.post(ApiEndpoints.crmPayments, body: payload);
  }

  Future<void> createTender(Map<String, dynamic> payload) async {
    await _client.post(ApiEndpoints.crmTenders, body: payload);
  }

  Future<void> createFollowup(Map<String, dynamic> payload) async {
    await _client.post(ApiEndpoints.crmFollowups, body: payload);
  }

  // ==================== Central Multi-Stage Approvals ====================
  Future<(List<CentralApprovalItemModel>, List<ApprovalRuleModel>)>
  fetchCentralApprovals() async {
    final res = await _client.get(ApiEndpoints.centralApprovals);
    if (res is Map<String, dynamic>) {
      final data =
          res['data'] is Map<String, dynamic>
              ? res['data'] as Map<String, dynamic>
              : res;
      final items =
          _extractList(data['items'] ?? data['requests'] ?? data['queue'])
              .map(CentralApprovalItemModel.fromJson)
              .toList();
      var rules =
          _extractList(data['rules'])
              .map(ApprovalRuleModel.fromJson)
              .toList();
      if (rules.isEmpty) {
        try {
          final rulesRes = await _client.get(ApiEndpoints.approvalRulesList);
          rules =
              _extractList(rulesRes)
                  .map(ApprovalRuleModel.fromJson)
                  .toList();
        } catch (_) {}
      }
      return (items, rules);
    }
    if (res is List) {
      return (
        _extractList(res).map(CentralApprovalItemModel.fromJson).toList(),
        const <ApprovalRuleModel>[],
      );
    }
    return (const <CentralApprovalItemModel>[], const <ApprovalRuleModel>[]);
  }

  Future<void> executeApprovalDecision(Map<String, dynamic> payload) async {
    await _client.post(ApiEndpoints.approvalDecision, body: payload);
  }

  Future<void> saveApprovalRule(Map<String, dynamic> payload) async {
    await _client.put(ApiEndpoints.approvalRules, body: payload);
  }

  List<Map<String, dynamic>> _extractList(dynamic res) {
    dynamic raw = res;
    if (res is Map<String, dynamic>) {
      raw =
          res['data'] ??
          res['items'] ??
          res['assets'] ??
          res['equipment'] ??
          res['logs'] ??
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
