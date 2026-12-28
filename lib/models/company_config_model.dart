/// Server-driven company policy & localization configuration loaded from
/// `GET /api/v1/erp/company-settings` so no business rule is hardcoded.
class CompanyConfigModel {
  final String companyName;
  final String currencyCode;
  final String currencySymbol;
  final String timezone;
  final int workingDaysPerMonth;
  final double dailyFoodAllowance;
  final double defaultOfficeBenefitRate;
  final double receiptWarningThreshold;
  final double receiptRedFlagThreshold;
  final double receiptCriticalThreshold;
  final List<double> vatRates;
  final int vatFilingReminderDay;
  final List<String> lockedPeriods;
  final bool isLoadedFromServer;
  final Map<String, dynamic> rawSettings;

  const CompanyConfigModel({
    this.companyName = '',
    this.currencyCode = 'BDT',
    this.currencySymbol = '৳',
    this.timezone = 'Asia/Dhaka',
    this.workingDaysPerMonth = 23,
    this.dailyFoodAllowance = 800.0,
    this.defaultOfficeBenefitRate = 0.30,
    this.receiptWarningThreshold = 0.30,
    this.receiptRedFlagThreshold = 0.50,
    this.receiptCriticalThreshold = 0.75,
    this.vatRates = const [0.0, 5.0, 7.5, 10.0, 15.0],
    this.vatFilingReminderDay = 15,
    this.lockedPeriods = const [],
    this.isLoadedFromServer = false,
    this.rawSettings = const {},
  });

  bool isPeriodLocked(String period) => lockedPeriods.contains(period);

  CompanyConfigModel copyWith({
    String? companyName,
    String? currencyCode,
    String? currencySymbol,
    String? timezone,
    int? workingDaysPerMonth,
    double? dailyFoodAllowance,
    double? defaultOfficeBenefitRate,
    double? receiptWarningThreshold,
    double? receiptRedFlagThreshold,
    double? receiptCriticalThreshold,
    List<double>? vatRates,
    int? vatFilingReminderDay,
    List<String>? lockedPeriods,
    bool? isLoadedFromServer,
    Map<String, dynamic>? rawSettings,
  }) {
    return CompanyConfigModel(
      companyName: companyName ?? this.companyName,
      currencyCode: currencyCode ?? this.currencyCode,
      currencySymbol: currencySymbol ?? this.currencySymbol,
      timezone: timezone ?? this.timezone,
      workingDaysPerMonth: workingDaysPerMonth ?? this.workingDaysPerMonth,
      dailyFoodAllowance: dailyFoodAllowance ?? this.dailyFoodAllowance,
      defaultOfficeBenefitRate:
          defaultOfficeBenefitRate ?? this.defaultOfficeBenefitRate,
      receiptWarningThreshold:
          receiptWarningThreshold ?? this.receiptWarningThreshold,
      receiptRedFlagThreshold:
          receiptRedFlagThreshold ?? this.receiptRedFlagThreshold,
      receiptCriticalThreshold:
          receiptCriticalThreshold ?? this.receiptCriticalThreshold,
      vatRates: vatRates ?? this.vatRates,
      vatFilingReminderDay: vatFilingReminderDay ?? this.vatFilingReminderDay,
      lockedPeriods: lockedPeriods ?? this.lockedPeriods,
      isLoadedFromServer: isLoadedFromServer ?? this.isLoadedFromServer,
      rawSettings: rawSettings ?? this.rawSettings,
    );
  }

