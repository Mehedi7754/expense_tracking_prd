/// Dynamic models for HR Workflows (`01-home-hr` slides 43/45, 49/51, 57/59):
/// Salary Allocation, Employee Advances, and Timesheets.
library;

double _asDouble(dynamic v, [double fallback = 0.0]) {
  if (v is num) return v.toDouble();
  return double.tryParse(v?.toString() ?? '') ?? fallback;
}

int _asInt(dynamic v, [int fallback = 0]) {
  if (v is int) return v;
  if (v is num) return v.toInt();
  return int.tryParse(v?.toString() ?? '') ?? fallback;
}

List<Map<String, dynamic>> _asMapList(dynamic raw) {
  if (raw is List) {
    return raw
        .whereType<Map>()
        .map((e) => e.map((k, v) => MapEntry(k.toString(), v)))
        .toList();
  }
  return const [];
}

class SalaryAllocationModel {
  final String id;
  final String userId;
  final String employeeName;
  final String employeeCode;
  final String department;
  final String? projectId;
  final String projectName;
  final String costCenter;
  final String month;
  final double allocationPct;
  final double workingDays;
  final double dailyRate;
  final double allocatedAmount;
  final String basis;
  final String status;
  final String? notes;

  const SalaryAllocationModel({
    required this.id,
    required this.userId,
    required this.employeeName,
    this.employeeCode = '',
    this.department = '',
    this.projectId,
    this.projectName = '',
    this.costCenter = '',
    required this.month,
    this.allocationPct = 0.0,
    this.workingDays = 0.0,
    this.dailyRate = 0.0,
    this.allocatedAmount = 0.0,
    this.basis = 'percentage',
    this.status = 'active',
    this.notes,
  });

  factory SalaryAllocationModel.fromJson(Map<String, dynamic> json) {
    return SalaryAllocationModel(
      id: (json['id'] ?? '').toString(),
      userId: (json['user_id'] ?? json['userId'] ?? '').toString(),
      employeeName:
          (json['employee_name'] ??
                  json['employeeName'] ??
                  json['user_name'] ??
                  '')
              .toString(),
      employeeCode:
          (json['employee_code'] ?? json['employeeCode'] ?? '').toString(),
      department: (json['department'] ?? '').toString(),
      projectId: (json['project_id'] ?? json['projectId'])?.toString(),
      projectName:
          (json['project_name'] ??
                  json['projectName'] ??
                  json['cost_center'] ??
                  'Office Administration')
              .toString(),
      costCenter:
          (json['cost_center'] ?? json['costCenter'] ?? '').toString(),
      month: (json['month'] ?? json['allocation_month'] ?? '').toString(),
      allocationPct: _asDouble(
        json['allocation_pct'] ?? json['allocationPct'] ?? json['percentage'],
      ),
      workingDays: _asDouble(json['working_days'] ?? json['workingDays']),
      dailyRate: _asDouble(json['daily_rate'] ?? json['dailyRate']),
      allocatedAmount: _asDouble(
        json['allocated_amount'] ?? json['allocatedAmount'] ?? json['amount'],
      ),
      basis: (json['basis'] ?? 'percentage').toString(),
      status: (json['status'] ?? 'active').toString(),
      notes: json['notes']?.toString(),
    );
  }

  Map<String, dynamic> toJson() => {
    'id': id,
    'userId': userId,
    'month': month,
    if (projectId != null) 'projectId': projectId,
    'costCenter': costCenter,
    'allocationPct': allocationPct,
    'workingDays': workingDays,
    'dailyRate': dailyRate,
    'allocatedAmount': allocatedAmount,
    'basis': basis,
    'status': status,
    if (notes != null) 'notes': notes,
  };
}

class EmployeeAdvanceModel {
  final String id;
  final String advanceCode;
  final String userId;
  final String employeeName;
  final String department;
  final String? projectId;
  final String projectName;
  final double amount;
  final double settledAmount;
  final double outstandingAmount;
  final String purpose;
  final String issueDate;
  final String dueDate;
  final String status;
  final int repaymentMonths;
  final List<Map<String, dynamic>> expenseItems;
  final List<Map<String, dynamic>> documents;
  final List<Map<String, dynamic>> settlements;
  final List<Map<String, dynamic>> approvalTimeline;

  const EmployeeAdvanceModel({
    required this.id,
    this.advanceCode = '',
    required this.userId,
    this.employeeName = '',
    this.department = '',
    this.projectId,
    this.projectName = '',
    this.amount = 0.0,
    this.settledAmount = 0.0,
    this.outstandingAmount = 0.0,
    this.purpose = '',
    this.issueDate = '',
    this.dueDate = '',
    this.status = 'pending',
    this.repaymentMonths = 1,
    this.expenseItems = const [],
    this.documents = const [],
    this.settlements = const [],
    this.approvalTimeline = const [],
  });

