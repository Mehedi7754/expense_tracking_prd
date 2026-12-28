/// Dynamic models for Administration (`03-admin` slides 7/8, 15/16, 26, 39/40):
/// Equipment Lifecycle, Survey Activity Logs, CRM (Admin-only), and Central Approvals.
library;

double _ad(dynamic v, [double fallback = 0.0]) {
  if (v is num) return v.toDouble();
  return double.tryParse(v?.toString() ?? '') ?? fallback;
}

int _ai(dynamic v, [int fallback = 0]) {
  if (v is int) return v;
  if (v is num) return v.toInt();
  return int.tryParse(v?.toString() ?? '') ?? fallback;
}

List<Map<String, dynamic>> _aml(dynamic raw) {
  if (raw is List) {
    return raw
        .whereType<Map>()
        .map((e) => e.map((k, v) => MapEntry(k.toString(), v)))
        .toList();
  }
  return const [];
}

class EquipmentAssetModel {
  final String id;
  final String assetCode;
  final String name;
  final String category;
  final String brandModel;
  final String serialNumber;
  final DateTime? purchaseDate;
  final double purchaseCost;
  final double salvageValue;
  final double usefulLifeYears;
  final String? warrantyExpiry;
  final String? nextServiceDue;
  final String storeLocation;
  final String? assignedUserId;
  final String assignedUserName;
  final String? assignedProjectId;
  final String assignedProjectName;
  final String conditionStatus;
  final String status;
  final List<Map<String, dynamic>> usageLogs;
  final List<Map<String, dynamic>> maintenanceLogs;
  final List<Map<String, dynamic>> documents;
  final String notes;

  const EquipmentAssetModel({
    required this.id,
    this.assetCode = '',
    required this.name,
    this.category = 'Accessories',
    this.brandModel = '',
    this.serialNumber = '',
    this.purchaseDate,
    this.purchaseCost = 0.0,
    this.salvageValue = 0.0,
    this.usefulLifeYears = 5.0,
    this.warrantyExpiry,
    this.nextServiceDue,
    this.storeLocation = 'Main Store (Office)',
    this.assignedUserId,
    this.assignedUserName = '',
    this.assignedProjectId,
    this.assignedProjectName = '',
    this.conditionStatus = 'good',
    this.status = 'available',
    this.usageLogs = const [],
    this.maintenanceLogs = const [],
    this.documents = const [],
    this.notes = '',
  });

  /// Canonical straight-line depreciation formulas (SRS 3.2).
  double get annualDepreciation =>
      usefulLifeYears > 0
          ? ((purchaseCost - salvageValue) / usefulLifeYears).clamp(
            0.0,
            double.infinity,
          )
          : 0.0;

  double get monthlyDepreciation => annualDepreciation / 12.0;

  double get accumulatedDepreciation {
    if (purchaseDate == null) return 0.0;
    final months =
        ((DateTime.now().year - purchaseDate!.year) * 12) +
        (DateTime.now().month - purchaseDate!.month);
    if (months <= 0) return 0.0;
    final maxDep = (purchaseCost - salvageValue).clamp(0.0, double.infinity);
    return (monthlyDepreciation * months).clamp(0.0, maxDep);
  }

  double get currentBookValue =>
      (purchaseCost - accumulatedDepreciation).clamp(
        salvageValue,
        double.infinity,
      );

  factory EquipmentAssetModel.fromJson(Map<String, dynamic> json) {
    return EquipmentAssetModel(
      id: (json['id'] ?? '').toString(),
      assetCode: (json['asset_code'] ?? json['assetCode'] ?? '').toString(),
      name: (json['name'] ?? '').toString(),
      category: (json['category'] ?? 'Accessories').toString(),
      brandModel: (json['brand_model'] ?? json['brandModel'] ?? '').toString(),
      serialNumber:
          (json['serial_number'] ?? json['serialNumber'] ?? '').toString(),
      purchaseDate: DateTime.tryParse(
        (json['purchase_date'] ?? json['purchaseDate'] ?? '').toString(),
      ),
      purchaseCost: _ad(json['purchase_cost'] ?? json['purchaseCost']),
      salvageValue: _ad(json['salvage_value'] ?? json['salvageValue']),
      usefulLifeYears: _ad(
        json['useful_life_years'] ?? json['usefulLifeYears'],
        5.0,
      ),
      warrantyExpiry:
          (json['warranty_expiry'] ?? json['warrantyExpiry'])?.toString(),
      nextServiceDue:
          (json['next_service_due'] ?? json['nextServiceDue'])?.toString(),
      storeLocation:
          (json['store_location'] ??
                  json['storeLocation'] ??
                  'Main Store (Office)')
              .toString(),
      assignedUserId:
          (json['assigned_user_id'] ?? json['assignedUserId'])?.toString(),
      assignedUserName:
          (json['assigned_user_name'] ?? json['assignedUserName'] ?? '')
              .toString(),
      assignedProjectId:
          (json['assigned_project_id'] ?? json['assignedProjectId'])
              ?.toString(),
      assignedProjectName:
          (json['assigned_project_name'] ?? json['assignedProjectName'] ?? '')
              .toString(),
      conditionStatus:
          (json['condition_status'] ?? json['conditionStatus'] ?? 'good')
              .toString(),
      status: (json['status'] ?? 'available').toString(),
      usageLogs: _aml(json['usage_logs'] ?? json['usageLogs']),
      maintenanceLogs: _aml(
        json['maintenance_logs'] ?? json['maintenanceLogs'],
      ),
      documents: _aml(json['documents']),
      notes: (json['notes'] ?? '').toString(),
    );
  }
}

