import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:leavexa/repositories/user_repository.dart';
import 'package:leavexa/services/api_client.dart';
import 'package:leavexa/services/auth_exception.dart';

void main() {
  ApiClient clientWith(MockClientHandler handler) =>
      ApiClient(httpClient: MockClient(handler), getToken: () async => 'token1');

  test('sends the Firebase token and returns the data part', () async {
    late http.Request sent;
    final api = clientWith((request) async {
      sent = request;
      return http.Response('{"data": {"ok": true}}', 200);
    });

    expect(await api.get('/me'), {'ok': true});
    expect(sent.headers['Authorization'], 'Bearer token1');
    expect(sent.url.path, '/api/me');
  });

  test('getMyProfile returns null for a user who has not registered', () async {
    final repo = UserRepository(
      api: clientWith((_) async => http.Response('{"error": "x"}', 404)),
    );
    expect(await repo.getMyProfile(), isNull);
  });

  test('getMyProfile reads the profile sent by the backend', () async {
    final repo = UserRepository(
      api: clientWith(
        (_) async => http.Response(
          '{"data": {"uid": "u1", "email": "a@b.com", "fullName": "A B", '
          '"employeeId": "E1", "departmentId": "dept_cse", "role": "faculty", '
          '"approvalStatus": "pending", "isActive": true, '
          '"createdAt": "2026-12-23T10:00:00.000Z"}}',
          200,
        ),
      ),
    );
    final user = await repo.getMyProfile();
    expect(user!.approvalStatus, 'pending');
    expect(user.departmentId, 'dept_cse');
  });

  test('shows the backend message when registration is refused', () async {
    final repo = UserRepository(
      api: clientWith(
        (_) async => http.Response(
          '{"error": "This Employee ID is already registered."}',
          409,
        ),
      ),
    );
    expect(
      repo.registerFaculty(
        fullName: 'A B',
        employeeId: 'E1',
        phone: '01700000000',
        departmentId: 'dept_cse',
        designation: 'Lecturer',
      ),
      throwsA(
        isA<AuthException>().having(
          (e) => e.message,
          'message',
          'This Employee ID is already registered.',
        ),
      ),
    );
  });

  test('no connection becomes a network error', () async {
    final repo = UserRepository(
      api: clientWith((_) => throw http.ClientException('offline')),
    );
    expect(
      repo.getMyProfile(),
      throwsA(
        isA<AuthException>().having(
          (e) => e.code,
          'code',
          AuthErrorCode.networkError,
        ),
      ),
    );
  });
}
