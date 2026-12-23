class DepartmentModel {
  final String id;
  final String name;
  final String shortCode;

  const DepartmentModel({
    required this.id,
    required this.name,
    required this.shortCode,
  });

  factory DepartmentModel.fromMap(Map<String, dynamic> map) => DepartmentModel(
    id: map['id'] as String,
    name: map['name'] as String,
    shortCode: map['shortCode'] as String? ?? '',
  );
}
