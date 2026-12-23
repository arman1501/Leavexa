/// Requests of one department, leave type and status in a year.
class ReportRowModel {
  final String departmentName;
  final String leaveTypeName;
  final String status;
  final int requests;
  final int days;

  const ReportRowModel({
    required this.departmentName,
    required this.leaveTypeName,
    required this.status,
    required this.requests,
    required this.days,
  });

  factory ReportRowModel.fromMap(Map<String, dynamic> map) => ReportRowModel(
    departmentName: map['departmentName'] as String,
    leaveTypeName: map['leaveTypeName'] as String,
    status: map['status'] as String,
    requests: map['requests'] as int,
    days: map['days'] as int,
  );
}
