/// Dynamic models for Finance & Accounts (`04-finance` F9, F16, F23, F29):
/// Office Expenses Analytics, VAT/Tax/Audit, Banking, and Monthly Financial Summary.
library;

double _fd(dynamic v, [double fallback = 0.0]) {
  if (v is num) return v.toDouble();
  return double.tryParse(v?.toString() ?? '') ?? fallback;
}

int _fi(dynamic v, [int fallback = 0]) {
  if (v is int) return v;
  if (v is num) return v.toInt();
  return int.tryParse(v?.toString() ?? '') ?? fallback;
}

List<Map<String, dynamic>> _fml(dynamic raw) {
  if (raw is List) {
    return raw
        .whereType<Map>()
        .map((e) => e.map((k, v) => MapEntry(k.toString(), v)))
        .toList();
  }
  return const [];
}

Map<String, double> _fmd(dynamic raw) {
  final out = <String, double>{};
  if (raw is Map) {
    raw.forEach((k, v) => out[k.toString()] = _fd(v));
  }
  return out;
}

class ExpenseAnalyticsModel {
  final double totalExpenses;
  final double officeOverhead;
  final double projectExpenses;
  final double totalInputVat;
  final int transactionsCount;
  final int pendingCount;
  final int approvedUnpaidCount;
  final int paidCount;
  final Map<String, double> byCategory;
  final List<Map<String, dynamic>> topDepartments;
  final List<Map<String, dynamic>> topProjects;
  final List<Map<String, dynamic>> topEmployees;
  final List<Map<String, dynamic>> budgets;

  const ExpenseAnalyticsModel({
    this.totalExpenses = 0.0,
    this.officeOverhead = 0.0,
    this.projectExpenses = 0.0,
    this.totalInputVat = 0.0,
    this.transactionsCount = 0,
    this.pendingCount = 0,
    this.approvedUnpaidCount = 0,
    this.paidCount = 0,
    this.byCategory = const {},
    this.topDepartments = const [],
    this.topProjects = const [],
    this.topEmployees = const [],
    this.budgets = const [],
  });

  factory ExpenseAnalyticsModel.fromJson(
    Map<String, dynamic> json, {
    List<Map<String, dynamic>> budgets = const [],
  }) {
    final data =
        json['data'] is Map<String, dynamic>
            ? json['data'] as Map<String, dynamic>
            : json;
    final kpis =
        data['kpis'] is Map<String, dynamic>
            ? data['kpis'] as Map<String, dynamic>
            : data;
    final rawByCat = data['by_category'] ?? data['byCategory'];
    var byCategory = _fmd(rawByCat);
    if (byCategory.isEmpty) {
      final breakdownList =
          _fml(data['categoryBreakdown'] ?? data['category_breakdown']);
      for (final row in breakdownList) {
        final name =
            (row['categoryName'] ?? row['category_name'] ?? row['name'] ?? '')
                .toString();
        if (name.isNotEmpty) {
          byCategory[name] = _fd(row['amount'] ?? row['total']);
        }
      }
    }
    final budgetFallback = _fml(data['budgetVsActual'] ?? data['budget_vs_actual']);
    return ExpenseAnalyticsModel(
      totalExpenses: _fd(kpis['total_expenses'] ?? kpis['totalExpenses']),
      officeOverhead: _fd(kpis['office_overhead'] ?? kpis['officeOverhead']),
      projectExpenses: _fd(kpis['project_expenses'] ?? kpis['projectExpenses']),
      totalInputVat: _fd(
        kpis['total_input_vat'] ?? kpis['totalInputVat'] ?? kpis['totalVat'],
      ),
      transactionsCount: _fi(
        kpis['transactions_count'] ?? kpis['transactionsCount'],
      ),
      pendingCount: _fi(
        kpis['pending_count'] ??
            kpis['pendingCount'] ??
            kpis['pendingApprovalCount'],
      ),
      approvedUnpaidCount: _fi(
        kpis['approved_unpaid_count'] ?? kpis['approvedUnpaidCount'],
      ),
      paidCount: _fi(kpis['paid_count'] ?? kpis['paidCount']),
      byCategory: byCategory,
      topDepartments: _fml(
        data['top_departments'] ??
            data['topDepartments'] ??
            data['byDepartment'] ??
            data['by_department'],
      ),
      topProjects: _fml(data['top_projects'] ?? data['topProjects']),
      topEmployees: _fml(data['top_employees'] ?? data['topEmployees']),
      budgets: budgets.isNotEmpty ? budgets : budgetFallback,
    );
  }
}

class TaxComplianceWorkspaceModel {
  final double outputVatPayable;
  final double inputVatCredit;
  final double vdsDeductedByClients;
  final double incomeTaxYtd;
  final double withholdingTdsVdsYtd;
  final double compliancePct;
  final int openAuditItems;
  final List<Map<String, dynamic>> calendarItems;
  final List<Map<String, dynamic>> transactions;
  final List<Map<String, dynamic>> auditDocuments;
  final Map<String, dynamic> settings;

