class LeaveTypeModel {
  final String id;
  final String name;
  final int defaultDays;

  const LeaveTypeModel({
    required this.id,
    required this.name,
    required this.defaultDays,
  });

  factory LeaveTypeModel.fromMap(Map<String, dynamic> map) => LeaveTypeModel(
    id: map['id'] as String,
    name: map['name'] as String,
    defaultDays: map['defaultDays'] as int,
  );
}
