/// Dynamic models for Project Tracking & Documentation (`02-project` P7–P38)
/// and VAT-Safe Project Expenditure & Profitability (`02-project` P40–P43).
library;

double _d(dynamic v, [double fallback = 0.0]) {
  if (v is num) return v.toDouble();
  return double.tryParse(v?.toString() ?? '') ?? fallback;
}

int _i(dynamic v, [int fallback = 0]) {
  if (v is int) return v;
  if (v is num) return v.toInt();
  return int.tryParse(v?.toString() ?? '') ?? fallback;
}

List<Map<String, dynamic>> _mapList(dynamic raw) {
  if (raw is List) {
    return raw
        .whereType<Map>()
        .map((e) => e.map((k, v) => MapEntry(k.toString(), v)))
        .toList();
  }
  return const [];
}

class ProjectDocumentModel {
  final String id;
  final String projectId;
  final String folderCategory;
  final String? checklistKey;
  final String documentName;
  final int versionNumber;
  final String versionLabel;
  final String fileUrl;
  final int fileSizeBytes;
  final String mimeType;
  final String status;
  final String uploadedByName;
  final String uploadedAt;
  final String? reviewNote;

  const ProjectDocumentModel({
    required this.id,
    required this.projectId,
    required this.folderCategory,
    this.checklistKey,
    required this.documentName,
    this.versionNumber = 1,
    this.versionLabel = 'v1.0',
    this.fileUrl = '',
    this.fileSizeBytes = 0,
    this.mimeType = '',
    this.status = 'submitted',
    this.uploadedByName = '',
    this.uploadedAt = '',
    this.reviewNote,
  });

  factory ProjectDocumentModel.fromJson(Map<String, dynamic> json) {
    final ver = _i(json['version_number'] ?? json['versionNumber'], 1);
    return ProjectDocumentModel(
      id: (json['id'] ?? '').toString(),
      projectId: (json['project_id'] ?? json['projectId'] ?? '').toString(),
      folderCategory:
          (json['folder_category'] ??
                  json['folderCategory'] ??
                  json['category'] ??
                  'Supporting Docs')
              .toString(),
      checklistKey: (json['checklist_key'] ?? json['checklistKey'])?.toString(),
      documentName:
          (json['document_name'] ?? json['documentName'] ?? json['name'] ?? '')
              .toString(),
      versionNumber: ver,
      versionLabel:
          (json['version_label'] ?? json['versionLabel'] ?? 'v$ver.0')
              .toString(),
      fileUrl: (json['file_url'] ?? json['fileUrl'] ?? '').toString(),
      fileSizeBytes: _i(json['file_size_bytes'] ?? json['fileSizeBytes']),
      mimeType: (json['mime_type'] ?? json['mimeType'] ?? '').toString(),
      status: (json['status'] ?? 'submitted').toString(),
      uploadedByName:
          (json['uploaded_by_name'] ?? json['uploadedByName'] ?? '').toString(),
      uploadedAt:
          (json['created_at'] ?? json['uploaded_at'] ?? json['uploadedAt'] ?? '')
              .toString(),
      reviewNote: (json['review_note'] ?? json['reviewNote'])?.toString(),
    );
  }
}

class ProjectMilestoneModel {
  final String id;
  final String projectId;
  final String milestoneCode;
  final String title;
  final String workstream;
  final String startDate;
  final String dueDate;
  final String? completedDate;
  final int progressPct;
  final String status;
  final String? blockerNote;

  const ProjectMilestoneModel({
    required this.id,
    required this.projectId,
    this.milestoneCode = '',
    required this.title,
    this.workstream = '',
    this.startDate = '',
    this.dueDate = '',
    this.completedDate,
    this.progressPct = 0,
    this.status = 'upcoming',
    this.blockerNote,
  });

