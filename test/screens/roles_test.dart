import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:leavexa/core/routes/app_routes.dart';
import 'package:leavexa/models/user_model.dart';
import 'package:leavexa/repositories/auth_repository.dart';

import '../helpers/fake_backend.dart';

void main() {
  late FakeBackend backend;
  setUp(() => backend = FakeBackend());

  const tabs = {
    'faculty': ['Home', 'My Leaves', 'Calendar', 'Profile'],
    'department_head': ['Home', 'Requests', 'Calendar', 'Profile'],
    'registrar': ['Home', 'Requests', 'History', 'Profile'],
    'admin': ['Home', 'Approvals', 'Users', 'Profile'],
  };
  for (final MapEntry(key: role, value: labels) in tabs.entries) {
    testWidgets('$role opens every tab, and back returns to Home', (
      tester,
    ) async {
      backend.addLeave({'status': 'forwarded'});
      backend.answers['GET /users'] = [FakeBackend.user('faculty')];
      await openApp(tester, role);
      expect(find.textContaining('Test $role'), findsOneWidget);
      for (final label in labels) {
        await tapText(tester, label);
        expect(tester.takeException(), isNull);
        expect(
          find.descendant(of: find.byType(AppBar), matching: find.text(label)),
          findsOneWidget,
        );
      }
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      expect(
        find.descendant(of: find.byType(AppBar), matching: find.text('Home')),
        findsOneWidget,
      );
      await tester.pumpWidget(const SizedBox());
    });
  }

  testWidgets('a Department Head has the department name as the logo', (
    tester,
  ) async {
    backend.answers['GET /users'] = [
      for (final (code, role) in [
        ('CSE', 'department_head'),
        ('EEE', 'department_head'),
        ('PHARMACYLU', 'department_head'),
        ('BBA', 'faculty'),
      ])
        FakeBackend.user(role, {
          'uid': code,
          'fullName': role == 'faculty' ? 'Tanvir (Hasan)' : 'Head ($code)',
          'departmentCode': code,
        }),
    ];
    await openApp(tester, 'admin');
    await tapText(tester, 'Users');
    for (final logo in ['CSE', 'EEE', 'PHARMACYLU', 'TH']) {
      expect(find.text(logo), findsOneWidget);
    }
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('a faculty member sees the own designation, not "Faculty"', (
    tester,
  ) async {
    await openApp(tester, 'faculty');
    expect(find.text('Lecturer, Computer Science'), findsOneWidget);
    await tester.tap(find.byTooltip('Open menu'));
    await tester.pumpAndSettle();
    expect(find.text('Lecturer'), findsOneWidget);
    await tapText(tester, 'Profile');
    expect(find.text('Lecturer'), findsNWidgets(2));
    expect(find.text('Faculty'), findsNothing);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('a profile without a phone number shows a faded example', (
    tester,
  ) async {
    await openApp(tester, 'department_head');
    AuthRepository.activeUser = UserModel.fromMap(
      FakeBackend.user('department_head', {'phone': null}),
    );
    await tapText(tester, 'Profile');
    expect(find.text('01XXXXXXXXX'), findsOneWidget);

    AuthRepository.activeUser = UserModel.fromMap(
      FakeBackend.user('department_head'),
    );
    await tapText(tester, 'Home');
    await tapText(tester, 'Profile');
    expect(find.text('01XXXXXXXXX'), findsNothing);
    expect(find.text('01712345678'), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('a faculty member sees the phone number of the registration', (
    tester,
  ) async {
    await openApp(tester, 'faculty');
    await tapText(tester, 'Profile');
    expect(find.text('01712345678'), findsOneWidget);
    expect(find.text('01XXXXXXXXX'), findsNothing);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('faculty sees the balance from the backend', (tester) async {
    await openApp(tester, 'faculty');
    expect(find.text('8 of 10'), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('head approves, and the comment goes to the backend', (
    tester,
  ) async {
    backend.addLeave({});
    await openApp(tester, 'department_head');
    await openRoute(tester, AppRoutes.leaveDetails, '1');
    await tester.enterText(find.byType(TextFormField), 'Classes are arranged');
    await tapText(tester, 'Approve Request');
    await tapText(tester, 'Approve');
    expect(backend.sent.single.$1, 'PATCH /leaves/1/forward');
    expect(backend.sent.single.$2, {'comment': 'Classes are arranged'});
    await tester.pumpWidget(const SizedBox());
  });

  for (final role in ['department_head', 'registrar']) {
    testWidgets('$role opens the profile of the applicant', (tester) async {
      backend.addLeave({
        'status': 'forwarded',
        'applicantEmail': 'tanvir@example.com',
        'applicantPhone': '01799999999',
        'applicantOffice': 'Room 402',
      });
      await openApp(tester, role);
      await openRoute(tester, AppRoutes.leaveDetails, '1');
      await tapText(tester, 'View Profile');
      for (final text in [
        'Faculty Profile',
        'Tanvir Hasan',
        'tanvir@example.com',
        '01799999999',
        'Room 402',
      ]) {
        expect(find.text(text), findsOneWidget);
      }
      await tester.pumpWidget(const SizedBox());
    });
  }

  testWidgets('faculty has no profile link on the own request', (tester) async {
    backend.addLeave({});
    await openApp(tester, 'faculty');
    await openRoute(tester, AppRoutes.leaveDetails, '1');
    expect(find.text('View Profile'), findsNothing);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('registrar must write a reason to reject', (tester) async {
    backend.addLeave({'status': 'forwarded'});
    await openApp(tester, 'registrar');
    await openRoute(tester, AppRoutes.leaveDetails, '1');
    await tapText(tester, 'Reject Request');
    await tapText(tester, 'Reject Request');
    expect(backend.sent, isEmpty);
    await tester.enterText(find.byType(TextFormField).last, 'Exam week');
    await tapText(tester, 'Reject Request');
    expect(backend.sent.single.$1, 'PATCH /leaves/1/reject');
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('a decision is not offered to the wrong role', (tester) async {
    backend.addLeave({'status': 'forwarded'});
    await openApp(tester, 'department_head');
    await openRoute(tester, AppRoutes.leaveDetails, '1');
    expect(find.text('Approve Request'), findsNothing);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('an error from the backend is shown', (tester) async {
    backend.addLeave({});
    backend.error = 'This request is already cancelled.';
    await openApp(tester, 'faculty');
    await openRoute(tester, AppRoutes.leaveDetails, '1');
    await tapText(tester, 'Cancel Request');
    await tapText(tester, 'Cancel Request');
    expect(find.text(backend.error!), findsOneWidget);
    expect(backend.sent.single.$1, 'PATCH /leaves/1/cancel');
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('a started approved leave cannot be cancelled', (tester) async {
    backend.addLeave({
      'status': 'approved',
      'startDate': FakeBackend.day(0),
      'endDate': FakeBackend.day(1),
    });
    await openApp(tester, 'faculty');
    await openRoute(tester, AppRoutes.leaveDetails, '1');
    expect(find.text('Cancel Request'), findsNothing);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('admin approves a registration and resets a password', (
    tester,
  ) async {
    backend.answers['GET /users'] = [
      FakeBackend.user('faculty', {'approvalStatus': 'pending'}),
      FakeBackend.user('registrar'),
      FakeBackend.user('faculty', {'uid': 'old', 'departmentCode': 'CSE'}),
    ];
    await openApp(tester, 'admin');
    await openUser(tester, 'faculty');
    await tapText(tester, 'Approve Request');
    await tester.tap(find.text('Approve'));
    await waitForFile(tester);
    expect(backend.sent.last.$1, 'PATCH /users/faculty/approve');

    await openUser(tester, 'old');
    expect(find.text('Lecturer, CSE'), findsOneWidget);
    expect(find.text('Change Department'), findsOneWidget);

    await openUser(tester, 'registrar');
    await tapText(tester, 'Reset Password');
    await tester.enterText(find.byType(TextFormField), 'short');
    await tapText(tester, 'Reset Password');
    expect(backend.sent.length, 1);
    await tester.enterText(find.byType(TextFormField), 'newSecret1');
    await tester.tap(find.text('Reset Password').last);
    await waitForFile(tester);
    expect(backend.sent.last.$1, 'PATCH /users/registrar/password');
    expect(backend.sent.last.$2, {'password': 'newSecret1'});
    await tester.pumpWidget(const SizedBox());
  });

  for (final (role, fullName, designation, title) in [
    (
      'department_head',
      'Department Head (CSE)',
      'Department Head',
      'Department Head of CSE',
    ),
    (
      'registrar',
      'Office of the Registrar',
      'Registrar',
      'Registrar / Dean',
    ),
    (
      'admin',
      'System Administrator',
      'System Administrator',
      'Super Admin',
    ),
  ]) {
    testWidgets('$role adds the own name and designation', (tester) async {
      final office = {
        'fullName': fullName,
        'designation': designation,
        'departmentCode': 'CSE',
        'phone': null,
      };
      await openApp(tester, role);
      AuthRepository.activeUser = UserModel.fromMap(
        FakeBackend.user(role, office),
      );
      await tester.pumpAndSettle();
      expect(find.text(title), findsWidgets);
      await tapText(tester, 'Profile');
      expect(find.text(title), findsOneWidget);
      expect(find.text('Not provided'), findsNWidgets(3));
      expect(find.text('01XXXXXXXXX'), findsOneWidget);
      await tapText(tester, 'Add your name and designation');

      await tapText(tester, 'Save Changes');
      expect(backend.sent, isEmpty);

      backend.answers['PUT /me'] = FakeBackend.user(role, {
        ...office,
        'fullName': 'Dr. Rahim Uddin',
        'designation': 'Professor',
      });
      await tester.enterText(find.byType(TextFormField).at(0), 'Dr. Rahim Uddin');
      await tester.enterText(find.byType(TextFormField).at(1), 'Professor');
      await tapText(tester, 'Save Changes');
      expect(backend.sent.single.$2, {
        'fullName': 'Dr. Rahim Uddin',
        'phone': '',
        'office': '',
        'designation': 'Professor',
      });
      expect(find.text(title), findsOneWidget);
      expect(find.text('Dr. Rahim Uddin'), findsNWidgets(2));
      expect(find.text('Add your name and designation'), findsNothing);

      await tester.tap(find.byIcon(Icons.photo_camera_outlined));
      await tester.pumpAndSettle();
      expect(find.text('Choose from Gallery'), findsOneWidget);
      expect(find.text('Choose from Files or Google Drive'), findsOneWidget);
      await tester.pumpWidget(const SizedBox());
    });
  }

  testWidgets('every other screen opens without an error', (tester) async {
    backend.answers['GET /balances/history'] = [];
    backend.answers['GET /settings'] = {
      'university': {'name': 'Leading University'},
    };
    await openApp(tester, 'admin');
    for (final route in [
      AppRoutes.applyLeave,
      AppRoutes.leaveBalance,
      AppRoutes.notifications,
      AppRoutes.editProfile,
      AppRoutes.settings,
      AppRoutes.help,
      AppRoutes.createStaff,
      AppRoutes.departments,
      AppRoutes.leaveDays,
    ]) {
      await openRoute(tester, route);
      expect(tester.takeException(), isNull, reason: route);
      expect(find.text('Could not load'), findsNothing, reason: route);
    }
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('log out asks first', (tester) async {
    await openApp(tester, 'faculty');
    await tapText(tester, 'Profile');
    await tapText(tester, 'Log Out');
    expect(find.text('Log out of Leavexa?'), findsOneWidget);
    await tapText(tester, 'Cancel');
    expect(find.text('Test faculty'), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
  });
}
