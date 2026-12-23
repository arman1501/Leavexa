import '../../models/department_model.dart';
import '../../models/leave_application_model.dart';
import '../../models/leave_balance_model.dart';
import '../../models/leave_type_model.dart';
import '../../models/user_model.dart';
import '../../repositories/leave_repository.dart';
import '../../repositories/user_repository.dart';
import '../../services/notification_service.dart';

/// Everything the four tabs of one role need.
class MainData {
  final List<LeaveApplicationModel> leaves;
  final List<LeaveBalanceModel> balances;
  final List<LeaveTypeModel> leaveTypes;
  final List<UserModel> users;
  final List<DepartmentModel> departments;
  final bool hasUnread;

  const MainData({
    this.leaves = const [],
    this.balances = const [],
    this.leaveTypes = const [],
    this.users = const [],
    this.departments = const [],
    this.hasUnread = false,
  });

  static Future<MainData> load(
    UserModel user, {
    required LeaveRepository leaves,
    required UserRepository users,
    required NotificationService notifications,
  }) async {
    final unread = notifications.getNotifications();
    final departments = users.getDepartments();

    if (user.isAdmin) {
      final people = users.getUsers();
      await Future.wait([unread, departments, people]);
      return MainData(
        users: await people,
        departments: await departments,
        hasUnread: (await unread).any((item) => !item.isRead),
      );
    }

    final list = leaves.getLeaves();
    final types = leaves.getLeaveTypes();
    final balances = user.isFaculty
        ? leaves.getBalances()
        : Future.value(const <LeaveBalanceModel>[]);
    await Future.wait([unread, departments, list, types, balances]);
    return MainData(
      leaves: await list,
      leaveTypes: await types,
      departments: await departments,
      balances: await balances,
      hasUnread: (await unread).any((item) => !item.isRead),
    );
  }

  /// Requests that wait for this user. It is the red number on the tab.
  int waitingFor(UserModel user) => switch (user.role) {
    'department_head' =>
      leaves
          .where((leave) => leave.isPending || leave.isWaitingForJoiningCheck)
          .length,
    'registrar' => leaves.where((leave) => leave.isForwarded).length,
    'admin' => pendingUsers.length,
    _ => 0,
  };

  List<UserModel> get pendingUsers => [
    for (final user in users)
      if (user.isFaculty && user.isPending) user,
  ];
}