  const TaxComplianceWorkspaceModel({
    this.outputVatPayable = 0.0,
    this.inputVatCredit = 0.0,
    this.vdsDeductedByClients = 0.0,
    this.incomeTaxYtd = 0.0,
    this.withholdingTdsVdsYtd = 0.0,
    this.compliancePct = 0.0,
    this.openAuditItems = 0,
    this.calendarItems = const [],
    this.transactions = const [],
    this.auditDocuments = const [],
    this.settings = const {},
  });

  /// Canonical NBR Net VAT Payable formula (SRS 3.2).
  double get netVatPayable =>
      outputVatPayable - inputVatCredit - vdsDeductedByClients;

  factory TaxComplianceWorkspaceModel.fromJson(Map<String, dynamic> json) {
    final data =
        json['data'] is Map<String, dynamic>
            ? json['data'] as Map<String, dynamic>
            : json;
    final kpis =
        data['kpis'] is Map<String, dynamic>
            ? data['kpis'] as Map<String, dynamic>
            : data;
    return TaxComplianceWorkspaceModel(
      outputVatPayable: _fd(
        kpis['output_vat_payable'] ??
            kpis['outputVatPayable'] ??
            kpis['vatPayableMonth'],
      ),
      inputVatCredit: _fd(
        kpis['input_vat_credit'] ??
            kpis['inputVatCredit'] ??
            kpis['vatReceivableInput'],
      ),
      vdsDeductedByClients: _fd(
        kpis['vds_deducted_by_clients'] ?? kpis['vdsDeductedByClients'],
      ),
      incomeTaxYtd: _fd(kpis['income_tax_ytd'] ?? kpis['incomeTaxYtd']),
      withholdingTdsVdsYtd: _fd(
        kpis['withholding_tds_vds_ytd'] ??
            kpis['withholdingTdsVdsYtd'] ??
            kpis['withholdingTaxYtd'],
      ),
      compliancePct: _fd(
        kpis['compliance_pct'] ??
            kpis['compliancePct'] ??
            kpis['taxCompliancePct'],
      ),
      openAuditItems: _fi(kpis['open_audit_items'] ?? kpis['openAuditItems']),
      calendarItems: _fml(data['calendar'] ?? data['calendar_items']),
      transactions: _fml(
        data['transactions'] ??
            data['monthlyVatSummary'] ??
            data['projectVatSummary'],
      ),
      auditDocuments: _fml(data['audit_documents'] ?? data['auditDocuments']),
      settings:
          data['settings'] is Map
              ? (data['settings'] as Map).map(
                (k, v) => MapEntry(k.toString(), v),
              )
              : const {},
    );
  }
}

class BankingWorkspaceModel {
  final List<Map<String, dynamic>> accounts;
  final List<Map<String, dynamic>> transactions;
  final List<Map<String, dynamic>> paymentSchedules;
  final List<Map<String, dynamic>> reconciliationSuggestions;
  final List<Map<String, dynamic>> myPayments;
  final Map<String, dynamic> myBankDetails;
  final double totalBalance;
  final double inflowMtd;
  final double outflowMtd;
  final double pendingPayments;
  final double reconciledPct;

  const BankingWorkspaceModel({
    this.accounts = const [],
    this.transactions = const [],
    this.paymentSchedules = const [],
    this.reconciliationSuggestions = const [],
    this.myPayments = const [],
    this.myBankDetails = const {},
    this.totalBalance = 0.0,
    this.inflowMtd = 0.0,
    this.outflowMtd = 0.0,
    this.pendingPayments = 0.0,
    this.reconciledPct = 0.0,
  });

  factory BankingWorkspaceModel.fromJson(Map<String, dynamic> json) {
    final data =
        json['data'] is Map<String, dynamic>
            ? json['data'] as Map<String, dynamic>
            : json;
    final kpis =
        data['kpis'] is Map<String, dynamic>
            ? data['kpis'] as Map<String, dynamic>
            : data;
    return BankingWorkspaceModel(
      accounts: _fml(data['accounts']),
      transactions: _fml(
        data['transactions'] ??
            data['recentTransactions'] ??
            data['recent_transactions'],
      ),
      paymentSchedules: _fml(
        data['payment_schedules'] ??
            data['paymentSchedules'] ??
            data['upcomingSchedules'] ??
            data['upcoming_schedules'],
      ),
      reconciliationSuggestions: _fml(
        data['reconciliation_suggestions'] ?? data['reconciliationSuggestions'],
      ),
      myPayments: _fml(
        data['my_payments'] ??
            data['myPayments'] ??
            data['paymentRequests'] ??
            data['payment_requests'] ??
            data['requests'],
      ),
      myBankDetails:
          (data['bank_details'] ?? data['bankDetails']) is Map
              ? ((data['bank_details'] ?? data['bankDetails']) as Map).map(
                (k, v) => MapEntry(k.toString(), v),
              )
              : const {},
      totalBalance: _fd(
        kpis['total_balance'] ?? kpis['totalBalance'] ?? kpis['totalBankBalance'],
      ),
      inflowMtd: _fd(
        kpis['inflow_mtd'] ?? kpis['inflowMtd'] ?? kpis['monthlyInflow'],
      ),
      outflowMtd: _fd(
        kpis['outflow_mtd'] ?? kpis['outflowMtd'] ?? kpis['monthlyOutflow'],
      ),
      pendingPayments: _fd(
        kpis['pending_payments'] ??
            kpis['pendingPayments'] ??
            kpis['pendingPaymentsTotal'],
      ),
      reconciledPct: _fd(kpis['reconciled_pct'] ?? kpis['reconciledPct']),
    );
  }
}

