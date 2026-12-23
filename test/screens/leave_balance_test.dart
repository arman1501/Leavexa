import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:leavexa/core/routes/app_routes.dart';

import '../helpers/fake_backend.dart';

void main() {
  late FakeBackend backend;
  setUp(() => backend = FakeBackend());

  testWidgets('Home shows the remaining days and keeps them up to date', (
    tester,
  ) async {
    await openApp(tester, 'faculty');
    expect(find.text('8 of 10'), findsOneWidget);

    // The Registrar approves on another phone. Home loads again by itself
    backend.answers['GET /balances'] = [
      {
        ...FakeBackend.balance('casual', 'Casual Leave', 10),
        'used': 3,
        'pending': 0,
        'remaining': 7,
      },
    ];
    await tester.pump(const Duration(seconds: 31));
    await tester.pumpAndSettle();
    expect(find.text('7 of 10'), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('an approved leave shows requested and approved days', (
    tester,
  ) async {
    backend.addLeave({
      'status': 'approved',
      'requestedDays': 2,
      'finalDays': 2,
      'deductedDays': 2,
      'finalApprovedAt': '2026-12-21T10:00:00.000Z',
    });
    await openApp(tester, 'faculty');
    await openRoute(tester, AppRoutes.leaveDetails, '1');
    expect(find.text('Requested days'), findsOneWidget);
    expect(find.text('Approved days'), findsOneWidget);
    expect(find.text('2 days'), findsNWidgets(2));
    expect(find.text('21 Dec 2026'), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('the reviewer sees the balance of the applicant', (tester) async {
    backend.addLeave({
      'status': 'forwarded',
      'balance': FakeBackend.balance('casual', 'Casual Leave', 10),
    });
    await openApp(tester, 'registrar');
    await openRoute(tester, AppRoutes.leaveDetails, '1');
    expect(find.text('8 of 10 days left'), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('the history names every kind of change', (tester) async {
    Map<String, dynamic> change(int? requestId, String action, int days) => {
      'requestId': requestId,
      'leaveTypeName': 'Casual Leave',
      'action': action,
      'deductedDays': days > 0 ? days : 0,
      'restoredDays': days < 0 ? -days : 0,
      'newBalance': 8,
      'createdAt': '2026-12-21T10:00:00.000Z',
    };
    backend.answers['GET /balances/history'] = [
      change(1, 'deduct', 2),
      change(1, 'restore', -2),
      change(null, 'adjust', -5),
    ];
    await openApp(tester, 'faculty');
    await openRoute(tester, AppRoutes.leaveBalance);
    expect(find.textContaining('Leave taken'), findsOneWidget);
    expect(find.textContaining('Given back'), findsOneWidget);
    expect(find.textContaining('Yearly days changed'), findsOneWidget);
    expect(find.text('+5'), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
  });
}