  factory CompanyConfigModel.fromJson(
    Map<String, dynamic> json, {
    bool isLoadedFromServer = true,
  }) {
    final data =
        json['settings'] is Map<String, dynamic>
            ? json['settings'] as Map<String, dynamic>
            : json['data'] is Map<String, dynamic>
                ? json['data'] as Map<String, dynamic>
                : json;

    double toDouble(dynamic v, double fallback) {
      if (v is num) return v.toDouble();
      return double.tryParse(v?.toString() ?? '') ?? fallback;
    }

    int toInt(dynamic v, int fallback) {
      if (v is int) return v;
      if (v is num) return v.toInt();
      return int.tryParse(v?.toString() ?? '') ?? fallback;
    }

    List<double> toDoubleList(dynamic raw, List<double> fallback) {
      if (raw is List && raw.isNotEmpty) {
        final parsed =
            raw
                .map((e) => e is num ? e.toDouble() : double.tryParse('$e'))
                .whereType<double>()
                .toList();
        if (parsed.isNotEmpty) return parsed;
      }
      return fallback;
    }

    List<String> toStringList(dynamic raw) {
      if (raw is List) {
        return raw.map((e) => e.toString()).where((s) => s.isNotEmpty).toList();
      }
      return const [];
    }

    final code =
        (data['currency_code'] ??
                data['currencyCode'] ??
                data['baseCurrency'] ??
                data['base_currency'] ??
                data['currency'] ??
                'BDT')
            .toString();
    const symbolMap = {
      'BDT': '৳',
      'USD': '\$',
      'EUR': '€',
      'GBP': '£',
    };
    final symbol =
        (data['currency_symbol'] ??
                data['currencySymbol'] ??
                symbolMap[code.toUpperCase()] ??
                '৳')
            .toString();
    final rawBenefit = toDouble(
      data['default_office_benefit_rate'] ?? data['defaultOfficeBenefitRate'],
      0.30,
    );
    final normalizedBenefit = rawBenefit > 1.0 ? rawBenefit / 100.0 : rawBenefit;

    final lockedList = [
      ...toStringList(data['locked_periods'] ?? data['lockedPeriods']),
    ];
    final singleLocked =
        (data['locked_period'] ?? data['lockedPeriod'])?.toString().trim();
    if (singleLocked != null &&
        singleLocked.isNotEmpty &&
        !lockedList.contains(singleLocked)) {
      lockedList.add(singleLocked);
    }

    final parsedVatRates = toDoubleList(
      data['vat_rates'] ?? data['vatRates'],
      const [0.0, 5.0, 7.5, 10.0, 15.0],
    );
    final stdVat = data['standardVatRate'] ?? data['standard_vat_rate'];
    final vatRates =
        stdVat != null && !parsedVatRates.contains(toDouble(stdVat, -1))
            ? ([...parsedVatRates, toDouble(stdVat, 15.0)]..sort())
            : parsedVatRates;

    return CompanyConfigModel(
      companyName:
          (data['company_name'] ?? data['companyName'] ?? '').toString(),
      currencyCode: code,
      currencySymbol: symbol,
      timezone:
          (data['timezone'] ?? 'Asia/Dhaka').toString(),
      workingDaysPerMonth: toInt(
        data['working_days_per_month'] ?? data['workingDaysPerMonth'],
        23,
      ),
      dailyFoodAllowance: toDouble(
        data['daily_food_allowance'] ?? data['dailyFoodAllowance'],
        800.0,
      ),
      defaultOfficeBenefitRate: normalizedBenefit,
      receiptWarningThreshold: toDouble(
        data['receipt_warning_threshold'] ?? data['receiptWarningThreshold'],
        0.30,
      ),
      receiptRedFlagThreshold: toDouble(
        data['receipt_red_flag_threshold'] ?? data['receiptRedFlagThreshold'],
        0.50,
      ),
      receiptCriticalThreshold: toDouble(
        data['receipt_critical_threshold'] ?? data['receiptCriticalThreshold'],
        0.75,
      ),
      vatRates: vatRates,
      vatFilingReminderDay: toInt(
        data['vat_filing_reminder_day'] ??
            data['vatFilingReminderDay'] ??
            data['vatReturnDay'] ??
            data['vat_return_day'],
        15,
      ),
      lockedPeriods: lockedList,
      isLoadedFromServer: isLoadedFromServer,
      rawSettings: Map<String, dynamic>.from(data),
    );
  }

  Map<String, dynamic> toJson() {
    return {
      ...rawSettings,
      'company_name': companyName,
      'currency_code': currencyCode,
      'currency_symbol': currencySymbol,
      'timezone': timezone,
      'working_days_per_month': workingDaysPerMonth,
      'daily_food_allowance': dailyFoodAllowance,
      'default_office_benefit_rate': defaultOfficeBenefitRate,
      'receipt_warning_threshold': receiptWarningThreshold,
      'receipt_red_flag_threshold': receiptRedFlagThreshold,
      'receipt_critical_threshold': receiptCriticalThreshold,
      'vat_rates': vatRates,
      'vat_filing_reminder_day': vatFilingReminderDay,
      'locked_periods': lockedPeriods,
    };
  }
}