  factory ProjectMilestoneModel.fromJson(Map<String, dynamic> json) {
    return ProjectMilestoneModel(
      id: (json['id'] ?? '').toString(),
      projectId: (json['project_id'] ?? json['projectId'] ?? '').toString(),
      milestoneCode:
          (json['milestone_code'] ?? json['milestoneCode'] ?? '').toString(),
      title: (json['title'] ?? '').toString(),
      workstream: (json['workstream'] ?? '').toString(),
      startDate: (json['start_date'] ?? json['startDate'] ?? '').toString(),
      dueDate: (json['due_date'] ?? json['dueDate'] ?? '').toString(),
      completedDate:
          (json['completed_date'] ?? json['completedDate'])?.toString(),
      progressPct: _i(json['progress_pct'] ?? json['progressPct']).clamp(0, 100),
      status: (json['status'] ?? 'upcoming').toString(),
      blockerNote: (json['blocker_note'] ?? json['blockerNote'])?.toString(),
    );
  }
}

class ProjectDeliverableModel {
  final String id;
  final String projectId;
  final String? milestoneId;
  final String deliverableCode;
  final String title;
  final String deliverableType;
  final String plannedDate;
  final String? submittedDate;
  final String submittedByName;
  final String internalStatus;
  final String clientApprovalStatus;
  final String? clientFeedback;
  final List<String> packageItems;
  final String? fileUrl;

  const ProjectDeliverableModel({
    required this.id,
    required this.projectId,
    this.milestoneId,
    this.deliverableCode = '',
    required this.title,
    this.deliverableType = 'Report',
    this.plannedDate = '',
    this.submittedDate,
    this.submittedByName = '',
    this.internalStatus = 'pending',
    this.clientApprovalStatus = 'pending',
    this.clientFeedback,
    this.packageItems = const [],
    this.fileUrl,
  });

  factory ProjectDeliverableModel.fromJson(Map<String, dynamic> json) {
    final rawPkg = json['package_items'] ?? json['packageItems'];
    final pkgList =
        rawPkg is List
            ? rawPkg.map((e) => e.toString()).where((s) => s.isNotEmpty).toList()
            : const <String>[];

    return ProjectDeliverableModel(
      id: (json['id'] ?? '').toString(),
      projectId: (json['project_id'] ?? json['projectId'] ?? '').toString(),
      milestoneId: (json['milestone_id'] ?? json['milestoneId'])?.toString(),
      deliverableCode:
          (json['deliverable_code'] ?? json['deliverableCode'] ?? '').toString(),
      title: (json['title'] ?? '').toString(),
      deliverableType:
          (json['deliverable_type'] ?? json['deliverableType'] ?? 'Report')
              .toString(),
      plannedDate:
          (json['planned_date'] ?? json['plannedDate'] ?? '').toString(),
      submittedDate:
          (json['submitted_date'] ?? json['submittedDate'])?.toString(),
      submittedByName:
          (json['submitted_by_name'] ?? json['submittedByName'] ?? '').toString(),
      internalStatus:
          (json['internal_status'] ?? json['internalStatus'] ?? 'pending')
              .toString(),
      clientApprovalStatus:
          (json['client_approval_status'] ??
                  json['clientApprovalStatus'] ??
                  'pending')
              .toString(),
      clientFeedback:
          (json['client_feedback'] ?? json['clientFeedback'])?.toString(),
      packageItems: pkgList,
      fileUrl: (json['file_url'] ?? json['fileUrl'])?.toString(),
    );
  }
}

class ProjectRiskModel {
  final String id;
  final String projectId;
  final String area;
  final String causeDescription;
  final String severity;
  final String mitigationPlan;
  final String mitigationStatus;
  final String ownerName;

  const ProjectRiskModel({
    required this.id,
    required this.projectId,
    required this.area,
    required this.causeDescription,
    this.severity = 'medium',
    this.mitigationPlan = '',
    this.mitigationStatus = 'open',
    this.ownerName = '',
  });

  factory ProjectRiskModel.fromJson(Map<String, dynamic> json) {
    return ProjectRiskModel(
      id: (json['id'] ?? '').toString(),
      projectId: (json['project_id'] ?? json['projectId'] ?? '').toString(),
      area: (json['area'] ?? 'General').toString(),
      causeDescription:
          (json['cause_description'] ?? json['causeDescription'] ?? '')
              .toString(),
      severity: (json['severity'] ?? 'medium').toString(),
      mitigationPlan:
          (json['mitigation_plan'] ?? json['mitigationPlan'] ?? '').toString(),
      mitigationStatus:
          (json['mitigation_status'] ?? json['mitigationStatus'] ?? 'open')
              .toString(),
      ownerName: (json['owner_name'] ?? json['ownerName'] ?? '').toString(),
    );
  }
}

