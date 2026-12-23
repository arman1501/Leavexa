import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/testing.dart';
import 'package:leavexa/core/routes/app_routes.dart';
import 'package:leavexa/services/api_client.dart';
import 'package:leavexa/services/fcm_service.dart';

import '../helpers/fake_backend.dart';

/// A small phone, large letters and long names. Flutter reports every text
/// or button that does not fit, and that fails the test.
void main() {
  const longName =
      'Professor Dr. Mohammad Abdullah Al Mahmudur Rahman Chowdhury';
  const longText =
      'I have to attend the international conference on software engineering '
      'with two colleagues, and my classes are arranged for these days.';

  const tabs = {
    'faculty': ['Home', 'My Leaves', 'Calendar', 'Profile'],
    'department_head': ['Home', 'Requests', 'Calendar', 'Profile'],
    'registrar': ['Home', 'Requests', 'History', 'Profile'],
    'admin': ['Home', 'Approvals', 'Users', 'Profile'],
  };
  const screens = {
    'faculty': [
      AppRoutes.applyLeave,
      AppRoutes.leaveBalance,
      AppRoutes.notifications,
      AppRoutes.editProfile,
      AppRoutes.settings,
      AppRoutes.help,
      AppRoutes.university,
    ],
    'department_head': [AppRoutes.notifications, AppRoutes.editProfile],
    'registrar': [AppRoutes.reports, AppRoutes.notifications],
    'admin': [
      AppRoutes.createStaff,
      AppRoutes.departments,
      AppRoutes.leaveDays,
      AppRoutes.activityLog,
      AppRoutes.reports,
      AppRoutes.university,
    ],
  };

  late FakeBackend backend;

  setUpAll(() async {
    // The usual test font is too wide to find real mistakes
    final inter = FontLoader('Inter');
    for (final weight in ['Regular', 'Medium', 'SemiBold', 'Bold']) {
      inter.addFont(rootBundle.load('assets/fonts/Inter-$weight.ttf'));
    }
    await inter.load();
  });

  setUp(() {
    backend = FakeBackend();
    final faculty = {
      'fullName': longName,
      'departmentName': 'Electrical and Electronic Engineering',
      'departmentCode': 'EEE',
      'designation': 'Associate Professor',
      'email': 'mohammad.abdullah.al.mahmudur.rahman@example.com',
    };
    backend.answers.addAll({
      'GET /users': [
        FakeBackend.user('faculty', faculty),
        FakeBackend.user('faculty', {
          ...faculty,
          'uid': 'new',
          'approvalStatus': 'pending',
        }),
      ],
      'GET /balances/history': [],
      'GET /reports/leaves': [],
      'GET /audit-logs': [],
      'GET /settings': {
        'university': {'name': 'Leading University', 'address': longText},
      },
      'GET /notifications': [
        {
          'id': 1,
          'type': 'leave_approved',
          'title': 'Leave Application Approved!',
          'body': longText,
          'isRead': false,
          'createdAt': '2026-12-20T10:00:00.000Z',
        },
      ],
    });
    for (final (i, status) in [
      'pending',
      'forwarded',
      'approved',
      'rejected',
      'cancelled',
    ].indexed) {
      backend.addLeave({
        'id': i + 1,
        'status': status,
        'applicantName': longName,
        'departmentName': 'Electrical and Electronic Engineering',
        'reason': longText,
        'documentName': 'invitation_letter_of_the_conference_2026_final.pdf',
        'documentSize': 900000,
        'documentType': 'application/pdf',
      });
    }
  });

  void useSmallPhone(WidgetTester tester) {
    tester.view.physicalSize = const Size(640, 1136); // 320 x 568
    tester.platformDispatcher.textScaleFactorTestValue = 1.3;
    addTearDown(tester.platformDispatcher.clearAllTestValues);
  }

  for (final role in tabs.keys) {
    testWidgets('every screen of $role fits a small phone', (tester) async {
      await openApp(tester, role);
      useSmallPhone(tester);
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull, reason: 'Home');

      for (final label in tabs[role]!) {
        await tapText(tester, label);
        expect(tester.takeException(), isNull, reason: label);
      }
      for (final route in screens[role]!) {
        await openRoute(tester, route);
        expect(tester.takeException(), isNull, reason: route);
        FcmService.navigatorKey.currentState!.pop();
        await tester.pumpAndSettle();
      }
      for (var id = 1; id <= 5; id++) {
        await openRoute(tester, AppRoutes.leaveDetails, '$id');
        expect(tester.takeException(), isNull, reason: 'leave $id');
        FcmService.navigatorKey.currentState!.pop();
        await tester.pumpAndSettle();
      }
      if (role == 'admin') {
        await openUser(tester, 'new');
        expect(tester.takeException(), isNull, reason: 'user');
      }
      await tester.pumpWidget(const SizedBox());
    });

    testWidgets('$role without internet sees a message, not a crash', (
      tester,
    ) async {
      ApiClient.sharedClient = MockClient((_) async => throw 'no internet');
      await openApp(tester, role);
      for (final label in tabs[role]!) {
        await tapText(tester, label);
        expect(tester.takeException(), isNull, reason: label);
      }
      for (final route in screens[role]!) {
        await openRoute(tester, route);
        expect(tester.takeException(), isNull, reason: route);
        expect(find.byType(CircularProgressIndicator), findsNothing);
        FcmService.navigatorKey.currentState!.pop();
        await tester.pumpAndSettle();
      }
      await tester.pumpWidget(const SizedBox());
    });
  }

  for (final route in [
    AppRoutes.login,
    AppRoutes.register,
    AppRoutes.forgotPassword,
  ]) {
    testWidgets('$route fits a small phone', (tester) async {
      await openApp(tester, 'faculty');
      useSmallPhone(tester);
      await openRoute(tester, route);
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox());
    });
  }
}
