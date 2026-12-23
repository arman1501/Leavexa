import 'dart:async';

import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/material.dart';

import '../core/routes/app_routes.dart';
import '../widgets/app_widgets.dart';
import '../widgets/main_tabs_bar.dart';
import 'api_client.dart';

/// Android shows the notification itself when the app is closed.
@pragma('vm:entry-point')
Future<void> firebaseMessagingBackgroundHandler(RemoteMessage message) async {}

/// Push notifications. The backend keeps the id of each phone.
class FcmService {
  final FirebaseMessaging? _customMessaging;
  final ApiClient _api;

  static final GlobalKey<NavigatorState> navigatorKey =
      GlobalKey<NavigatorState>();

  /// Changes when a notification arrives, so open screens can load again.
  static final received = ValueNotifier<int>(0);

  static final List<StreamSubscription<Object?>> _listeners = [];
  static String? _phoneId;

  FcmService({FirebaseMessaging? messaging, ApiClient? api})
    : _customMessaging = messaging,
      _api = api ?? ApiClient();

  FirebaseMessaging get _messaging =>
      _customMessaging ?? FirebaseMessaging.instance;

  Future<void> initialize() async {
    await _stopListening();
    _listeners.addAll([
      _messaging.onRegistered.listen(savePhone),
      FirebaseMessaging.onMessage.listen(showInApp),
      // The user tapped a notification while the app was in the background
      FirebaseMessaging.onMessageOpenedApp.listen((message) {
        received.value++;
        openNotification(message.data);
      }),
    ]);
    await _messaging.requestPermission();
    await _messaging.register();
  }

  Future<void> savePhone(String phoneId) async {
    _phoneId = phoneId;
    try {
      await _api.post('/notifications/device', {'token': phoneId});
    } catch (_) {
      // It is saved again at the next start of the app
    }
  }

  /// Stops notifications on this phone, after logout or from the settings.
  Future<void> disable() async {
    await _stopListening();
    final phoneId = _phoneId;
    if (phoneId == null) return;
    _phoneId = null;
    try {
      await _api.delete('/notifications/device', {'token': phoneId});
    } finally {
      await _messaging.unregister();
    }
  }

  Future<void> _stopListening() async {
    for (final listener in _listeners) {
      await listener.cancel();
    }
    _listeners.clear();
  }

  /// Opens the notification that started the app. The first screen calls it.
  Future<void> openFirstNotification() async {
    try {
      final message = await _messaging.getInitialMessage();
      if (message != null) openNotification(message.data);
    } catch (_) {}
  }

  /// Android shows no pop-up for an open app, so the app shows its own.
  static void showInApp(RemoteMessage message) {
    received.value++;
    final context = navigatorKey.currentContext;
    final body = message.notification?.body;
    if (context == null || body == null) return;
    showMessage(
      context,
      body,
      action: _isAboutAccount(message.data) ? null : 'View',
      onAction: () => openNotification(message.data),
    );
  }

  /// The Pending Approval screen checks the account by itself.
  static bool _isAboutAccount(Map<String, dynamic> data) =>
      '${data['type']}'.startsWith('account_');

  static void openNotification(Map<String, dynamic> data) {
    final navigator = navigatorKey.currentState;
    final leaveId = '${data['relatedApplicationId'] ?? ''}';
    if (navigator == null || _isAboutAccount(data)) return;

    if (leaveId.isNotEmpty) {
      navigator.pushNamed(AppRoutes.leaveDetails, arguments: leaveId);
    } else if (data['type'] == 'registration_new') {
      navigator.popUntil((route) => route.isFirst);
      MainTabs.current.value?.open(1); // Approvals
    } else {
      navigator.pushNamed(AppRoutes.notifications);
    }
  }
}
