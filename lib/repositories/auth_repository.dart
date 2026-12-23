// ─────────────────────────────────────────────────────────────────────────────
//  auth_repository.dart  –  Abstraction layer over AuthService
// ─────────────────────────────────────────────────────────────────────────────

import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../models/registration_state.dart';
import '../models/user_model.dart';
import '../services/auth_service.dart';
import '../services/fcm_service.dart';

class AuthRepository {
  AuthService? _authService;
  FcmService? _fcmService;

  /// The signed-in user. Screens listen to it, so a new photo or name shows
  /// everywhere at once.
  static final ValueNotifier<UserModel?> activeUserNotifier = ValueNotifier(
    null,
  );
  static UserModel? get activeUser => activeUserNotifier.value;
  static set activeUser(UserModel? user) => activeUserNotifier.value = user;

  AuthRepository({AuthService? authService, FcmService? fcmService})
    : _authService = authService,
      _fcmService = fcmService;

  AuthService get _service => _authService ??= AuthService();
  FcmService get _fcm => _fcmService ??= FcmService();

  Future<UserModel?> getCurrentUserProfile() async {
    if (activeUser == null && currentUserId != null) {
      activeUser = await _service.getCurrentProfile();
    }
    return activeUser;
  }

  /// Re-authenticates with the current password and sets a new one.
  Future<void> changePassword({
    required String currentPassword,
    required String newPassword,
  }) => _service.changePassword(
    currentPassword: currentPassword,
    newPassword: newPassword,
  );

  // ── Push Notification Preference ────────────────────────────────────────

  static const String pushPreferenceKey = 'leavexa_push_notifications_enabled';

  /// Whether push notifications are enabled on this device (default: true).
  Future<bool> isPushNotificationsEnabled() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      return prefs.getBool(pushPreferenceKey) ?? true;
    } catch (_) {
      return true;
    }
  }

  /// Persists the device preference and registers / removes this device's
  /// push token for the signed-in user.
  Future<void> setPushNotificationsEnabled(bool enabled) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(pushPreferenceKey, enabled);
    final uid = currentUserId ?? activeUser?.uid;
    if (uid == null) return;
    if (enabled) {
      await _fcm.initialize();
    } else {
      await _fcm.disable();
    }
  }

  /// Asks for permission and saves this phone, unless the user turned it off.
  Future<void> startPush() async {
    try {
      if (await isPushNotificationsEnabled()) {
        await _fcm.initialize();
      }
    } catch (_) {}
  }

  // ── Login ───────────────────────────────────────────────────────────────

  /// Firebase sign-in and the profile from MySQL.
  /// Returns the validated [UserModel] ready for role-based routing.
  Future<UserModel> loginAndGetProfile({
    required String email,
    required String password,
  }) async {
    final user = await _service.loginAndGetProfile(
      email: email,
      password: password,
    );
    activeUser = user;
    await startPush();
    return user;
  }

  // ── Google Sign-In ──────────────────────────────────────────────────────

  /// Google authentication + profile verification.
  /// Throws if the user has not registered yet.
  Future<UserModel> signInWithGoogle() async {
    final user = await _service.signInWithGoogle();
    activeUser = user;
    await startPush();
    return user;
  }

  // ── Registration ────────────────────────────────────────────────────────

  /// See [AuthService.registerFaculty].
  Future<void> registerFaculty({
    required String fullName,
    required String employeeId,
    required String email,
    required String phone,
    required String departmentId,
    required String designation,
    String? password,
    void Function(RegistrationState state)? onStateChanged,
  }) => _service.registerFaculty(
    fullName: fullName,
    employeeId: employeeId,
    email: email,
    phone: phone,
    departmentId: departmentId,
    designation: designation,
    password: password,
    onStateChanged: onStateChanged,
  );

  Future<void> resendVerificationEmail() => _service.resendVerificationEmail();

  // ── Password Reset ──────────────────────────────────────────────────────

  Future<void> forgotPassword(String email) =>
      _service.sendPasswordReset(email);

  // ── Logout ──────────────────────────────────────────────────────────────

  /// Signs out of Firebase Auth **and** Google Sign-In.
  Future<void> logout() async {
    final uid = currentUserId ?? activeUser?.uid;
    if (uid != null) {
      try {
        await _fcm.disable().timeout(const Duration(seconds: 5));
      } catch (_) {}
    }
    await _service.signOut();
    activeUser = null;
  }

  // ── Session ─────────────────────────────────────────────────────────────

  /// Restores the session for the currently signed-in user.
  /// Returns `null` if no user is signed in.
  Future<UserModel?> restoreSession() async {
    final user = await _service.restoreSession();
    activeUser = user;
    if (user != null) {
      await startPush();
    }
    return user;
  }

  // ── Auth State ──────────────────────────────────────────────────────────

  /// Current Firebase UID (null if signed out or uninitialized).
  String? get currentUserId {
    try {
      return _service.currentUid;
    } catch (_) {
      return null;
    }
  }

  /// Current Firebase user object.
  User? get currentUser {
    try {
      return _service.currentUser;
    } catch (_) {
      return null;
    }
  }

  /// Real-time authentication state stream.
  Stream<User?> get authStateChanges => _service.authStateChanges;
}
