/// Dynamic models for Procurement, Communications Hub & Reports Hub
/// (`05-procurement-chat-notifications-reports` slides 5, 10, 15, 20).
library;

double _od(dynamic v, [double fallback = 0.0]) {
  if (v is num) return v.toDouble();
  return double.tryParse(v?.toString() ?? '') ?? fallback;
}

int _oi(dynamic v, [int fallback = 0]) {
  if (v is int) return v;
  if (v is num) return v.toInt();
  return int.tryParse(v?.toString() ?? '') ?? fallback;
}

List<Map<String, dynamic>> _oml(dynamic raw) {
  if (raw is List) {
    return raw
        .whereType<Map>()
        .map((e) => e.map((k, v) => MapEntry(k.toString(), v)))
        .toList();
  }
  return const [];
}

class ProcurementWorkspaceModel {
  final List<Map<String, dynamic>> items;
  final List<Map<String, dynamic>> suppliers;
  final List<Map<String, dynamic>> requests;
  final List<Map<String, dynamic>> orders;
  final List<Map<String, dynamic>> movements;
  final List<Map<String, dynamic>> myInventory;
  final List<Map<String, dynamic>> myRequests;
  final double stockValue;
  final int lowStockCount;
  final int issuedToProjectsCount;

  const ProcurementWorkspaceModel({
    this.items = const [],
    this.suppliers = const [],
    this.requests = const [],
    this.orders = const [],
    this.movements = const [],
    this.myInventory = const [],
    this.myRequests = const [],
    this.stockValue = 0.0,
    this.lowStockCount = 0,
    this.issuedToProjectsCount = 0,
  });

  factory ProcurementWorkspaceModel.fromJson(Map<String, dynamic> json) {
    final data =
        json['data'] is Map<String, dynamic>
            ? json['data'] as Map<String, dynamic>
            : json;
    final kpis =
        data['kpis'] is Map<String, dynamic>
            ? data['kpis'] as Map<String, dynamic>
            : data;
    return ProcurementWorkspaceModel(
      items: _oml(data['items']),
      suppliers: _oml(
        data['suppliers'] ?? data['suppliersSummary'] ?? data['suppliers_summary'],
      ),
      requests: _oml(
        data['requests'] ?? data['recentRequests'] ?? data['recent_requests'],
      ),
      orders: _oml(
        data['orders'] ?? data['recentOrders'] ?? data['recent_orders'],
      ),
      movements: _oml(
        data['movements'] ?? data['recentMovements'] ?? data['recent_movements'],
      ),
      myInventory: _oml(
        data['my_inventory'] ??
            data['myInventory'] ??
            data['issuedInventory'] ??
            data['issued_inventory'],
      ),
      myRequests: _oml(data['my_requests'] ?? data['myRequests']),
      stockValue: _od(
        kpis['stock_value'] ?? kpis['stockValue'] ?? kpis['totalStockValue'],
      ),
      lowStockCount: _oi(
        kpis['low_stock_count'] ??
            kpis['lowStockCount'] ??
            kpis['lowStockAlertsCount'],
      ),
      issuedToProjectsCount: _oi(
        kpis['issued_to_projects'] ??
            kpis['issuedToProjects'] ??
            kpis['issuedToProjectsQty'],
      ),
    );
  }
}

class CommunicationsHubModel {
  final List<Map<String, dynamic>> announcements;
  final List<Map<String, dynamic>> calendarEvents;
  final List<Map<String, dynamic>> reminders;
  final Map<String, dynamic> kpis;

  const CommunicationsHubModel({
    this.announcements = const [],
    this.calendarEvents = const [],
    this.reminders = const [],
    this.kpis = const {},
  });

  factory CommunicationsHubModel.fromJson(Map<String, dynamic> json) {
    final data =
        json['data'] is Map<String, dynamic>
            ? json['data'] as Map<String, dynamic>
            : json;
    return CommunicationsHubModel(
      announcements: _oml(data['announcements']),
      calendarEvents: _oml(data['calendar_events'] ?? data['calendarEvents']),
      reminders: _oml(data['reminders']),
      kpis:
          data['kpis'] is Map
              ? (data['kpis'] as Map).map((k, v) => MapEntry(k.toString(), v))
              : const {},
    );
  }
}

class ReportsHubModel {
  final int generatedReports;
  final int scheduledReports;
  final int exportJobs;
  final int documentRecords;
  final List<Map<String, dynamic>> schedules;
  final List<Map<String, dynamic>> documents;
  final List<Map<String, dynamic>> previewRows;

  const ReportsHubModel({
    this.generatedReports = 0,
    this.scheduledReports = 0,
    this.exportJobs = 0,
    this.documentRecords = 0,
    this.schedules = const [],
    this.documents = const [],
    this.previewRows = const [],
  });

  factory ReportsHubModel.fromJson(Map<String, dynamic> json) {
    final data =
        json['data'] is Map<String, dynamic>
            ? json['data'] as Map<String, dynamic>
            : json;
    final kpis =
        data['kpis'] is Map<String, dynamic>
            ? data['kpis'] as Map<String, dynamic>
            : data;
    final schedules = _oml(data['schedules']);
    final documents = _oml(data['documentRecords'] ?? data['documents']);
    final rawGen = kpis['generated_reports'] ?? kpis['generatedReports'];
    final rawSched = kpis['scheduled_reports'] ?? kpis['scheduledReports'];
    final rawDocs = kpis['document_records'] ?? kpis['documentRecords'];

    return ReportsHubModel(
      generatedReports: rawGen is num ? rawGen.toInt() : 0,
      scheduledReports:
          rawSched is num
              ? rawSched.toInt()
              : (rawSched is String && int.tryParse(rawSched) != null
                  ? int.parse(rawSched)
                  : schedules.length),
      exportJobs: _oi(kpis['export_jobs'] ?? kpis['exportJobs']),
      documentRecords:
          rawDocs is num
              ? rawDocs.toInt()
              : (rawDocs is String && int.tryParse(rawDocs) != null
                  ? int.parse(rawDocs)
                  : documents.length),
      schedules: schedules,
      documents: documents,
      previewRows: _oml(data['preview_rows'] ?? data['previewRows']),
    );
  }
}
