import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:leavexa/app.dart';
import 'package:leavexa/core/routes/app_routes.dart';
import 'package:leavexa/models/user_model.dart';
import 'package:leavexa/repositories/auth_repository.dart';
import 'package:leavexa/services/api_client.dart';
import 'package:leavexa/services/fcm_service.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Answers like the Node.js backend and remembers what the app has sent.
class FakeBackend {
  final Map<String, Object?> answers = {
    'GET /notifications': [],
    'GET /departments': [
      {'id': 'dept_cse', 'name': 'Computer Science', 'shortCode': 'CSE'},
      {'id': 'dept_eee', 'name': 'Electrical', 'shortCode': 'EEE'},
    ],
    'GET /leave-types': [
      {'id': 'casual', 'name': 'Casual Leave', 'defaultDays': 10},
      {'id': 'medical', 'name': 'Medical Leave', 'defaultDays': 14},
    ],
    'GET /balances': [balance('casual', 'Casual Leave', 10)],
    'GET /leaves': [],
    'GET /users': [],
  };

  /// 'PATCH /leaves/1/cancel' and its body, for everything that is not a GET.
  final List<(String, Map<String, dynamic>)> sent = [];

  /// Set to refuse everything that is not a GET.
  String? error;

  FakeBackend() {
    ApiClient.sharedToken = () async => 'token';
    ApiClient.sharedClient = MockClient((request) async {
      final call =
          '${request.method} ${request.url.path.replaceFirst('/api', '')}';
      if (request.method != 'GET') {
        final body = request.body.isEmpty ? '{}' : request.body;
        sent.add((call, jsonDecode(body) as Map<String, dynamic>));
        if (error != null) {
          return http.Response(jsonEncode({'error': error}), 409);
        }
      }
      return http.Response(jsonEncode({'data': answers[call]}), 200);
    });
  }

  static Map<String, dynamic> balance(String id, String name, int total) => {
    'leaveTypeId': id,
    'leaveTypeName': name,
    'year': 2026,
    'total': total,
    'used': 2,
    'pending': 1,
    'remaining': total - 2,
  };

  static String day(int offset) => DateTime.now()
      .add(Duration(days: offset))
      .toIso8601String()
      .substring(0, 10);

  void addLeave(Map<String, dynamic> more) {
    final leave = {
      'id': 1,
      'applicantName': 'Tanvir Hasan',
      'applicantEmployeeId': 'CSE-1',
      'departmentId': 'dept_cse',
      'departmentName': 'Computer Science',
      'leaveTypeId': 'casual',
      'leaveTypeName': 'Casual Leave',
      'startDate': day(5),
      'endDate': day(6),
      'totalDays': 2,
      'isHalfDay': false,
      'reason': 'Family work',
      'status': 'pending',
      'appliedAt': '2026-12-20T10:00:00.000Z',
      'deductedDays': 0,
      ...more,
    };
    (answers['GET /leaves']! as List).add(leave);
    answers['GET /leaves/${leave['id']}'] = leave;
  }

  static Map<String, dynamic> user(String role, [Map<String, dynamic>? more]) =>
      {
        'uid': role,
        'fullName': 'Test $role',
        'email': '$role@example.com',
        'employeeId': 'ID-$role',
        'departmentId': 'dept_cse',
        'departmentName': 'Computer Science',
        'designation': 'Lecturer',
        'role': role,
        'phone': '01712345678',
        'isActive': true,
        'approvalStatus': 'approved',
        'createdAt': '2026-12-20T10:00:00.000Z',
        ...?more,
      };
}

/// Opens the real app for a signed-in user of this role.
Future<void> openApp(WidgetTester tester, String role) async {
  SharedPreferences.setMockInitialValues({});
  // The test font is wide, so the login screen starts on a big window
  tester.view.physicalSize = const Size(1600, 1688);
  tester.view.devicePixelRatio = 2;
  addTearDown(tester.view.reset);

  await tester.pumpWidget(const LeavexaApp());
  await tester.pumpAndSettle();
  AuthRepository.activeUser = UserModel.fromMap(FakeBackend.user(role));
  addTearDown(() => AuthRepository.activeUser = null);
  FcmService.navigatorKey.currentState!.pushNamedAndRemoveUntil(
    '/$role/dashboard'.replaceFirst('department_', ''),
    (_) => false,
  );
  tester.view.physicalSize = const Size(960, 1688);
  await tester.pumpAndSettle();
}

Future<void> openRoute(WidgetTester tester, String route, [Object? arguments]) {
  FcmService.navigatorKey.currentState!.pushNamed(route, arguments: arguments);
  return tester.pumpAndSettle();
}

Future<void> tapText(WidgetTester tester, String text) async {
  await tester.ensureVisible(find.text(text).last);
  await tester.tap(find.text(text).last);
  await tester.pumpAndSettle();
}

/// The user screen reads the faculty list from a real file, which needs real
/// time and not the fake clock of the test.
Future<void> waitForFile(WidgetTester tester) async {
  for (var i = 0; i < 5; i++) {
    await tester.pump(const Duration(milliseconds: 300));
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 100)),
    );
  }
  await tester.pumpAndSettle();
}

Future<void> openUser(WidgetTester tester, String uid) {
  FcmService.navigatorKey.currentState!.pushNamed(
    AppRoutes.userDetails,
    arguments: uid,
  );
  return waitForFile(tester);
}
