import 'package:test/test.dart';
import 'package:expense_tracking_prd/core/utils/checkout_summary_validator.dart';
import 'package:expense_tracking_prd/models/admin_erp_models.dart';
import 'package:expense_tracking_prd/models/company_config_model.dart';
import 'package:expense_tracking_prd/models/department_model.dart';
import 'package:expense_tracking_prd/models/executive_dashboard_model.dart';
import 'package:expense_tracking_prd/models/finance_erp_models.dart';
import 'package:expense_tracking_prd/models/hr_workflow_models.dart';
import 'package:expense_tracking_prd/models/operations_erp_models.dart';
import 'package:expense_tracking_prd/models/project_tracking_models.dart';
import 'package:expense_tracking_prd/models/user_model.dart';
import 'package:expense_tracking_prd/models/user_role.dart';

void main() {
  group('Coolify Backend Contract — CompanyConfigModel', () {
    test('parses exact GET /erp/company-settings payload and normalizes whole-percent rate', () {
      final cfg = CompanyConfigModel.fromJson({
        'id': 'cfg-1',
        'companyName': 'Geospatial Works Ltd.',
        'baseCurrency': 'BDT',
        'dailyFoodAllowance': 900,
        'defaultOfficeBenefitRate': 30,
        'targetProfitMargin': 25,
        'standardVatRate': 15,
        'standardTdsRate': 5,
        'vatReturnDay': 15,
        'lockedPeriod': '2026-10',
      });

      expect(cfg.companyName, 'Geospatial Works Ltd.');
      expect(cfg.currencyCode, 'BDT');
      expect(cfg.currencySymbol, '৳');
      expect(cfg.dailyFoodAllowance, 900.0);
      expect(cfg.defaultOfficeBenefitRate, closeTo(0.30, 0.0001));
      expect(cfg.vatFilingReminderDay, 15);
      expect(cfg.lockedPeriods, contains('2026-10'));
      expect(cfg.isPeriodLocked('2026-10'), isTrue);
      expect(cfg.isPeriodLocked('2026-11'), isFalse);
      expect(cfg.isLoadedFromServer, isTrue);
      expect(cfg.vatRates, contains(15.0));
    });

    test('preserves decimal defaultOfficeBenefitRate (0.25) without dividing twice', () {
      final cfg = CompanyConfigModel.fromJson({
        'baseCurrency': 'USD',
        'defaultOfficeBenefitRate': 0.25,
        'lockedPeriods': ['2026-08', '2026-09'],
      });
      expect(cfg.currencySymbol, '\$');
      expect(cfg.defaultOfficeBenefitRate, closeTo(0.25, 0.0001));
      expect(cfg.lockedPeriods, ['2026-08', '2026-09']);
    });
  });

  group('Coolify Backend Contract — ExecutiveDashboardModel', () {
    test('parses exact GET /erp/executive-dashboard payload and derives alerts/summary', () {
      final dash = ExecutiveDashboardModel.fromJson({
        'totalReceivables': 1850000,
        'totalCollected': 5950000,
        'totalPendingApprovals': 7,
        'pendingBreakdown': {
          'expenses': 3,
          'leaves': 1,
          'advances': 1,
          'timesheets': 1,
          'procurement': 1,
        },
        'lowStockAlerts': [
          {'id': 'i1', 'name': 'Prism Target', 'currentStock': 2, 'reorderLevel': 5},
          {'id': 'i2', 'name': 'TB65 Battery', 'currentStock': 1, 'reorderLevel': 4},
        ],
        'overdueInvoices': [
          {'id': 'inv1', 'invoiceNo': 'INV-108'},
        ],
        'expiringContracts': [
          {'id': 'c1', 'contractCode': 'CNT-01'},
        ],
        'equipmentSummary': [
          {'id': 'e1', 'status': 'maintenance', 'nextServiceDue': '2027-01-05'},
          {'id': 'e2', 'status': 'available', 'nextServiceDue': ''},
          {'id': 'e3', 'status': 'checked_out', 'nextServiceDue': '2027-01-20'},
        ],
        'vatSnapshot': {
          'outputVat': 619565,
          'inputVat': 148200,
          'clientVds': 215000,
          'netVatPayable': 256365,
          'nextFilingDeadline': '2027-01-15',
        },
      });

      expect(dash.outstandingReceivables, 1850000.0);
      expect(dash.pendingApprovals, 7);
      expect(dash.alerts['overdueInvoices'], 1);
      expect(dash.alerts['expiringContracts'], 1);
      expect(dash.alerts['lowStockItems'], 2);
      expect(dash.alerts['equipmentMaintenanceDue'], 2);
      expect(dash.alerts['vatDeadlines'], 1);
      expect(dash.dailySummary['pendingExpenses'], 3);
      expect(dash.dailySummary['nextVatDeadline'], '2027-01-15');
      expect(dash.isLoadedFromServer, isTrue);
    });
  });

  group('Coolify Backend Contract — Project Tracking & VAT-Safe Profitability', () {
    test('parses GET /erp/project-tracking bundle', () {
      final bundle = ProjectTrackingBundle.fromJson({
        'isAdminRepositoryAllowed': true,
        'documents': [
          {
            'id': 'doc-1',
            'projectId': 'prj-1',
            'folderCategory': 'Contract & TOR',
            'documentName': 'BWDB_Contract.pdf',
            'versionNumber': 2,
            'versionLabel': 'v2.0',
            'fileSizeBytes': 1024,
            'status': 'approved',
          },
        ],
        'milestones': [
          {'id': 'ms-1', 'projectId': 'prj-1', 'title': 'M1', 'progressPct': 100, 'status': 'completed'},
        ],
        'deliverables': [
          {'id': 'dlv-1', 'projectId': 'prj-1', 'title': 'GeoTIFF Pack', 'packageItems': ['a.tif', 'b.dwg']},
        ],
        'risks': [
          {'id': 'r-1', 'projectId': 'prj-1', 'area': 'Weather', 'causeDescription': 'Fog', 'severity': 'medium'},
        ],
      });

      expect(bundle.documents.single.versionLabel, 'v2.0');
      expect(bundle.milestones.single.progressPct, 100);
      expect(bundle.deliverables.single.packageItems, ['a.tif', 'b.dwg']);
      expect(bundle.risks.single.area, 'Weather');
    });

    test('aggregates Coolify GET /erp/project-profitability {projects, ledger} with VAT-safe net revenue', () {
      final prof = ProjectProfitabilityModel.fromJson({
        'projects': [
          {
            'projectId': 'prj-1',
            'projectCode': 'GW-01',
            'name': 'Padma Survey',
            'contractValue': 4500000,
            'variations': 250000,
            'vatExcludedFromContract': 619565,
            'invoicedRevenue': 3200000,
            'collectedCash': 2650000,
            'directExpenses': 980000,
            'allocatedSalaries': 1120000,
            'settledAdvances': 185000,
            'equipmentCost': 210000,
          },
          {
            'projectId': 'prj-2',
            'projectCode': 'GW-02',
            'name': 'Metro LiDAR',
            'contractValue': 2000000,
            'variations': 0,
            'vatExcludedFromContract': 260870,
            'invoicedRevenue': 1000000,
            'collectedCash': 900000,
            'directExpenses': 400000,
            'allocatedSalaries': 300000,
            'settledAdvances': 50000,
            'equipmentCost': 50000,
          },
        ],
        'ledger': [
          {'id': 'l1', 'sourceType': 'Payroll Allocation', 'amount': 1120000},
        ],
      });

      expect(prof.projectName, 'All Projects (2)');
      expect(prof.contractValue, 6500000.0);
      expect(prof.variations, 250000.0);
      expect(prof.outputVat, 880435.0);
      // Net Revenue = Contract Value + Variations - Output VAT
      expect(prof.recognizedNetRevenue, closeTo(5869565.0, 0.01));
      expect(prof.totalProjectCost, closeTo(3295000.0, 0.01));
      expect(prof.grossContribution, closeTo(2574565.0, 0.01));
      expect(prof.collectionGap, closeTo(650000.0, 0.01));
      expect(prof.ledger.length, 1);
    });
  });

  group('Coolify Backend Contract — Equipment Depreciation & Survey Logs', () {
    test('computes straight-line depreciation and clamps book value at salvage value', () {
      final asset = EquipmentAssetModel.fromJson({
        'id': 'eq-1',
        'assetCode': 'GW-EQ-101',
        'name': 'Leica TS16',
        'purchaseDate': '2024-01-01',
        'purchaseCost': 1400000,
        'salvageValue': 200000,
        'usefulLifeYears': 6,
      });

      expect(asset.annualDepreciation, closeTo(200000.0, 0.01));
      expect(asset.monthlyDepreciation, closeTo(16666.67, 0.01));
      expect(asset.currentBookValue, greaterThanOrEqualTo(200000.0));
      expect(asset.currentBookValue, lessThanOrEqualTo(1400000.0));
    });

    test('parses Coolify GET /erp/survey-logs aliases and derives workflow stage', () {
      final log = SurveyLogModel.fromJson({
        'id': 'srv-1',
        'logCode': 'SRV-088',
        'projectId': 'prj-1',
        'leadUserId': 'usr-emp',
        'leadName': 'Field Lead',
        'location': 'Mawa Bank',
        'surveyCost': 28500,
        'equipmentSummary': 'Leica TS16, Trimble R12i',
        'progressPct': 80,
        'status': 'submitted',
      });

      expect(log.leadUserName, 'Field Lead');
      expect(log.siteLocation, 'Mawa Bank');
      expect(log.surveyCostBdt, 28500.0);
      expect(log.equipmentNames, ['Leica TS16', 'Trimble R12i']);
      expect(log.workflowStage, 4);
    });
  });

  group('Coolify Backend Contract — Finance Suite (Expenses, VAT, Banking, Summary)', () {
    test('parses Coolify GET /expenses/analytics exact keys', () {
      final analytics = ExpenseAnalyticsModel.fromJson({
        'kpis': {
          'totalExpenses': 250000,
          'officeOverhead': 32400,
          'projectExpenses': 217600,
          'totalVat': 26856,
          'transactionsCount': 6,
          'pendingApprovalCount': 2,
          'approvedUnpaidCount': 3,
          'paidCount': 1,
        },
        'categoryBreakdown': [
          {'categoryName': 'Equipment Rental', 'amount': 125000},
          {'categoryName': 'Field Transport', 'amount': 125000},
        ],
        'byDepartment': [
          {'department': 'Field Survey', 'amount': 90000},
        ],
        'budgetVsActual': [
          {'categoryName': 'Equipment Rental', 'limit': 200000, 'spent': 125000},
        ],
      });

      expect(analytics.totalInputVat, 26856.0);
      expect(analytics.pendingCount, 2);
      expect(analytics.byCategory['Equipment Rental'], 125000.0);
      expect(analytics.topDepartments.single['department'], 'Field Survey');
      expect(analytics.budgets.single['limit'], 200000);
    });

    test('parses Coolify GET /erp/tax-compliance and verifies NBR net VAT formula', () {
      final tax = TaxComplianceWorkspaceModel.fromJson({
        'kpis': {
          'vatPayableMonth': 619565,
          'vatReceivableInput': 148200,
          'vdsDeductedByClients': 215000,
          'incomeTaxYtd': 412000,
          'withholdingTaxYtd': 186500,
          'taxCompliancePct': 94.5,
          'openAuditItems': 2,
        },
        'monthlyVatSummary': [
          {'month': '2026-12', 'outputVat': 619565},
        ],
      });

      expect(tax.outputVatPayable, 619565.0);
      expect(tax.inputVatCredit, 148200.0);
      expect(tax.withholdingTdsVdsYtd, 186500.0);
      expect(tax.compliancePct, 94.5);
      // Net VAT Payable = Output VAT - Input VAT Credit - VDS Deducted by Clients
      expect(tax.netVatPayable, closeTo(256365.0, 0.01));
      expect(tax.transactions.length, 1);
    });

    test('parses Coolify Banking admin overview and employee my-payments', () {
      final adminBank = BankingWorkspaceModel.fromJson({
        'kpis': {
          'totalBankBalance': 4920000,
          'monthlyInflow': 1850000,
          'monthlyOutflow': 942500,
          'pendingPaymentsTotal': 195900,
          'reconciledPct': 88.4,
        },
        'accounts': [{'id': 'bk-1', 'bankName': 'DBBL'}],
        'recentTransactions': [{'id': 'tx-1', 'amount': 850000}],
        'upcomingSchedules': [{'id': 'ps-1', 'amount': 685000}],
      });
      expect(adminBank.totalBalance, 4920000.0);
      expect(adminBank.inflowMtd, 1850000.0);
      expect(adminBank.outflowMtd, 942500.0);
      expect(adminBank.pendingPayments, 195900.0);
      expect(adminBank.transactions.length, 1);
      expect(adminBank.paymentSchedules.length, 1);

      final empBank = BankingWorkspaceModel.fromJson({
        'paymentRequests': [{'id': 'pr-1', 'amount': 12000}],
        'bankDetails': {'bankName': 'City Bank', 'accountNumberMasked': 'XXXX-1934'},
      });
      expect(empBank.myPayments.length, 1);
      expect(empBank.myBankDetails['bankName'], 'City Bank');
    });

    test('parses Coolify Monthly Financial Summary (admin + employee)', () {
      final adminSum = MonthlyFinancialSummaryModel.fromJson({
        'period': '2026-12',
        'periodLock': {'status': 'locked'},
        'kpis': {
          'grossPayroll': 740000,
          'netPayroll': 685000,
          'totalExpenses': 642500,
          'advancesOutstanding': 66500,
          'invoiceValue': 1850000,
          'invoiceReceipts': 2100000,
          'outstandingReceivables': 1850000,
          'annualDepreciation': 1200000,
          'completedTaskReports': 18,
        },
      });
      expect(adminSum.periodStatus, 'locked');
      expect(adminSum.cashReceipts, 2100000.0);
      expect(adminSum.completedReports, 18);
      expect(adminSum.monthlyDepreciation, closeTo(100000.0, 0.01));

      final empSum = MonthlyFinancialSummaryModel.fromJson({
        'period': '2026-12',
        'kpis': {
          'myProjectCostYtd': 324000,
          'myExpensesMonth': 72100,
          'myAdvancesOutstanding': 21500,
          'myReimbursementsPending': 9600,
        },
      });
      expect(empSum.myExpenses, 72100.0);
      expect(empSum.myAdvances, 21500.0);
      expect(empSum.myReimbursements, 9600.0);
    });
  });

  group('Coolify Backend Contract — Procurement, Reports, Comms, HR Workflows', () {
    test('parses Coolify Procurement admin + employee shapes', () {
      final adminProc = ProcurementWorkspaceModel.fromJson({
        'kpis': {
          'totalStockValue': 485000,
          'lowStockAlertsCount': 2,
          'issuedToProjectsQty': 14,
        },
        'suppliersSummary': [{'id': 's1', 'name': 'GeoTech BD'}],
        'recentRequests': [{'id': 'r1'}],
        'recentOrders': [{'id': 'o1'}],
        'recentMovements': [{'id': 'm1'}],
      });
      expect(adminProc.stockValue, 485000.0);
      expect(adminProc.lowStockCount, 2);
      expect(adminProc.issuedToProjectsCount, 14);
      expect(adminProc.suppliers.length, 1);
      expect(adminProc.requests.length, 1);
      expect(adminProc.orders.length, 1);
      expect(adminProc.movements.length, 1);

      final empProc = ProcurementWorkspaceModel.fromJson({
        'issuedInventory': [{'id': 'mi-1', 'name': 'Range Pole'}],
        'myRequests': [{'id': 'mr-1'}],
      });
      expect(empProc.myInventory.length, 1);
      expect(empProc.myRequests.length, 1);
    });

    test('parses Coolify ReportsHub documentRecords and derives KPI counts', () {
      final hub = ReportsHubModel.fromJson({
        'schedules': [{'id': 'sch-1'}, {'id': 'sch-2'}],
        'documentRecords': [{'id': 'd1'}, {'id': 'd2'}, {'id': 'd3'}],
      });
      expect(hub.scheduledReports, 2);
      expect(hub.documentRecords, 3);
      expect(hub.documents.length, 3);
    });

    test('computes Timesheet 40/40/20 Final Verdict and DepartmentModel parsing', () {
      final ts = TimesheetModel.fromJson({
        'id': 'ts-1',
        'userId': 'u1',
        'month': '2026-12',
        'attendanceRate': 90,
        'taskCompletionPct': 85,
        'onTimeCompliancePct': 95,
      });
      // 0.4*90 + 0.4*85 + 0.2*95 = 36 + 34 + 19 = 89
      expect(ts.compositeScore, closeTo(89.0, 0.01));
      expect(ts.verdictLabel, 'Excellent');

      final dept = DepartmentModel.fromJson({
        'id': 'd-1',
        'name': 'Field Survey',
        'code': 'FSRV',
        'headName': 'Lead',
        'memberCount': 8,
        'activeProjectsCount': 3,
      });
      expect(dept.memberCount, 8);
      expect(dept.activeProjectsCount, 3);
    });

    test('parses SalaryAllocationModel and EmployeeAdvanceModel outstanding balance', () {
      final alloc = SalaryAllocationModel.fromJson({
        'id': 'sa-1',
        'userId': 'u1',
        'month': '2026-12',
        'allocationPct': 65,
        'allocatedAmount': 35870,
      });
      expect(alloc.allocationPct, 65.0);
      expect(alloc.allocatedAmount, 35870.0);

      final adv = EmployeeAdvanceModel.fromJson({
        'id': 'adv-1',
        'userId': 'u1',
        'amount': 60000,
        'settledAmount': 38500,
      });
      expect(adv.outstandingAmount, closeTo(21500.0, 0.01));
    });
  });

  group('7-Role RBAC Matrix & UserModel customPermissions', () {
    test('enforces exact strict client RBAC matrix across all 7 roles', () {
      expect(UserRole.mainAdmin.canAccessCrm, isTrue);
      expect(UserRole.admin.canAccessCrm, isTrue);
      expect(UserRole.financeManager.canAccessCrm, isFalse);
      expect(UserRole.finance.canAccessCrm, isFalse);
      expect(UserRole.projectManager.canAccessCrm, isFalse);
      expect(UserRole.projectMember.canAccessCrm, isFalse);
      expect(UserRole.viewer.canAccessCrm, isFalse);

      expect(UserRole.mainAdmin.canAccessVatTax, isTrue);
      expect(UserRole.admin.canAccessVatTax, isTrue);
      expect(UserRole.financeManager.canAccessVatTax, isTrue);
      expect(UserRole.finance.canAccessVatTax, isFalse);
      expect(UserRole.projectMember.canAccessVatTax, isFalse);

      expect(UserRole.mainAdmin.canAccessProjectDocumentsRepo, isTrue);
      expect(UserRole.admin.canAccessProjectDocumentsRepo, isTrue);
      expect(UserRole.financeManager.canAccessProjectDocumentsRepo, isFalse);
      expect(UserRole.projectMember.canAccessProjectDocumentsRepo, isFalse);

      expect(UserRole.financeManager.canAccessProfitability, isTrue);
      expect(UserRole.projectMember.canAccessProfitability, isFalse);

      expect(UserRole.mainAdmin.canLockAccountingPeriod, isTrue);
      expect(UserRole.financeManager.canLockAccountingPeriod, isTrue);
      expect(UserRole.projectMember.canLockAccountingPeriod, isFalse);

      expect(UserRole.fromString('finance_manager'), UserRole.financeManager);
      expect(UserRole.fromString('main_admin'), UserRole.mainAdmin);
      expect(UserRole.fromString('project_member'), UserRole.projectMember);
    });

    test('supports flat and dotted customPermissions on UserModel', () {
      final user = UserModel.fromJson({
        'id': 'u1',
        'name': 'Test User',
        'email': 'u1@example.com',
        'role': 'finance_manager',
        'department': 'Finance',
        'employee_code': 'GW-004',
        'customPermissions': {
          'canAccessCrm': true,
          'finance': {'vat_tax': true},
        },
      });
      expect(user.employeeCode, 'GW-004');
      expect(user.hasCustomPermission('canAccessCrm'), isTrue);
      expect(user.hasCustomPermission('finance.vat_tax'), isTrue);
      expect(user.hasCustomPermission('crm.delete', fallback: false), isFalse);
    });
  });

  group('CheckoutSummaryValidator (English + Bangla danda)', () {
    test('rejects empty, too short, too long, and >2 sentences', () {
      expect(CheckoutSummaryValidator.validate(''), isNotNull);
      expect(CheckoutSummaryValidator.validate('Too short'), isNotNull);
      expect(CheckoutSummaryValidator.validate('a' * 501), isNotNull);
      expect(
        CheckoutSummaryValidator.validate('First. Second. Third.'),
        isNotNull,
      );
      expect(
        CheckoutSummaryValidator.validate('প্রথম কাজ। দ্বিতীয় কাজ। তৃতীয় কাজ।'),
        isNotNull,
      );
    });

    test('accepts valid 1–2 sentence English and Bangla summaries', () {
      expect(
        CheckoutSummaryValidator.validate(
          'Completed 12 cross-section lines at Mawa bank today.',
        ),
        isNull,
      );
      expect(
        CheckoutSummaryValidator.validate(
          'Completed RTK checks. Uploaded raw Rinex files to repo.',
        ),
        isNull,
      );
      expect(
        CheckoutSummaryValidator.validate(
          'আজ মাওয়া সাইটে ১২টি ক্রস-সেকশন সম্পন্ন হয়েছে। কাঁচা ডেটা আপলোড করা হয়েছে।',
        ),
        isNull,
      );
    });
  });
}
