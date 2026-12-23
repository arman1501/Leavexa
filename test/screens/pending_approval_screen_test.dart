import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:leavexa/core/routes/app_routes.dart';
import 'package:leavexa/models/user_model.dart';
import 'package:leavexa/repositories/auth_repository.dart';
import 'package:leavexa/screens/auth/pending_approval_screen.dart';
import 'package:leavexa/screens/auth/register_screen.dart';
import 'package:leavexa/services/auth_exception.dart';

class _FakeAuthRepository extends AuthRepository {
  AuthException? error;
  bool loggedOut = false;

  @override
  Future<UserModel?> restoreSession() async {
    if (error != null) throw error!;
    return UserModel(
      uid: 'u1',
      email: 'a@b.com',
      fullName: 'A B',
      employeeId: 'E1',
      departmentId: 'dept_cse',
      departmentName: 'CSE',
      designation: 'Lecturer',
      role: 'faculty',
      createdAt: DateTime(2026),
    );
  }

  @override
  Future<void> logout() async => loggedOut = true;
}

class _FakeUser extends Fake implements User {
  @override
  String? get displayName => 'Google Teacher';
  @override
  String? get email => 'teacher@gmail.com';
}

void main() {
  late _FakeAuthRepository repo;
  setUp(() => repo = _FakeAuthRepository());

  Future<void> pump(WidgetTester tester, Widget screen) async {
    tester.view.physicalSize = const Size(1200, 2400);
    tester.view.devicePixelRatio = 2;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        home: screen,
        routes: {
          AppRoutes.login: (_) => const Scaffold(body: Text('Login page')),
          AppRoutes.facultyDashboard: (_) =>
              const Scaffold(body: Text('Dashboard page')),
        },
      ),
    );
    await tester.pumpAndSettle();
  }

  testWidgets('stays here while the account is still pending', (tester) async {
    repo.error = const AuthException(
      code: AuthErrorCode.pendingApproval,
      message: 'Your account is pending approval.',
    );
    await pump(tester, PendingApprovalScreen(authRepository: repo));
    await tester.tap(find.text('Check again'));
    await tester.pumpAndSettle();
    expect(find.text('Pending Approval'), findsOneWidget);
    expect(find.text('Your account is pending approval.'), findsOneWidget);
  });

  testWidgets('opens the dashboard after approval', (tester) async {
    await pump(tester, PendingApprovalScreen(authRepository: repo));
    await tester.tap(find.text('Check again'));
    await tester.pumpAndSettle();
    expect(find.text('Dashboard page'), findsOneWidget);
  });

  testWidgets('a rejected account goes to login', (tester) async {
    repo.error = const AuthException(
      code: AuthErrorCode.accountRejected,
      message: 'Rejected',
    );
    await pump(tester, PendingApprovalScreen(authRepository: repo));
    await tester.tap(find.text('Check again'));
    await tester.pumpAndSettle();
    expect(find.text('Login page'), findsOneWidget);
  });

  testWidgets('Log Out ends the session', (tester) async {
    await pump(tester, PendingApprovalScreen(authRepository: repo));
    await tester.tap(find.text('Log Out'));
    await tester.pumpAndSettle();
    expect(repo.loggedOut, isTrue);
    expect(find.text('Login page'), findsOneWidget);
  });

  testWidgets('Google user registers without a password; back logs out', (
    tester,
  ) async {
    await pump(
      tester,
      Builder(
        builder: (context) => TextButton(
          onPressed: () => Navigator.push(
            context,
            MaterialPageRoute(
              builder: (_) =>
                  RegisterScreen(authRepository: repo, signedInUser: _FakeUser()),
            ),
          ),
          child: const Text('open'),
        ),
      ),
    );
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
    expect(find.text('Google Teacher'), findsOneWidget);
    expect(find.text('teacher@gmail.com'), findsOneWidget);
    expect(find.text('Confirm Password'), findsNothing);

    tester.state<NavigatorState>(find.byType(Navigator)).pop();
    await tester.pumpAndSettle();
    expect(repo.loggedOut, isTrue);
  });
}
