import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:leavexa/core/routes/app_routes.dart';
import 'package:leavexa/models/leave_application_model.dart';
import 'package:leavexa/widgets/app_widgets.dart';

import '../helpers/fake_backend.dart';

void main() {
  late FakeBackend backend;
  setUp(() => backend = FakeBackend());

  Map<String, dynamic> sickLeave([Map<String, dynamic>? more]) => {
    'leaveTypeId': 'medical',
    'leaveTypeName': 'Medical Leave',
    'status': 'approved',
    'startDate': FakeBackend.day(-6),
    'endDate': FakeBackend.day(3),
    'expectedReturnDate': FakeBackend.day(4),
    'totalDays': 10,
    ...?more,
  };

  test('the joining day is not counted', () {
    backend.addLeave(sickLeave({'startDate': '2027-01-10'}));
    final leave = LeaveApplicationModel.fromMap(
      backend.answers['GET /leaves/1']! as Map<String, dynamic>,
    );
    expect(leave.daysUntil(DateTime(2027, 1, 16)), 6);
  });

  testWidgets('the form sends an expected return, not an end date', (
    tester,
  ) async {
    backend.answers['GET /balances'] = [
      FakeBackend.balance('medical', 'Medical Leave', 14),
    ];
    await openApp(tester, 'faculty');
    await openRoute(tester, AppRoutes.applyLeave);
    await tapText(tester, 'Select one');
    await tapText(tester, 'Medical Leave');
    expect(find.text('Expected return'), findsOneWidget);

    final fields = tester.widgetList<DateField>(find.byType(DateField));
    final today = DateUtils.dateOnly(DateTime.now());
    fields.first.onChanged(today);
    fields.last.onChanged(DateUtils.addDaysToDate(today, 3));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextFormField), 'Fever');
    await tester.pumpAndSettle();
    expect(find.textContaining('About 3 days.'), findsOneWidget);

    await tapText(tester, 'Submit Application');
    final (call, body) = backend.sent.single;
    expect(call, 'POST /leaves');
    expect(body['expectedReturnDate'], FakeBackend.day(3));
    expect(body.containsKey('endDate'), isFalse);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('faculty submits the joining date from Home', (tester) async {
    backend.addLeave(sickLeave());
    await openApp(tester, 'faculty');
    await tapText(tester, 'Are you back from your sick leave?');
    await tapText(tester, 'Submit Joining Date');
    await tapText(tester, 'Submit Date');
    expect(backend.sent, isEmpty);

    final today = DateUtils.dateOnly(DateTime.now());
    tester.widget<DateField>(find.byType(DateField)).onChanged(today);
    await tester.pumpAndSettle();
    expect(find.textContaining('Final leave: 6 days'), findsOneWidget);
    await tapText(tester, 'Submit Date');
    expect(backend.sent.single.$1, 'PATCH /leaves/1/joining');
    expect(backend.sent.single.$2, {'joiningDate': FakeBackend.day(0)});
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('head finds the date under Joining Dates and confirms it', (
    tester,
  ) async {
    backend.addLeave(sickLeave({'joiningDate': FakeBackend.day(0)}));
    await openApp(tester, 'department_head');
    await tapText(tester, 'Requests');
    await tapText(tester, 'Joining Dates');
    await tapText(tester, 'Tanvir Hasan');
    await tapText(tester, 'Confirm Joining Date');
    await tapText(tester, 'Confirm Date');
    expect(backend.sent.single.$1, 'PATCH /leaves/1/joining/confirm');
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('the final days and who confirmed them are shown', (
    tester,
  ) async {
    backend.addLeave(
      sickLeave({
        'joiningDate': FakeBackend.day(0),
        'joiningConfirmedAt': '2026-12-23T10:00:00.000Z',
        'joiningConfirmedBy': 'Dr. Head',
        'totalDays': 20,
        'finalDays': 20,
        'deductedDays': 14,
      }),
    );
    await openApp(tester, 'faculty');
    await openRoute(tester, AppRoutes.leaveDetails, '1');
    expect(find.text('20 days'), findsOneWidget);
    expect(find.text('14 days'), findsOneWidget);
    expect(find.textContaining('Dr. Head'), findsOneWidget);
    expect(find.text('Submit Joining Date'), findsNothing);
    await tester.pumpWidget(const SizedBox());
  });
}
