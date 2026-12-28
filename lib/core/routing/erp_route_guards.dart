import '../../models/user_role.dart';
import 'route_paths.dart';

/// Pure-Dart RBAC & authentication route-guard engine shared by GoRouter
/// and standalone security/regression tests.
class ErpRouteGuards {
  ErpRouteGuards._();

  static const Set<String> publicAuthRoutes = {
    RoutePaths.splash,
    RoutePaths.login,
    RoutePaths.register,
    RoutePaths.forgotPassword,
    RoutePaths.resetPassword,
  };

  /// Returns a redirect target path, or `null` when access is permitted.
  static String? evaluateRedirect({
    required bool isAuthenticated,
    required String location,
    required UserRole role,
  }) {
    final isAuthRoute = publicAuthRoutes.contains(location);

    if (!isAuthenticated && !isAuthRoute) {
      return RoutePaths.login;
    }

    if (isAuthenticated &&
        (location == RoutePaths.login || location == RoutePaths.register)) {
      return RoutePaths.home;
    }

    if (isAuthenticated) {
      if (location == RoutePaths.leaveSettings && !role.isAdmin) {
        return RoutePaths.leaves;
      }

      // CRM is strictly Admin-only (00-layout L5)
      if (location == RoutePaths.crm && !role.canAccessCrm) {
        return RoutePaths.home;
      }

      // VAT & Tax is strictly Admin / Finance Manager only (00-layout L6, F16)
      if (location == RoutePaths.vatTax && !role.canAccessVatTax) {
        return RoutePaths.home;
      }

      // Project Expenditure & Profitability is Admin / Finance Manager only
      if (location == RoutePaths.projectProfitability &&
          !role.canAccessProfitability) {
        return RoutePaths.home;
      }

      // Office Expenses is non-Employee only (Employees use My Expenses)
      if (location == RoutePaths.officeExpenses &&
          role == UserRole.projectMember) {
        return RoutePaths.myExpenses;
      }

      // Admin routes guard (allow employees to access My Equipment & My Survey
      // Logs, and allow managers to access User Management)
      final isRoleScopedUnderAdmin =
          location == RoutePaths.equipment || location == RoutePaths.surveyLogs;
      if (location == RoutePaths.userManagement) {
        if (!role.canManageUsers) {
          return RoutePaths.home;
        }
      } else if (location.startsWith('/admin') &&
          !isRoleScopedUnderAdmin &&
          !role.isAdmin) {
        return RoutePaths.home;
      }

      // Add project guard (Manager, Finance, and Admin only)
      if (location == RoutePaths.addProject &&
          role != UserRole.projectManager &&
          !role.isAdmin &&
          !role.isFinanceStaff) {
        return RoutePaths.home;
      }
    }

    return null;
  }
}
