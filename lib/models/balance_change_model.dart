/// One line of the balance history: days taken or given back.
class BalanceChangeModel {
  final String? requestId; // null when the Admin changed the yearly days
  final String leaveTypeName;
  final String action; // deduct, restore, adjust
  final int deductedDays;
  final int restoredDays;
  final int newBalance;
  final DateTime createdAt;

  const BalanceChangeModel({
    this.requestId,
    required this.leaveTypeName,
    required this.action,
    required this.deductedDays,
    required this.restoredDays,
    required this.newBalance,
    required this.createdAt,
  });

  factory BalanceChangeModel.fromMap(Map<String, dynamic> map) =>
      BalanceChangeModel(
        requestId: map['requestId']?.toString(),
        leaveTypeName: map['leaveTypeName'] as String,
        action: map['action'] as String,
        deductedDays: map['deductedDays'] as int,
        restoredDays: map['restoredDays'] as int,
        newBalance: map['newBalance'] as int,
        createdAt: DateTime.parse(map['createdAt'] as String).toLocal(),
      );
}
