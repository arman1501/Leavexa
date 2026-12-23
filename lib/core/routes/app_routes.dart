class AppRoutes {
  AppRoutes._();

  static const String splash = '/';
  static const String login = '/login';
  static const String register = '/register';
  static const String forgotPassword = '/forgot-password';
  static const String pendingApproval = '/pending-approval';

  // The first screen of each role
  static const String facultyDashboard = '/faculty/dashboard';
  static const String headDashboard = '/head/dashboard';
  static const String registrarDashboard = '/registrar/dashboard';
  static const String adminDashboard = '/admin/dashboard';

  static const String applyLeave = '/leave/apply';
  static const String leaveDetails = '/leave/details';
  static const String leaveBalance = '/leave/balance';

  static const String notifications = '/account/notifications';
  static const String editProfile = '/account/edit-profile';
  static const String settings = '/account/settings';
  static const String help = '/account/help';
  static const String university = '/account/university';

  static const String userDetails = '/admin/user';
  static const String createStaff = '/admin/create-staff';
  static const String departments = '/admin/departments';
  static const String leaveDays = '/admin/leave-days';
  static const String activityLog = '/admin/activity';
  static const String reports = '/reports';
}