  factory EmployeeAdvanceModel.fromJson(Map<String, dynamic> json) {
    final amount = _asDouble(
      json['amount'] ?? json['requested_amount'] ?? json['disbursed_amount'],
    );
    final settled = _asDouble(json['settled_amount'] ?? json['settledAmount']);
    final outstanding =
        json.containsKey('outstanding_amount') ||
                json.containsKey('outstandingAmount')
            ? _asDouble(json['outstanding_amount'] ?? json['outstandingAmount'])
            : (amount - settled).clamp(0.0, double.infinity);

    return EmployeeAdvanceModel(
      id: (json['id'] ?? '').toString(),
      advanceCode:
          (json['advance_code'] ?? json['advanceCode'] ?? json['code'] ?? '')
              .toString(),
      userId: (json['user_id'] ?? json['userId'] ?? '').toString(),
      employeeName:
          (json['employee_name'] ??
                  json['employeeName'] ??
                  json['user_name'] ??
                  '')
              .toString(),
      department: (json['department'] ?? '').toString(),
      projectId: (json['project_id'] ?? json['projectId'])?.toString(),
      projectName:
          (json['project_name'] ?? json['projectName'] ?? '').toString(),
      amount: amount,
      settledAmount: settled,
      outstandingAmount: outstanding,
      purpose: (json['purpose'] ?? json['reason'] ?? '').toString(),
      issueDate:
          (json['issue_date'] ?? json['issueDate'] ?? json['created_at'] ?? '')
              .toString(),
      dueDate: (json['due_date'] ?? json['dueDate'] ?? '').toString(),
      status: (json['status'] ?? 'pending').toString(),
      repaymentMonths: _asInt(
        json['repayment_months'] ?? json['repaymentMonths'],
        1,
      ),
      expenseItems: _asMapList(json['expense_items'] ?? json['expenseItems']),
      documents: _asMapList(json['documents']),
      settlements: _asMapList(json['settlements']),
      approvalTimeline: _asMapList(
        json['approval_timeline'] ?? json['approvalTimeline'],
      ),
    );
  }
}

class TimesheetModel {
  final String id;
  final String userId;
  final String employeeName;
  final String employeeCode;
  final String department;
  final String month;
  final double recordedHours;
  final double attendanceRate;
  final double taskCompletionPct;
  final double onTimeCompliancePct;
  final int openExceptions;
  final String status;
  final List<Map<String, dynamic>> sessions;
  final String employeeWorkSummary;
  final String managerReview;
  final List<Map<String, dynamic>> corrections;

  const TimesheetModel({
    required this.id,
    required this.userId,
    this.employeeName = '',
    this.employeeCode = '',
    this.department = '',
    required this.month,
    this.recordedHours = 0.0,
    this.attendanceRate = 0.0,
    this.taskCompletionPct = 0.0,
    this.onTimeCompliancePct = 0.0,
    this.openExceptions = 0,
    this.status = 'submitted',
    this.sessions = const [],
    this.employeeWorkSummary = '',
    this.managerReview = '',
    this.corrections = const [],
  });

  /// Canonical Final Verdict formula (SRS 3.2):
  /// 40% Attendance Rate + 40% Task Completion % + 20% On-Time Session Compliance.
  double get compositeScore =>
      (0.40 * attendanceRate) +
      (0.40 * taskCompletionPct) +
      (0.20 * onTimeCompliancePct);

  String get verdictLabel {
    final s = compositeScore;
    if (s >= 85) return 'Excellent';
    if (s >= 70) return 'Satisfactory';
    if (s >= 50) return 'Needs Improvement';
    return 'Critical Review Required';
  }

  factory TimesheetModel.fromJson(Map<String, dynamic> json) {
    return TimesheetModel(
      id: (json['id'] ?? '').toString(),
      userId: (json['user_id'] ?? json['userId'] ?? '').toString(),
      employeeName:
          (json['employee_name'] ??
                  json['employeeName'] ??
                  json['user_name'] ??
                  '')
              .toString(),
      employeeCode:
          (json['employee_code'] ?? json['employeeCode'] ?? '').toString(),
      department: (json['department'] ?? '').toString(),
      month: (json['month'] ?? '').toString(),
      recordedHours: _asDouble(
        json['recorded_hours'] ?? json['recordedHours'] ?? json['total_hours'],
      ),
      attendanceRate: _asDouble(
        json['attendance_rate'] ?? json['attendanceRate'],
      ),
      taskCompletionPct: _asDouble(
        json['task_completion_pct'] ?? json['taskCompletionPct'],
      ),
      onTimeCompliancePct: _asDouble(
        json['on_time_compliance_pct'] ?? json['onTimeCompliancePct'],
      ),
      openExceptions: _asInt(
        json['open_exceptions'] ?? json['openExceptions'],
      ),
      status: (json['status'] ?? 'submitted').toString(),
      sessions: _asMapList(json['sessions']),
      employeeWorkSummary:
          (json['employee_work_summary'] ??
                  json['employeeWorkSummary'] ??
                  json['work_summary'] ??
                  '')
              .toString(),
      managerReview:
          (json['manager_review'] ??
                  json['managerReview'] ??
                  json['review_note'] ??
                  '')
              .toString(),
      corrections: _asMapList(json['corrections'] ?? json['correction_history']),
    );
  }
}
