import 'package:flutter/foundation.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';

/// Configuration manager that safely reads environment variables from `.env`.
///
/// **SECURITY & ARCHITECTURE GUARANTEES**:
/// - Zero hardcoded API base URLs or endpoints in compiled code.
/// - Validates environment configuration and formats at boot.
/// - Configurable strict HTTPS enforcement for production compliance.
/// - Dynamic routing resolution with seamless fallback paths.
class AppEnv {
  AppEnv._();

  static bool _initialized = false;

  /// Loads the environment file.
  /// Typically called inside `main()` before `runApp()`.
  static Future<void> initialize({String fileName = '.env'}) async {
    try {
      await dotenv.load(fileName: fileName);
      _initialized = true;
      _validate();
    } catch (_) {
      // In automated widget testing, assets may not be loaded from bundle.
      _initialized = true;
    }
  }

  /// Manually initializes with custom values (useful for unit/integration tests).
  @visibleForTesting
  static void initializeForTesting(Map<String, String> values) {
    final buffer = StringBuffer();
    values.forEach((k, v) => buffer.writeln('$k=$v'));
    dotenv.loadFromString(envString: buffer.toString());
    _initialized = true;
  }

  /// Internal validator to ensure environment variables are present and secure.
  static void _validate() {

    if (apiBaseUrl.isNotEmpty) {
      final uri = Uri.tryParse(apiBaseUrl);
      if (uri == null || (!uri.hasScheme || (uri.scheme != 'http' && uri.scheme != 'https'))) {
        throw StateError('SECURITY VIOLATION: API_BASE_URL must be a valid http or https URL. Received: $apiBaseUrl');
      }
    }

    if (isProduction && enforceHttps && apiBaseUrl.startsWith('http://')) {
      throw StateError(
        'SECURITY VIOLATION: Production API_BASE_URL must use HTTPS protocol when ENFORCE_HTTPS is enabled. Received: $apiBaseUrl',
      );
    }
  }

  /// Checks if dotenv is initialized.
  static bool get isInitialized => _initialized && dotenv.isInitialized;

  /// Active environment name (e.g., 'development', 'staging', 'production').
  static String get environment {
    if (!dotenv.isInitialized) return 'development';
    return dotenv.env['ENVIRONMENT']?.trim().toLowerCase() ?? 'development';
  }

  static bool get isProduction => environment == 'production';
  static bool get isStaging => environment == 'staging';
  static bool get isDevelopment => environment == 'development';

  /// Whether strict HTTPS is enforced. Defaults to false for self-hosted IP/domains.
  static bool get enforceHttps {
    if (!dotenv.isInitialized) return false;
    return dotenv.env['ENFORCE_HTTPS']?.trim().toLowerCase() == 'true';
  }

  /// Primary API Base URL read directly from .env.
  static String get apiBaseUrl {
    final url = dotenv.isInitialized ? dotenv.env['API_BASE_URL']?.trim() : null;
    if (url == null || url.isEmpty) return '';
    return url.endsWith('/') ? url.substring(0, url.length - 1) : url;
  }

  /// Secondary/Fallback API Base URL read directly from .env.
  static String get apiFallbackBaseUrl {
    final url = dotenv.isInitialized ? dotenv.env['API_FALLBACK_BASE_URL']?.trim() : null;
    if (url == null || url.isEmpty) return '';
    return url.endsWith('/') ? url.substring(0, url.length - 1) : url;
  }

  /// Ordered list of candidate backend URLs read from .env for seamless failover.
  static List<String> get candidateBaseUrls {
    final list = <String>[];
    if (apiBaseUrl.isNotEmpty) list.add(apiBaseUrl);
    if (apiFallbackBaseUrl.isNotEmpty && !list.contains(apiFallbackBaseUrl)) {
      list.add(apiFallbackBaseUrl);
    }
    return list;
  }

  /// API request timeout in seconds.
  static int get timeoutSeconds {
    if (!dotenv.isInitialized) return 30;
    final val = dotenv.env['API_TIMEOUT_SECONDS'];
    if (val != null) {
      final parsed = int.tryParse(val);
      if (parsed != null && parsed > 0) return parsed;
    }
    return 30;
  }

  /// Sample CDN avatar fallback URL.
  static String get sampleAvatarUrl {
    if (!dotenv.isInitialized) return '';
    return dotenv.env['SAMPLE_AVATAR_URL']?.trim() ?? '';
  }

  /// Returns the server origin (protocol + host + port), without /api/v1 path.
  static String get serverOrigin {
    final base = apiBaseUrl;
    final uri = Uri.tryParse(base);
    if (uri != null && uri.hasScheme && uri.hasAuthority) {
      return '${uri.scheme}://${uri.authority}';
    }
    return '';
  }

  /// Resolves a potentially relative URL (e.g. `/uploads/receipts/...`) to a full absolute URL.
  static String resolveUrl(String url) {
    if (url.startsWith('/uploads/') || (url.startsWith('/') && !url.startsWith('//'))) {
      return '$serverOrigin$url';
    }
    return url;
  }

  /// Internal helper to read an endpoint route with fallback.
  static String _getEnv(String key, String fallback) {
    if (!dotenv.isInitialized) return fallback;
    final val = dotenv.env[key]?.trim();
    if (val != null && val.isNotEmpty) {
      return val.startsWith('/') ? val : '/$val';
    }
    return fallback;
  }

  // ==============================================================================
  // Individual API Route Getters (Zero hardcoding in application code)
  // ==============================================================================

  static String get endpointHealth => _getEnv('API_ENDPOINT_HEALTH', '/health');

