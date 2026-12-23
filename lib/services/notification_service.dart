import '../models/notification_model.dart';
import 'api_client.dart';

/// The notifications of the signed-in user.
class NotificationService {
  final ApiClient _api;

  NotificationService({ApiClient? api}) : _api = api ?? ApiClient();

  Future<List<NotificationModel>> getNotifications() async {
    final list = await _api.get('/notifications') as List;
    return [for (final item in list) NotificationModel.fromMap(item)];
  }

  Future<void> markRead(String id) => _api.patch('/notifications/$id/read');
}