class ProjectTrackingBundle {
  final List<ProjectDocumentModel> documents;
  final List<ProjectMilestoneModel> milestones;
  final List<ProjectDeliverableModel> deliverables;
  final List<ProjectRiskModel> risks;
  final Map<String, double> costHeads;
  final Map<String, dynamic> summary;

  const ProjectTrackingBundle({
    this.documents = const [],
    this.milestones = const [],
    this.deliverables = const [],
    this.risks = const [],
    this.costHeads = const {},
    this.summary = const {},
  });

  factory ProjectTrackingBundle.fromJson(Map<String, dynamic> json) {
    final data =
        json['data'] is Map<String, dynamic>
            ? json['data'] as Map<String, dynamic>
            : json;
    final headsRaw = data['cost_heads'] ?? data['costHeads'];
    final heads = <String, double>{};
    if (headsRaw is Map) {
      headsRaw.forEach((k, v) => heads[k.toString()] = _d(v));
    }
    return ProjectTrackingBundle(
      documents: _mapList(data['documents'])
          .map(ProjectDocumentModel.fromJson)
          .toList(),
      milestones: _mapList(data['milestones'])
          .map(ProjectMilestoneModel.fromJson)
          .toList(),
      deliverables: _mapList(data['deliverables'])
          .map(ProjectDeliverableModel.fromJson)
          .toList(),
      risks: _mapList(data['risks']).map(ProjectRiskModel.fromJson).toList(),
      costHeads: heads,
      summary:
          data['summary'] is Map
              ? (data['summary'] as Map).map(
                (k, v) => MapEntry(k.toString(), v),
              )
              : const {},
    );
  }
}

class ProjectProfitabilityModel {
  final String projectId;
  final String projectName;
  final String projectCode;
  final double contractValue;
  final double variations;
  final double outputVat;
  final double invoicedRevenue;
  final double collectedCash;
  final double directExpenses;
  final double allocatedSalaryCost;
  final double settledAdvanceExpenses;
  final double equipmentUsageCost;
  final Map<String, double> costHeads;
  final List<Map<String, dynamic>> ledger;

  const ProjectProfitabilityModel({
    this.projectId = '',
    this.projectName = '',
    this.projectCode = '',
    this.contractValue = 0.0,
    this.variations = 0.0,
    this.outputVat = 0.0,
    this.invoicedRevenue = 0.0,
    this.collectedCash = 0.0,
    this.directExpenses = 0.0,
    this.allocatedSalaryCost = 0.0,
    this.settledAdvanceExpenses = 0.0,
    this.equipmentUsageCost = 0.0,
    this.costHeads = const {},
    this.ledger = const [],
  });

  /// Canonical VAT-safe net revenue (SRS 3.2): never treats output VAT as profit.
  double get recognizedNetRevenue => contractValue + variations - outputVat;

  double get totalProjectCost =>
      directExpenses +
      allocatedSalaryCost +
      settledAdvanceExpenses +
      equipmentUsageCost;

  double get grossContribution => recognizedNetRevenue - totalProjectCost;

  double get grossMarginPct =>
      recognizedNetRevenue > 0
          ? (grossContribution / recognizedNetRevenue) * 100.0
          : 0.0;

  double get collectionGap =>
      (invoicedRevenue - collectedCash).clamp(0.0, double.infinity);

