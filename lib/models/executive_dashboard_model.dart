/// Dynamic model for `GET /api/v1/erp/executive-dashboard`.
class ExecutiveDashboardModel {
  final int totalEmployees;
  final int presentToday;
  final int activeProjects;
  final int totalProjects;
  final double outstandingReceivables;
  final double monthlyExpenses;
  final int pendingApprovals;
  final double cashBankBalance;
  final Map<String, dynamic> dailySummary;
  final Map<String, int> attendanceSplit;
  final Map<String, int> alerts;
  final List<Map<String, dynamic>> revenueExpenseTrend;
  final bool isLoadedFromServer;

  const ExecutiveDashboardModel({
    this.totalEmployees = 0,
    this.presentToday = 0,
    this.activeProjects = 0,
    this.totalProjects = 0,
    this.outstandingReceivables = 0.0,
    this.monthlyExpenses = 0.0,
    this.pendingApprovals = 0,
    this.cashBankBalance = 0.0,
    this.dailySummary = const {},
    this.attendanceSplit = const {},
    this.alerts = const {},
    this.revenueExpenseTrend = const [],
    this.isLoadedFromServer = false,
  });

  factory ExecutiveDashboardModel.fromJson(Map<String, dynamic> json) {
    final data =
        json['data'] is Map<String, dynamic>
            ? json['data'] as Map<String, dynamic>
            : json;
    final kpis =
        data['kpis'] is Map<String, dynamic>
            ? data['kpis'] as Map<String, dynamic>
            : data;

    int asInt(dynamic v) {
      if (v is int) return v;
      if (v is num) return v.toInt();
      if (v is List) return v.length;
      return int.tryParse(v?.toString() ?? '') ?? 0;
    }

    double asDouble(dynamic v) {
      if (v is num) return v.toDouble();
      return double.tryParse(v?.toString() ?? '') ?? 0.0;
    }

    final rawSummary =
        data['daily_summary'] ?? data['dailySummary'] ?? data['morningSummary'];
    final summaryMap =
        rawSummary is Map
            ? rawSummary.map((k, v) => MapEntry(k.toString(), v))
            : <String, dynamic>{};

    final rawSplit = data['attendance_split'] ?? data['attendanceSplit'];
    final splitMap = <String, int>{};
    if (rawSplit is Map) {
      rawSplit.forEach((k, v) => splitMap[k.toString()] = asInt(v));
    }

    final rawAlerts = data['alerts'];
    final alertsMap = <String, int>{};
    if (rawAlerts is Map) {
      rawAlerts.forEach((k, v) => alertsMap[k.toString()] = asInt(v));
    } else {
      final overdueRaw = data['overdueInvoices'] ?? data['overdue_invoices'];
      alertsMap['overdueInvoices'] =
          overdueRaw is List ? overdueRaw.length : asInt(overdueRaw);
      final expiringRaw =
          data['expiringContracts'] ?? data['expiring_contracts'];
      alertsMap['expiringContracts'] =
          expiringRaw is List ? expiringRaw.length : asInt(expiringRaw);
      final lowStockRaw = data['lowStockAlerts'] ?? data['low_stock_alerts'];
      alertsMap['lowStockItems'] =
          lowStockRaw is List ? lowStockRaw.length : asInt(lowStockRaw);
      final eqSummary = data['equipmentSummary'] ?? data['equipment_summary'];
      if (eqSummary is List) {
        alertsMap['equipmentMaintenanceDue'] =
            eqSummary.whereType<Map>().where((item) {
              final nextDue =
                  (item['nextServiceDue'] ?? item['next_service_due'] ?? '')
                      .toString()
                      .trim();
              final status = (item['status'] ?? '').toString().toLowerCase();
              return nextDue.isNotEmpty || status == 'maintenance';
            }).length;
      }
      final vatSnap = data['vatSnapshot'] ?? data['vat_snapshot'];
      if (vatSnap is Map) {
        final netVat = asDouble(
          vatSnap['netVatPayable'] ?? vatSnap['net_vat_payable'],
        );
        alertsMap['vatDeadlines'] = netVat > 0 ? 1 : 0;
      }
    }

    if (summaryMap.isEmpty) {
      final pendingBreakdown =
          data['pendingBreakdown'] ?? data['pending_breakdown'];
      final vatSnap = data['vatSnapshot'] ?? data['vat_snapshot'];
      if (pendingBreakdown is Map || vatSnap is Map) {
        final totalPending = asInt(
          kpis['pending_approvals'] ??
              kpis['pendingApprovals'] ??
              data['totalPendingApprovals'] ??
              data['total_pending_approvals'],
        );
        final nextVat =
            vatSnap is Map
                ? (vatSnap['nextFilingDeadline'] ??
                    vatSnap['next_filing_deadline'])
                : null;
        summaryMap['headline'] =
            '$totalPending pending approval items across modules'
            '${nextVat != null ? ' • Next VAT deadline: $nextVat' : ''}';
        if (pendingBreakdown is Map) {
          summaryMap['pendingExpenses'] = asInt(pendingBreakdown['expenses']);
        }
        if (nextVat != null) {
          summaryMap['nextVatDeadline'] = nextVat.toString();
        }
      }
    }

    final rawTrend = data['revenue_expense_trend'] ?? data['revenueExpenseTrend'];
    final trendList =
        rawTrend is List
            ? rawTrend
                .whereType<Map>()
                .map((m) => m.map((k, v) => MapEntry(k.toString(), v)))
                .toList()
            : const <Map<String, dynamic>>[];

    return ExecutiveDashboardModel(
      totalEmployees: asInt(
        kpis['total_employees'] ?? kpis['totalEmployees'],
      ),
      presentToday: asInt(kpis['present_today'] ?? kpis['presentToday']),
      activeProjects: asInt(kpis['active_projects'] ?? kpis['activeProjects']),
      totalProjects: asInt(kpis['total_projects'] ?? kpis['totalProjects']),
      outstandingReceivables: asDouble(
        kpis['outstanding_receivables'] ??
            kpis['outstandingReceivables'] ??
            data['totalReceivables'] ??
            data['total_receivables'],
      ),
      monthlyExpenses: asDouble(
        kpis['monthly_expenses'] ?? kpis['monthlyExpenses'],
      ),
      pendingApprovals: asInt(
        kpis['pending_approvals'] ??
            kpis['pendingApprovals'] ??
            data['totalPendingApprovals'] ??
            data['total_pending_approvals'],
      ),
      cashBankBalance: asDouble(
        kpis['cash_bank_balance'] ??
            kpis['cashBankBalance'] ??
            kpis['cash_balance'],
      ),
      dailySummary: summaryMap,
      attendanceSplit: splitMap,
      alerts: alertsMap,
      revenueExpenseTrend: trendList,
      isLoadedFromServer: true,
    );
  }
}