class SurveyLogModel {
  final String id;
  final String logCode;
  final String projectId;
  final String projectName;
  final String leadUserId;
  final String leadUserName;
  final String visitDate;
  final String siteLocation;
  final double? latitude;
  final double? longitude;
  final String objective;
  final int workflowStage;
  final double surveyCostBdt;
  final List<String> equipmentNames;
  final List<Map<String, dynamic>> evidenceFiles;
  final String fieldNotes;
  final String status;
  final String reviewRemarks;

  const SurveyLogModel({
    required this.id,
    this.logCode = '',
    required this.projectId,
    this.projectName = '',
    required this.leadUserId,
    this.leadUserName = '',
    this.visitDate = '',
    this.siteLocation = '',
    this.latitude,
    this.longitude,
    this.objective = '',
    this.workflowStage = 1,
    this.surveyCostBdt = 0.0,
    this.equipmentNames = const [],
    this.evidenceFiles = const [],
    this.fieldNotes = '',
    this.status = 'submitted',
    this.reviewRemarks = '',
  });

  factory SurveyLogModel.fromJson(Map<String, dynamic> json) {
    final rawEq = json['equipment_names'] ?? json['equipmentNames'];
    var eqList =
        rawEq is List
            ? rawEq.map((e) => e.toString()).where((s) => s.isNotEmpty).toList()
            : <String>[];
    if (eqList.isEmpty) {
      final eqSummary =
          (json['equipmentSummary'] ?? json['equipment_summary'] ?? '')
              .toString()
              .trim();
      if (eqSummary.isNotEmpty && eqSummary != '—') {
        eqList =
            eqSummary
                .split(',')
                .map((s) => s.trim())
                .where((s) => s.isNotEmpty)
                .toList();
      }
    }

    final rawStage = json['workflow_stage'] ?? json['workflowStage'];
    final derivedStage =
        rawStage != null
            ? _ai(rawStage, 1).clamp(1, 5)
            : ((_ad(json['progressPct'] ?? json['progress_pct'], 0) / 20.0)
                    .ceil())
                .clamp(1, 5);

    return SurveyLogModel(
      id: (json['id'] ?? '').toString(),
      logCode: (json['log_code'] ?? json['logCode'] ?? '').toString(),
      projectId: (json['project_id'] ?? json['projectId'] ?? '').toString(),
      projectName:
          (json['project_name'] ?? json['projectName'] ?? '').toString(),
      leadUserId: (json['lead_user_id'] ?? json['leadUserId'] ?? '').toString(),
      leadUserName:
          (json['lead_user_name'] ??
                  json['leadUserName'] ??
                  json['leadName'] ??
                  '')
              .toString(),
      visitDate: (json['visit_date'] ?? json['visitDate'] ?? '').toString(),
      siteLocation:
          (json['site_location'] ??
                  json['siteLocation'] ??
                  json['location'] ??
                  '')
              .toString(),
      latitude:
          json['latitude'] != null ? _ad(json['latitude']) : null,
      longitude:
          json['longitude'] != null ? _ad(json['longitude']) : null,
      objective: (json['objective'] ?? '').toString(),
      workflowStage: derivedStage,
      surveyCostBdt: _ad(
        json['survey_cost_bdt'] ??
            json['surveyCostBdt'] ??
            json['surveyCost'] ??
            json['survey_cost'],
      ),
      equipmentNames: eqList,
      evidenceFiles: _aml(json['evidence_files'] ?? json['evidenceFiles']),
      fieldNotes: (json['field_notes'] ?? json['fieldNotes'] ?? '').toString(),
      status: (json['status'] ?? 'submitted').toString(),
      reviewRemarks:
          (json['review_remarks'] ?? json['reviewRemarks'] ?? '').toString(),
    );
  }
}

class CrmWorkspaceModel {
  final List<Map<String, dynamic>> clients;
  final List<Map<String, dynamic>> contracts;
  final List<Map<String, dynamic>> invoices;
  final List<Map<String, dynamic>> payments;
  final List<Map<String, dynamic>> tenders;
  final List<Map<String, dynamic>> followups;
  final Map<String, dynamic> kpis;

  const CrmWorkspaceModel({
    this.clients = const [],
    this.contracts = const [],
    this.invoices = const [],
    this.payments = const [],
    this.tenders = const [],
    this.followups = const [],
    this.kpis = const {},
  });

