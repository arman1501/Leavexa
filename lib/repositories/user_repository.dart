import 'dart:io';

import '../models/activity_model.dart';
import '../models/department_model.dart';
import '../models/user_model.dart';
import '../services/api_client.dart';
import '../services/auth_exception.dart';
import '../services/storage_service.dart';

/// Profiles, users and departments from the backend.
class UserRepository {
  final ApiClient _api;

  UserRepository({ApiClient? api}) : _api = api ?? ApiClient();

  // ── My profile ───────────────────────────────────────────────────────────

  /// The signed-in user's profile, or null if not registered yet.
  Future<UserModel?> getMyProfile() async {
    try {
      return UserModel.fromMap(await _api.get('/me'));
    } on ApiException catch (e) {
      if (e.statusCode == 404) return null;
      throw _toAuthException(e);
    }
  }

  /// Saves a new faculty member. The backend sets the role and status.
  Future<void> registerFaculty({
    required String fullName,
    required String employeeId,
    required String phone,
    required String departmentId,
    required String designation,
  }) async {
    try {
      await _api.post('/register', {
        'fullName': fullName,
        'employeeId': employeeId,
        'phone': phone,
        'departmentId': departmentId,
        'designation': designation,
      });
    } on ApiException catch (e) {
      throw _toAuthException(e);
    }
  }

  AuthException _toAuthException(ApiException e) => AuthException(
    code: e.isNetworkError ? AuthErrorCode.networkError : AuthErrorCode.unknown,
    message: e.message,
  );

  Future<UserModel> updateMyProfile({
    required String fullName,
    required String phone,
    required String office,
    String? designation,
  }) async => UserModel.fromMap(
    await _api.put('/me', {
      'fullName': fullName,
      'phone': phone,
      'office': office,
      'designation': ?designation,
    }),
  );

  Future<UserModel> savePhoto(File photo) async => UserModel.fromMap(
    await _api.put('/me/photo', {
      'file': await StorageService.readPhoto(photo),
    }),
  );

  Future<UserModel> removePhoto() async =>
      UserModel.fromMap(await _api.delete('/me/photo'));

  // ── Users ────────────────────────────────────────────────────────────────

  /// Admin gets every user. A Department Head gets the own faculty members.
  Future<List<UserModel>> getUsers() async {
    final list = await _api.get('/users') as List;
    return [for (final item in list) UserModel.fromMap(item)];
  }

  Future<void> approveFaculty(String uid, String comment) =>
      _api.patch('/users/$uid/approve', {'comment': comment});

  Future<void> rejectFaculty(String uid, String reason) =>
      _api.patch('/users/$uid/reject', {'reason': reason});

  Future<void> setUserActive(String uid, bool isActive) =>
      _api.patch('/users/$uid/status', {'isActive': isActive});

  Future<void> changeDepartment(String uid, String departmentId) =>
      _api.patch('/users/$uid/department', {'departmentId': departmentId});

  Future<void> resetPassword(String uid, String password) =>
      _api.patch('/users/$uid/password', {'password': password});

  Future<void> changeStaffEmail(String uid, String email) =>
      _api.patch('/users/$uid/email', {'email': email});

  Future<void> createStaffAccount({
    required String email,
    required String password,
    required String fullName,
    required String employeeId,
    required String role,
    String? departmentId,
    String? designation,
    String? phone,
  }) => _api.post('/users/staff', {
    'email': email,
    'password': password,
    'fullName': fullName,
    'employeeId': employeeId,
    'role': role,
    'departmentId': departmentId,
    'designation': designation,
    'phone': phone,
  });

  /// Admin: the latest 200 actions of all users.
  Future<List<ActivityModel>> getActivityLog() async {
    final list = await _api.get('/audit-logs') as List;
    return [for (final item in list) ActivityModel.fromMap(item)];
  }

  // ── Departments ──────────────────────────────────────────────────────────

  Future<List<DepartmentModel>> getDepartments() async {
    final list = await _api.get('/departments') as List;
    return [for (final item in list) DepartmentModel.fromMap(item)];
  }

  /// Adds a department, or changes it when [id] is given.
  Future<void> saveDepartment({
    String? id,
    required String name,
    required String shortCode,
  }) {
    final body = {'name': name, 'shortCode': shortCode};
    return id == null
        ? _api.post('/departments', body)
        : _api.put('/departments/$id', body);
  }
}
