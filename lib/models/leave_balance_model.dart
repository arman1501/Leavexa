/// One leave type of one year. The backend does the counting.
class LeaveBalanceModel {
  final String leaveTypeId;
  final String leaveTypeName;
  final int year;
  final int total;
  final int used;
  final int pending;
  final int remaining;

  const LeaveBalanceModel({
    required this.leaveTypeId,
    required this.leaveTypeName,
    required this.year,
    required this.total,
    required this.used,
    required this.pending,
    required this.remaining,
  });

  factory LeaveBalanceModel.fromMap(Map<String, dynamic> map) =>
      LeaveBalanceModel(
        leaveTypeId: map['leaveTypeId'] as String,
        leaveTypeName: map['leaveTypeName'] as String,
        year: map['year'] as int,
        total: map['total'] as int,
        used: map['used'] as int,
        pending: map['pending'] as int,
        remaining: map['remaining'] as int,
      );
}