class MonthlyFinancialSummaryModel {
  final String period;
  final String periodStatus;
  final double grossPayroll;
  final double netPayroll;
  final double totalExpenses;
  final double advancesOutstanding;
  final double invoiceValue;
  final double cashReceipts;
  final double outstandingReceivables;
  final double monthlyDepreciation;
  final double annualDepreciation;
  final int completedReports;
  final Map<String, double> expenseBreakdown;
  final Map<String, double> depreciationByCategory;
  final double myProjectCostYtd;
  final double myExpenses;
  final double myAdvances;
  final double myReimbursements;

  const MonthlyFinancialSummaryModel({
    this.period = '',
    this.periodStatus = 'open',
    this.grossPayroll = 0.0,
    this.netPayroll = 0.0,
    this.totalExpenses = 0.0,
    this.advancesOutstanding = 0.0,
    this.invoiceValue = 0.0,
    this.cashReceipts = 0.0,
    this.outstandingReceivables = 0.0,
    this.monthlyDepreciation = 0.0,
    this.annualDepreciation = 0.0,
    this.completedReports = 0,
    this.expenseBreakdown = const {},
    this.depreciationByCategory = const {},
    this.myProjectCostYtd = 0.0,
    this.myExpenses = 0.0,
    this.myAdvances = 0.0,
    this.myReimbursements = 0.0,
  });

  factory MonthlyFinancialSummaryModel.fromJson(Map<String, dynamic> json) {
    final data =
        json['data'] is Map<String, dynamic>
            ? json['data'] as Map<String, dynamic>
            : json;
    final kpis =
        data['kpis'] is Map<String, dynamic>
            ? data['kpis'] as Map<String, dynamic>
            : data;
    final periodLock = data['periodLock'] ?? data['period_lock'];
    final periodStatus =
        periodLock is Map && periodLock['status'] != null
            ? periodLock['status'].toString()
            : (data['period_status'] ?? data['periodStatus'] ?? 'open')
                .toString();
    final annualDep = _fd(
      kpis['annual_depreciation'] ?? kpis['annualDepreciation'],
    );
    final rawMonthlyDep =
        kpis['monthly_depreciation'] ?? kpis['monthlyDepreciation'];
    final monthlyDep =
        rawMonthlyDep != null ? _fd(rawMonthlyDep) : annualDep / 12.0;

    return MonthlyFinancialSummaryModel(
      period: (data['period'] ?? '').toString(),
      periodStatus: periodStatus,
      grossPayroll: _fd(kpis['gross_payroll'] ?? kpis['grossPayroll']),
      netPayroll: _fd(kpis['net_payroll'] ?? kpis['netPayroll']),
      totalExpenses: _fd(kpis['total_expenses'] ?? kpis['totalExpenses']),
      advancesOutstanding: _fd(
        kpis['advances_outstanding'] ?? kpis['advancesOutstanding'],
      ),
      invoiceValue: _fd(kpis['invoice_value'] ?? kpis['invoiceValue']),
      cashReceipts: _fd(
        kpis['cash_receipts'] ?? kpis['cashReceipts'] ?? kpis['invoiceReceipts'],
      ),
      outstandingReceivables: _fd(
        kpis['outstanding_receivables'] ?? kpis['outstandingReceivables'],
      ),
      monthlyDepreciation: monthlyDep,
      annualDepreciation: annualDep,
      completedReports: _fi(
        kpis['completed_reports'] ??
            kpis['completedReports'] ??
            kpis['completedTaskReports'],
      ),
      expenseBreakdown: _fmd(
        data['expense_breakdown'] ?? data['expenseBreakdown'],
      ),
      depreciationByCategory: _fmd(
        data['depreciation_by_category'] ?? data['depreciationByCategory'],
      ),
      myProjectCostYtd: _fd(
        kpis['my_project_cost_ytd'] ?? kpis['myProjectCostYtd'],
      ),
      myExpenses: _fd(
        kpis['my_expenses'] ?? kpis['myExpenses'] ?? kpis['myExpensesMonth'],
      ),
      myAdvances: _fd(
        kpis['my_advances'] ??
            kpis['myAdvances'] ??
            kpis['myAdvancesOutstanding'],
      ),
      myReimbursements: _fd(
        kpis['my_reimbursements'] ??
            kpis['myReimbursements'] ??
            kpis['myReimbursementsPending'],
      ),
    );
  }
}
