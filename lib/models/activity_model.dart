import '../core/utils/format.dart';

/// One line of the activity log: who did what, and when.
class ActivityModel {
  final String userName;
  final String action;
  final String targetType;
  final String targetId;
  final String? targetName;
  final DateTime createdAt;

  const ActivityModel({
    required this.userName,
    required this.action,
    required this.targetType,
    required this.targetId,
    this.targetName,
    required this.createdAt,
  });

  factory ActivityModel.fromMap(Map<String, dynamic> map) => ActivityModel(
    userName: map['userName'] as String? ?? 'System',
    action: map['action'] as String,
    targetType: map['targetType'] as String,
    targetId: '${map['targetId']}',
    targetName: map['targetName'] as String?,
    createdAt: DateTime.parse(map['createdAt'] as String).toLocal(),
  );

  /// 'PASSWORD_RESET' becomes 'Password reset'.
  String get title => switch (action) {
    'FACULTY_APPROVE' => 'Registration approved',
    'FACULTY_REJECT' => 'Registration rejected',
    'FACULTY_DEPARTMENT_TRANSFER' => 'Department changed',
    _ => capitalize(action.toLowerCase().replaceAll('_', ' ')),
  };

  String get target => switch (targetType) {
    'leave_request' => 'Request $targetId',
    'user' => targetName ?? 'Unknown user',
    _ => '',
  };
}
