// ─────────────────────────────────────────────────────────────────────────────
//  app.dart  –  Root MaterialApp with Theme & Routes
// ─────────────────────────────────────────────────────────────────────────────

import 'package:flutter/material.dart';
import 'core/theme/app_theme.dart';
import 'core/routes/app_routes.dart';
import 'screens/reports/reports_screen.dart';
import 'screens/splash/splash_screen.dart';
import 'screens/auth/login_screen.dart';
import 'screens/auth/register_screen.dart';
import 'screens/auth/forgot_password_screen.dart';
import 'screens/auth/pending_approval_screen.dart';
import 'screens/account/edit_profile_screen.dart';
import 'screens/account/info_screen.dart';
import 'screens/account/notifications_screen.dart';
import 'screens/account/settings_screen.dart';
import 'screens/account/university_screen.dart';
import 'screens/admin/activity_log_screen.dart';
import 'screens/admin/create_staff_screen.dart';
import 'screens/admin/departments_screen.dart';
import 'screens/admin/leave_days_screen.dart';
import 'screens/admin/user_details_screen.dart';
import 'screens/leave/apply_leave_screen.dart';
import 'screens/leave/leave_balance_screen.dart';
import 'screens/leave/leave_details_screen.dart';
import 'screens/main/main_screen.dart';
import 'services/fcm_service.dart';

class LeavexaApp extends StatelessWidget {
  const LeavexaApp({super.key});

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<ThemeMode>(
      valueListenable: AppThemeState.instance.themeModeNotifier,
      builder: (context, themeMode, child) {
        return MaterialApp(
          navigatorKey: FcmService.navigatorKey,
          title: 'Leavexa',
          debugShowCheckedModeBanner: false,
          theme: AppTheme.light,
          darkTheme: AppTheme.dark,
          themeMode: themeMode,
          initialRoute: AppRoutes.splash,
          routes: {
            AppRoutes.splash: (_) => const SplashScreen(),
            AppRoutes.login: (_) => const LoginScreen(),
            AppRoutes.register: (_) => const RegisterScreen(),
            AppRoutes.forgotPassword: (_) => const ForgotPasswordScreen(),
            AppRoutes.pendingApproval: (_) => const PendingApprovalScreen(),
            AppRoutes.facultyDashboard: (_) => const MainScreen(),
            AppRoutes.headDashboard: (_) => const MainScreen(),
            AppRoutes.registrarDashboard: (_) => const MainScreen(),
            AppRoutes.adminDashboard: (_) => const MainScreen(),
            AppRoutes.applyLeave: (_) => const ApplyLeaveScreen(),
            AppRoutes.leaveDetails: (_) => const LeaveDetailsScreen(),
            AppRoutes.leaveBalance: (_) => const LeaveBalanceScreen(),
            AppRoutes.notifications: (_) => const NotificationsScreen(),
            AppRoutes.editProfile: (_) => const EditProfileScreen(),
            AppRoutes.settings: (_) => const SettingsScreen(),
            AppRoutes.help: (_) => const InfoScreen(InfoPage.help),
            AppRoutes.university: (_) => const UniversityScreen(),
            AppRoutes.userDetails: (_) => const UserDetailsScreen(),
            AppRoutes.createStaff: (_) => const CreateStaffScreen(),
            AppRoutes.departments: (_) => const DepartmentsScreen(),
            AppRoutes.leaveDays: (_) => const LeaveDaysScreen(),
            AppRoutes.activityLog: (_) => const ActivityLogScreen(),
            AppRoutes.reports: (_) => const ReportsScreen(),
          },
        );
      },
    );
  }
}
