import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:leavexa/core/routes/app_routes.dart';
import 'package:leavexa/services/fcm_service.dart';

import '../helpers/fake_backend.dart';

void main() {
  late FakeBackend backend;
  setUp(() => backend = FakeBackend());

  Map<String, dynamic> row(String department, String status, int days) => {
    'departmentName': department,
    'leaveTypeName': 'Casual Leave',
    'status': status,
    'requests': 1,
    'days': days,
  };

  const menus = {
    'faculty': <String>[],
    'department_head': <String>[],
    'registrar': ['Reports'],
    'admin': ['Reports', 'Activity Log'],
  };
  for (final MapEntry(key: role, value: allowed) in menus.entries) {
    testWidgets('the menu of $role shows only what this role may open', (
      tester,
    ) async {
      await openApp(tester, role);
      await tester.tap(find.byTooltip('Open menu'));
      await tester.pumpAndSettle();
      for (final label in ['Reports', 'Activity Log']) {
        expect(
          find.text(label, skipOffstage: false),
          allowed.contains(label) ? findsOneWidget : findsNothing,
        );
      }
      await tester.pumpWidget(const SizedBox());
    });
  }

  testWidgets('the report counts only approved days', (tester) async {
    backend.answers['GET /reports/leaves'] = [
      row('Computer Science', 'approved', 3),
      row('Computer Science', 'rejected', 5),
      row('Electrical', 'approved', 2),
      row('Electrical', 'pending', 4),
    ];
    await openApp(tester, 'registrar');
    await openRoute(tester, AppRoutes.reports);
    expect(find.text('5 days'), findsNWidgets(2)); // total and Casual Leave
    expect(find.text('3 days'), findsOneWidget);

    await tapText(tester, 'All departments');
    await tapText(tester, 'Electrical');
    expect(find.text('2 days'), findsNWidgets(2));
    expect(find.text('By Department'), findsNothing);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('admin searches the activity log', (tester) async {
    Map<String, dynamic> log(String action, String type) => {
      'userName': 'Farhana Akter',
      'action': action,
      'targetType': type,
      'targetId': '7',
      'targetName': type == 'user' ? 'Tanvir Hasan' : null,
      'createdAt': '2026-12-20T10:00:00.000Z',
    };
    backend.answers['GET /audit-logs'] = [
      log('FACULTY_APPROVE', 'user'),
      log('LEAVE_SUBMITTED', 'leave_request'),
    ];
    await openApp(tester, 'admin');
    await openRoute(tester, AppRoutes.activityLog);
    expect(find.text('Registration approved: Tanvir Hasan'), findsOneWidget);
    expect(find.text('Leave submitted: Request 7'), findsOneWidget);
    await tester.enterText(find.byType(TextField), 'tanvir');
    await tester.pumpAndSettle();
    expect(find.text('Leave submitted: Request 7'), findsNothing);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('only the admin edits the university information', (
    tester,
  ) async {
    backend.answers['GET /settings'] = {
      'university': {
        'name': 'Leading University',
        'address': 'Sylhet',
        'phone': '01313084499',
        'email': 'info@lus.ac.bd',
        'website': 'https://lus.ac.bd/',
      },
    };
    Future<void> openPage(String role) async {
      await openApp(tester, role);
      FcmService.navigatorKey.currentState!.pushNamed(AppRoutes.university);
      await waitForFile(tester);
    }

    await openPage('faculty');
    expect(find.text('Edit'), findsNothing);
    await tester.pumpWidget(const SizedBox());

    await openPage('admin');
    await tapText(tester, 'Edit');
    await tester.enterText(find.byType(TextFormField).at(2), '01700000000');
    await tapText(tester, 'Save');
    expect(backend.sent.single.$1, 'PUT /settings/university');
    expect((backend.sent.single.$2['value'] as Map)['phone'], '01700000000');
    await tester.pumpWidget(const SizedBox());
  });
}
