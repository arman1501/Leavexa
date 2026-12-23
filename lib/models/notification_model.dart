class NotificationModel {
  final String id;
  final String title;
  final String body;
  final String type;
  final String? relatedApplicationId;
  final bool isRead;
  final DateTime createdAt;

  const NotificationModel({
    required this.id,
    required this.title,
    required this.body,
    required this.type,
    this.relatedApplicationId,
    this.isRead = false,
    required this.createdAt,
  });

  factory NotificationModel.fromMap(Map<String, dynamic> map) =>
      NotificationModel(
        id: '${map['id']}',
        title: map['title'] as String? ?? '',
        body: map['body'] as String? ?? '',
        type: map['type'] as String? ?? 'general',
        relatedApplicationId: map['relatedApplicationId']?.toString(),
        isRead: map['isRead'] == true,
        createdAt: DateTime.parse(map['createdAt'] as String).toLocal(),
      );
}