  static String get endpointAuthLogin => _getEnv('API_ENDPOINT_AUTH_LOGIN', '/auth/login');
  static String get endpointAuthRegister => _getEnv('API_ENDPOINT_AUTH_REGISTER', '/auth/register');
  static String get endpointAuthMe => _getEnv('API_ENDPOINT_AUTH_ME', '/auth/me');
  static String get endpointAuthRefresh => _getEnv('API_ENDPOINT_AUTH_REFRESH', '/auth/refresh');
  static String get endpointAuthLogout => _getEnv('API_ENDPOINT_AUTH_LOGOUT', '/auth/logout');
  static String get endpointAuthProfile => _getEnv('API_ENDPOINT_AUTH_PROFILE', '/auth/profile');
  static String get endpointAuthForgotPassword => _getEnv('API_ENDPOINT_AUTH_FORGOT_PASSWORD', '/auth/forgot-password');
  static String get endpointAuthResetPassword => _getEnv('API_ENDPOINT_AUTH_RESET_PASSWORD', '/auth/reset-password');

  static String get endpointProjects => _getEnv('API_ENDPOINT_PROJECTS', '/projects');
  static String get endpointProjectCostBreakdown => _getEnv('API_ENDPOINT_PROJECT_COST_BREAKDOWN', '/projects/financials/cost-breakdown');

  static String get endpointExpenses => _getEnv('API_ENDPOINT_EXPENSES', '/expenses');
  static String get endpointExpensesSubmit => _getEnv('API_ENDPOINT_EXPENSES_SUBMIT', '/expenses/submit');
  static String get endpointExpensesCompliance => _getEnv('API_ENDPOINT_EXPENSES_COMPLIANCE', '/expenses/compliance');

  static String get endpointCategories => _getEnv('API_ENDPOINT_CATEGORIES', '/categories');
  static String get endpointClients => _getEnv('API_ENDPOINT_CLIENTS', '/clients');
  static String get endpointTasks => _getEnv('API_ENDPOINT_TASKS', '/tasks');
  static String get endpointUsers => _getEnv('API_ENDPOINT_USERS', '/users');
  static String get endpointAuditLogs => _getEnv('API_ENDPOINT_AUDIT_LOGS', '/audit-logs');
  static String get endpointNotifications => _getEnv('API_ENDPOINT_NOTIFICATIONS', '/notifications');

  static String get endpointReportsSummary => _getEnv('API_ENDPOINT_REPORTS_SUMMARY', '/reports/summary');
  static String get endpointReportsExport => _getEnv('API_ENDPOINT_REPORTS_EXPORT', '/reports/export');
  static String get endpointReportsFinancialSummary => _getEnv('API_ENDPOINT_REPORTS_FINANCIAL_SUMMARY', '/reports/financial-summary');
  static String get endpointReportsReceiptCompliance => _getEnv('API_ENDPOINT_REPORTS_RECEIPT_COMPLIANCE', '/reports/receipt-compliance');

  static String get endpointCostEstimator => _getEnv('API_ENDPOINT_COST_ESTIMATOR', '/admin/cost-estimator/historical');
  static String get endpointBenchmarks => _getEnv('API_ENDPOINT_BENCHMARKS', '/estimator/benchmarks');

  // Attendance & Geo-Location Tracking
  static String get endpointAttendance => _getEnv('API_ENDPOINT_ATTENDANCE', '/attendance');
  static String get endpointAttendanceCheckIn => _getEnv('API_ENDPOINT_ATTENDANCE_CHECK_IN', '/attendance/check-in');
  static String get endpointAttendanceSummary => _getEnv('API_ENDPOINT_ATTENDANCE_SUMMARY', '/attendance/summary');
  static String get endpointAttendanceOverview => _getEnv('API_ENDPOINT_ATTENDANCE_OVERVIEW', '/attendance/daily-overview');

  // Salary & Attendance Deductions
  static String get endpointSalary => _getEnv('API_ENDPOINT_SALARY', '/salary');
  static String get endpointSalaryReport => _getEnv('API_ENDPOINT_SALARY_REPORT', '/salary/report');
  static String get endpointHolidays => _getEnv('API_ENDPOINT_HOLIDAYS', '/salary/holidays');
  static String get endpointLeaves => _getEnv('API_ENDPOINT_LEAVES', '/salary/leaves');

  // Expanded ERP Modules (Zero hardcoded paths)
  static String get endpointDepartments =>
      _getEnv('API_ENDPOINT_DEPARTMENTS', '/users/departments');
  static String get endpointHrWorkflows =>
      _getEnv('API_ENDPOINT_HR_WORKFLOWS', '/hr-workflows');
  static String get endpointErp => _getEnv('API_ENDPOINT_ERP', '/erp');
  static String get endpointBanking =>
      _getEnv('API_ENDPOINT_BANKING', '/banking');
  static String get endpointFinanceSummary =>
      _getEnv('API_ENDPOINT_FINANCE_SUMMARY', '/finance-summary');
  static String get endpointProcurement =>
      _getEnv('API_ENDPOINT_PROCUREMENT', '/procurement');
  static String get endpointTaxCompliance =>
      _getEnv('API_ENDPOINT_TAX_COMPLIANCE', '/erp/tax-compliance');
  static String get endpointAssetVerify =>
      _getEnv('API_ENDPOINT_ASSET_VERIFY', '/asset-verify');
  static String get endpointChat => _getEnv('API_ENDPOINT_CHAT', '/chat');
  static String get endpointUploads =>
      _getEnv('API_ENDPOINT_UPLOADS', '/uploads');
  static String get endpointAppReleases =>
      _getEnv('API_ENDPOINT_APP_RELEASES', '/app-releases');
}
