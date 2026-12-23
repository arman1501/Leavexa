import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:leavexa/core/routes/app_routes.dart';
import 'package:leavexa/models/notification_model.dart';
import 'package:leavexa/services/api_client.dart';
import 'package:leavexa/services/fcm_service.dart';

import '../helpers/fake_backend.dart';

void main() {
  test('the id of the phone is saved in the backend', () async {
    late http.Request sent;
    final api = ApiClient(
      httpClient: MockClient((request) async {
        sent = request;
        return http.Response('{"data": null}', 200);
      }),
      getToken: () async => 'token1',
    );
    await FcmService(api: api).savePhone('phone1');
    expect(sent.url.path, '/api/notifications/device');
    expect(sent.body, '{"token":"phone1"}');
  });

  testWidgets('a tapped notification opens the leave or the list', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        navigatorKey: FcmService.navigatorKey,
        routes: {
          '/': (_) => const Text('Home'),
          AppRoutes.notifications: (_) => const Text('List'),
          AppRoutes.leaveDetails: (context) =>
              Text('Leave ${ModalRoute.of(context)!.settings.arguments}'),
        },
      ),
    );
    FcmService.openNotification({'relatedApplicationId': '7'});
    await tester.pumpAndSettle();
    expect(find.text('Leave 7'), findsOneWidget);

    FcmService.openNotification({'type': 'department_changed'});
    await tester.pumpAndSettle();
    expect(find.text('List'), findsOneWidget);
  });

  testWidgets('an open app shows the notification with a View button', (
    tester,
  ) async {
    FakeBackend();
    await openApp(tester, 'faculty');
    final loadsBefore = FcmService.received.value;
    FcmService.showInApp(
      const RemoteMessage(
        notification: RemoteNotification(body: 'Your leave was approved.'),
        data: {'type': 'department_changed'},
      ),
    );
    await tester.pumpAndSettle();
    expect(FcmService.received.value, loadsBefore + 1);
    expect(find.text('Your leave was approved.'), findsOneWidget);
    await tester.tap(find.text('View'));
    await tester.pumpAndSettle();
    expect(find.text('No notifications'), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('a new registration opens the Approvals of the admin', (
    tester,
  ) async {
    FakeBackend();
    await openApp(tester, 'admin');
    FcmService.openNotification({'type': 'registration_new'});
    await tester.pumpAndSettle();
    expect(find.text('Approvals'), findsNWidgets(2)); // top bar and tab
    await tester.pumpWidget(const SizedBox());
  });

  test('a notification is read from the backend answer', () {
    final item = NotificationModel.fromMap({
      'id': 3,
      'title': 'Approved',
      'body': 'Your leave was approved.',
      'type': 'leave_approved',
      'relatedApplicationId': 7,
      'isRead': false,
      'createdAt': '2026-12-23T10:00:00.000Z',
    });
    expect(item.relatedApplicationId, '7');
    expect(item.isRead, isFalse);
  });
}