  factory CrmWorkspaceModel.fromJson(Map<String, dynamic> json) {
    final data =
        json['data'] is Map<String, dynamic>
            ? json['data'] as Map<String, dynamic>
            : json;
    return CrmWorkspaceModel(
      clients: _aml(data['clients']),
      contracts: _aml(data['contracts']),
      invoices: _aml(data['invoices']),
      payments: _aml(data['payments']),
      tenders: _aml(data['tenders']),
      followups: _aml(data['followups']),
      kpis:
          data['kpis'] is Map
              ? (data['kpis'] as Map).map((k, v) => MapEntry(k.toString(), v))
              : const {},
    );
  }
}

class CentralApprovalItemModel {
  final String id;
  final String requestCode;
  final String moduleKey;
  final String title;
  final String requesterId;
  final String requesterName;
  final String department;
  final String projectName;
  final double amount;
  final String durationLabel;
  final String submittedAt;
  final String currentStage;
  final String priority;
  final String status;
  final String paymentStatus;
  final bool isEmergency;
  final List<String> evidenceUrls;
  final List<Map<String, dynamic>> approvalFlow;
  final List<Map<String, dynamic>> history;

  const CentralApprovalItemModel({
    required this.id,
    this.requestCode = '',
    required this.moduleKey,
    required this.title,
    this.requesterId = '',
    this.requesterName = '',
    this.department = '',
    this.projectName = '',
    this.amount = 0.0,
    this.durationLabel = '',
    this.submittedAt = '',
    this.currentStage = 'Stage 1',
    this.priority = 'Normal',
    this.status = 'pending',
    this.paymentStatus = 'unpaid',
    this.isEmergency = false,
    this.evidenceUrls = const [],
    this.approvalFlow = const [],
    this.history = const [],
  });

  factory CentralApprovalItemModel.fromJson(Map<String, dynamic> json) {
    final rawEvidence = json['evidence_urls'] ?? json['evidenceUrls'];
    final evList =
        rawEvidence is List
            ? rawEvidence
                .map((e) => e.toString())
                .where((s) => s.isNotEmpty)
                .toList()
            : const <String>[];

    return CentralApprovalItemModel(
      id: (json['id'] ?? '').toString(),
      requestCode:
          (json['request_code'] ?? json['requestCode'] ?? '').toString(),
      moduleKey:
          (json['module_key'] ?? json['moduleKey'] ?? json['module'] ?? 'expense')
              .toString(),
      title: (json['title'] ?? json['purpose'] ?? 'Approval Request').toString(),
      requesterId:
          (json['requester_id'] ?? json['requesterId'] ?? json['user_id'] ?? '')
              .toString(),
      requesterName:
          (json['requester_name'] ?? json['requesterName'] ?? '').toString(),
      department: (json['department'] ?? '').toString(),
      projectName:
          (json['project_name'] ?? json['projectName'] ?? '').toString(),
      amount: _ad(json['amount']),
      durationLabel:
          (json['duration_label'] ?? json['durationLabel'] ?? '').toString(),
      submittedAt:
          (json['submitted_at'] ?? json['created_at'] ?? '').toString(),
      currentStage:
          (json['current_stage'] ?? json['currentStage'] ?? 'Stage 1')
              .toString(),
      priority: (json['priority'] ?? 'Normal').toString(),
      status: (json['status'] ?? 'pending').toString(),
      paymentStatus:
          (json['payment_status'] ?? json['paymentStatus'] ?? 'unpaid')
              .toString(),
      isEmergency:
          json['is_emergency'] == true || json['isEmergency'] == true,
      evidenceUrls: evList,
      approvalFlow: _aml(json['approval_flow'] ?? json['approvalFlow']),
      history: _aml(json['history']),
    );
  }
}

class ApprovalRuleModel {
  final String id;
  final String moduleKey;
  final String ruleName;
  final double minAmount;
  final double? maxAmount;
  final bool allowEmergencyBypass;
  final bool isActive;

  const ApprovalRuleModel({
    required this.id,
    required this.moduleKey,
    required this.ruleName,
    this.minAmount = 0.0,
    this.maxAmount,
    this.allowEmergencyBypass = true,
    this.isActive = true,
  });

  factory ApprovalRuleModel.fromJson(Map<String, dynamic> json) {
    return ApprovalRuleModel(
      id: (json['id'] ?? '').toString(),
      moduleKey: (json['module_key'] ?? json['moduleKey'] ?? '').toString(),
      ruleName: (json['rule_name'] ?? json['ruleName'] ?? '').toString(),
      minAmount: _ad(json['min_amount'] ?? json['minAmount']),
      maxAmount:
          json['max_amount'] != null || json['maxAmount'] != null
              ? _ad(json['max_amount'] ?? json['maxAmount'])
              : null,
      allowEmergencyBypass:
          json['allow_emergency_bypass'] ?? json['allowEmergencyBypass'] ?? true,
      isActive: json['is_active'] ?? json['isActive'] ?? true,
    );
  }
}