  factory ProjectProfitabilityModel.fromJson(Map<String, dynamic> json) {
    final data =
        json['data'] is Map<String, dynamic>
            ? json['data'] as Map<String, dynamic>
            : json;
    final headsRaw = data['cost_heads'] ?? data['costHeads'] ?? data['categories'];
    final heads = <String, double>{};
    if (headsRaw is Map) {
      headsRaw.forEach((k, v) => heads[k.toString()] = _d(v));
    }
    final ledger = _mapList(data['ledger'] ?? data['transactions']);

    final rawProjects = data['projects'];
    if (rawProjects is List && rawProjects.isNotEmpty) {
      final prjs = _mapList(rawProjects);
      double contract = 0, vars = 0, vat = 0, inv = 0, cash = 0;
      double direct = 0, sal = 0, adv = 0, eq = 0;
      for (final p in prjs) {
        contract += _d(p['contract_value'] ?? p['contractValue']);
        vars += _d(p['variations']);
        vat += _d(
          p['output_vat'] ??
              p['outputVat'] ??
              p['vatExcludedFromContract'] ??
              p['vat_excluded_from_contract'],
        );
        inv += _d(p['invoiced_revenue'] ?? p['invoicedRevenue']);
        cash += _d(p['collected_cash'] ?? p['collectedCash']);
        direct += _d(p['direct_expenses'] ?? p['directExpenses']);
        sal += _d(
          p['allocated_salary_cost'] ??
              p['allocatedSalaryCost'] ??
              p['allocatedSalaries'] ??
              p['allocated_salaries'],
        );
        adv += _d(
          p['settled_advance_expenses'] ??
              p['settledAdvanceExpenses'] ??
              p['settledAdvances'] ??
              p['settled_advances'],
        );
        eq += _d(
          p['equipment_usage_cost'] ??
              p['equipmentUsageCost'] ??
              p['equipmentCost'] ??
              p['equipment_cost'],
        );
      }
      final single = prjs.length == 1 ? prjs.first : null;
      return ProjectProfitabilityModel(
        projectId:
            single != null
                ? (single['project_id'] ?? single['projectId'] ?? single['id'] ?? '')
                    .toString()
                : '',
        projectName:
            single != null
                ? (single['project_name'] ??
                        single['projectName'] ??
                        single['name'] ??
                        'Project')
                    .toString()
                : 'All Projects (${prjs.length})',
        projectCode:
            single != null
                ? (single['project_code'] ?? single['projectCode'] ?? '')
                    .toString()
                : '',
        contractValue: contract,
        variations: vars,
        outputVat: vat,
        invoicedRevenue: inv,
        collectedCash: cash,
        directExpenses: direct,
        allocatedSalaryCost: sal,
        settledAdvanceExpenses: adv,
        equipmentUsageCost: eq,
        costHeads:
            heads.isNotEmpty
                ? heads
                : {
                  'Direct Expenses': direct,
                  'Allocated Salaries': sal,
                  'Settled Advances': adv,
                  'Equipment Usage': eq,
                },
        ledger: ledger,
      );
    }

    return ProjectProfitabilityModel(
      projectId: (data['project_id'] ?? data['projectId'] ?? '').toString(),
      projectName:
          (data['project_name'] ?? data['projectName'] ?? 'All Projects')
              .toString(),
      projectCode:
          (data['project_code'] ?? data['projectCode'] ?? '').toString(),
      contractValue: _d(data['contract_value'] ?? data['contractValue']),
      variations: _d(data['variations']),
      outputVat: _d(
        data['output_vat'] ??
            data['outputVat'] ??
            data['vatExcludedFromContract'] ??
            data['vat_excluded_from_contract'],
      ),
      invoicedRevenue: _d(data['invoiced_revenue'] ?? data['invoicedRevenue']),
      collectedCash: _d(data['collected_cash'] ?? data['collectedCash']),
      directExpenses: _d(data['direct_expenses'] ?? data['directExpenses']),
      allocatedSalaryCost: _d(
        data['allocated_salary_cost'] ??
            data['allocatedSalaryCost'] ??
            data['allocatedSalaries'] ??
            data['allocated_salaries'],
      ),
      settledAdvanceExpenses: _d(
        data['settled_advance_expenses'] ??
            data['settledAdvanceExpenses'] ??
            data['settledAdvances'] ??
            data['settled_advances'],
      ),
      equipmentUsageCost: _d(
        data['equipment_usage_cost'] ??
            data['equipmentUsageCost'] ??
            data['equipmentCost'] ??
            data['equipment_cost'],
      ),
      costHeads: heads,
      ledger: ledger,
    );
  }
}
