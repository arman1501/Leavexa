// ─────────────────────────────────────────────────────────────────────────────
//  auth_service.dart  –  Firebase Authentication + profile verification
// ─────────────────────────────────────────────────────────────────────────────

import 'dart:async';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:google_sign_in/google_sign_in.dart';

import '../core/constants/app_constants.dart';
import '../core/constants/app_strings.dart';
import '../models/registration_state.dart';
import '../models/user_model.dart';
import '../repositories/user_repository.dart';
import 'auth_exception.dart';

class AuthService {
  FirebaseAuth? _auth;
  UserRepository? _userRepository;

  /// Abstraction for Google Sign-In so tests can substitute a fake.
  /// In production this talks to [GoogleSignIn.instance].
  final GoogleSignInAdapter _googleAdapter;

  AuthService({
    FirebaseAuth? auth,
    UserRepository? userRepository,
    GoogleSignInAdapter? googleSignInAdapter,
  }) : _auth = auth,
       _userRepository = userRepository,
       _googleAdapter =
           googleSignInAdapter ?? const _DefaultGoogleSignInAdapter();

  FirebaseAuth get _firebaseAuth => _auth ??= FirebaseAuth.instance;
  UserRepository get _userRepo => _userRepository ??= UserRepository();

  // ── Accessors ───────────────────────────────────────────────────────────

  /// The currently signed-in Firebase user (null if signed out).
  User? get currentUser => _firebaseAuth.currentUser;

  /// UID shortcut.
  String? get currentUid => _firebaseAuth.currentUser?.uid;

  /// The profile of the signed-in user.
  Future<UserModel?> getCurrentProfile() => _userRepo.getMyProfile();

  /// Real-time auth state (sign-in / sign-out events).
  Stream<User?> get authStateChanges => _firebaseAuth.authStateChanges();

  // ── Email / Password Sign-In ────────────────────────────────────────────

  /// Signs in with Firebase, then loads the profile from the backend.
  Future<UserModel> loginAndGetProfile({
    required String email,
    required String password,
  }) async {
    // 1. Firebase authentication
    final UserCredential credential;
    try {
      credential = await _firebaseAuth
          .signInWithEmailAndPassword(
            email: email.trim(),
            password: password,
          )
          .timeout(
            const Duration(seconds: 15),
            onTimeout: () => throw const AuthException(
              code: AuthErrorCode.networkError,
              message:
                  'Connection timed out. Please check your internet connection.',
            ),
          );
    } on FirebaseAuthException catch (e) {
      throw _mapFirebaseException(e);
    } on TimeoutException {
      throw const AuthException(
        code: AuthErrorCode.networkError,
        message: 'Connection timed out. Please check your internet connection.',
      );
    }

    final firebaseUser = credential.user;
    if (firebaseUser == null) {
      throw const AuthException(
        code: AuthErrorCode.unknown,
        message: 'Authentication failed. Please try again.',
      );
    }

    // 2. Load and check the profile
    return _verifyProfile();
  }

  // ── Faculty Registration ────────────────────────────────────────────────

  /// Creates the Firebase account and saves the profile through the backend.
  ///
  /// A new email must be verified first, so the first call sends the link and
  /// throws [AuthErrorCode.emailNotVerified]. The second call, without a
  /// [password], saves the profile. A Google email is already verified.
  Future<void> registerFaculty({
    required String fullName,
    required String employeeId,
    required String email,
    required String phone,
    required String departmentId,
    required String designation,
    String? password,
    void Function(RegistrationState state)? onStateChanged,
  }) async {
    void show(RegistrationStep step, String message) =>
        onStateChanged?.call(RegistrationState(step: step, message: message));

    try {
      show(RegistrationStep.validating, 'Validating form details...');
      final cleanEmail = email.trim().toLowerCase();
      final cleanId = employeeId.trim().toUpperCase();
      _checkRegistration(
        fullName: fullName.trim(),
        employeeId: cleanId,
        email: cleanEmail,
        departmentId: departmentId,
        password: password,
      );

      if (password != null) {
        show(RegistrationStep.creatingAuth, 'Creating secure credentials...');
        await _createFirebaseAccount(cleanEmail, password);
      }
      await _checkEmailVerified(sendLink: password != null);

      show(RegistrationStep.creatingProfile, 'Saving faculty profile...');
      await _userRepo.registerFaculty(
        fullName: fullName.trim(),
        employeeId: cleanId,
        phone: phone.trim(),
        departmentId: departmentId,
        designation: designation.trim(),
      );

      show(
        RegistrationStep.completed,
        'Registration successful! Your account is pending admin approval.',
      );
    } on AuthException catch (e) {
      final canRetry = e.code == AuthErrorCode.networkError ||
          e.code == AuthErrorCode.tooManyRequests;
      onStateChanged?.call(RegistrationState(
        step: canRetry
            ? RegistrationStep.recoverableFailure
            : RegistrationStep.permanentFailure,
        message: e.message,
        errorCode: e.code,
        isRecoverable: canRetry,
      ));
      rethrow;
    }
  }

  Future<void> _checkEmailVerified({required bool sendLink}) async {
    try {
      await _firebaseAuth.currentUser?.reload();
      final user = _firebaseAuth.currentUser;
      if (user == null) {
        throw const AuthException(
          code: AuthErrorCode.userNotFound,
          message: 'Please log in again to finish your registration.',
        );
      }
      if (!user.emailVerified) {
        if (sendLink) await user.sendEmailVerification();
        throw const AuthException(
          code: AuthErrorCode.emailNotVerified,
          message: 'Please open the link we sent to your email first.',
        );
      }
      // The old token still says that the email is not verified
      await user.getIdToken(true);
    } on FirebaseAuthException catch (e) {
      throw _mapFirebaseException(e);
    }
  }

  Future<void> resendVerificationEmail() async {
    try {
      await _firebaseAuth.currentUser?.sendEmailVerification();
    } on FirebaseAuthException catch (e) {
      throw _mapFirebaseException(e);
    }
  }

  void _checkRegistration({
    required String fullName,
    required String employeeId,
    required String email,
    required String departmentId,
    String? password,
  }) {
    Never fail(String code, String message) =>
        throw AuthException(code: code, message: message);

    if (fullName.length < 2 || fullName.length > 100) {
      fail(
        AuthErrorCode.invalidCredentials,
        'Full name must be between 2 and 100 characters.',
      );
    }
    if (employeeId.length < 3 || employeeId.length > 30) {
      fail(
        AuthErrorCode.invalidEmployeeId,
        'Employee ID must be between 3 and 30 characters.',
      );
    }
    if (!RegExp(r'^[A-Z0-9\-_]+$').hasMatch(employeeId)) {
      fail(
        AuthErrorCode.invalidEmployeeId,
        'Employee ID can only contain letters, numbers, hyphens, and underscores.',
      );
    }
    if (!RegExp(r'^[\w.+-]+@[\w-]+(\.[\w-]+)*\.[a-z]{2,}$').hasMatch(email)) {
      fail(
        AuthErrorCode.invalidCredentials,
        'Please enter a valid email address.',
      );
    }
    if (AppConstants.isReservedStaffEmail(email)) {
      fail(
        AuthErrorCode.invalidCredentials,
        'This email is reserved for administrative staff and cannot be used for faculty registration.',
      );
    }
    if (password != null && password.length < 8) {
      fail(
        AuthErrorCode.weakPassword,
        'Password must be at least 8 characters.',
      );
    }
    if (departmentId.isEmpty) {
      fail(
        AuthErrorCode.invalidDepartment,
        'Please select a valid department.',
      );
    }
  }

  Future<void> _createFirebaseAccount(String email, String password) async {
    try {
      await _firebaseAuth.createUserWithEmailAndPassword(
        email: email,
        password: password,
      );
    } on FirebaseAuthException catch (e) {
      if (e.code != 'email-already-in-use') throw _mapFirebaseException(e);
      await _resumeRegistration(email, password);
    }
  }

  /// Continues a registration that stopped before the profile was saved.
  Future<void> _resumeRegistration(String email, String password) async {
    const emailInUse = AuthException(
      code: AuthErrorCode.emailAlreadyInUse,
      message: 'This email is already registered.',
    );
    try {
      await _firebaseAuth.signInWithEmailAndPassword(
        email: email,
        password: password,
      );
    } on FirebaseAuthException {
      throw emailInUse;
    }
    if (await _userRepo.getMyProfile() != null) {
      await _firebaseAuth.signOut();
      throw emailInUse;
    }
  }

  // ── Google Sign-In ──────────────────────────────────────────────────────

  /// Signs in with Google and loads the profile from the backend.
  ///
  /// A new Google user has no profile yet, so this throws
  /// [AuthErrorCode.googleNoAccount] and the login screen opens registration.
  Future<UserModel> signInWithGoogle() async {
    // 1. Authenticate with Google and get an OAuthCredential
    final OAuthCredential oauthCredential;
    try {
      oauthCredential = await _googleAdapter.authenticateAndGetCredential();
    } on AuthException {
      rethrow;
    } catch (e) {
      throw const AuthException(
        code: AuthErrorCode.googleSignInFailed,
        message: 'Google Sign-In failed. Please try again.',
      );
    }

    // 2. Firebase sign-in with Google credential
    final UserCredential firebaseCredential;
    try {
      firebaseCredential = await _firebaseAuth.signInWithCredential(
        oauthCredential,
      );
    } on FirebaseAuthException catch (e) {
      throw _mapFirebaseException(e);
    }

    final firebaseUser = firebaseCredential.user;
    if (firebaseUser == null) {
      throw const AuthException(
        code: AuthErrorCode.unknown,
        message: 'Google authentication failed.',
      );
    }

    // 3. Load the profile. A new user stays signed in to finish registration.
    return _verifyProfile(isGoogleSignIn: true);
  }

  // ── Password Reset ──────────────────────────────────────────────────────

  Future<void> sendPasswordReset(String email) async {
    // These addresses are only examples, so no email is sent to them
    if (AppConstants.isReservedStaffEmail(email)) {
      throw const AuthException(
        code: AuthErrorCode.unauthorizedInstitutionalAccount,
        message: 'Please ask the Admin to reset the password of this account.',
      );
    }
    try {
      await _firebaseAuth.sendPasswordResetEmail(email: email.trim());
    } on FirebaseAuthException catch (e) {
      if (e.code == 'user-not-found') {
        // Industry-standard enumeration protection: do not reveal whether
        // the email address exists in the system.
        return;
      }
      throw _mapFirebaseException(e);
    }
  }

  // ── Change Password ─────────────────────────────────────────────────────

  /// Re-authenticates the signed-in email/password user, then sets a new
  /// password. A wrong current password surfaces as a clear message.
  Future<void> changePassword({
    required String currentPassword,
    required String newPassword,
  }) async {
    final user = _firebaseAuth.currentUser;
    final email = user?.email;
    if (user == null || email == null || email.isEmpty) {
      throw const AuthException(
        code: AuthErrorCode.userNotFound,
        message: 'You must be signed in to change your password.',
      );
    }
    try {
      final credential = EmailAuthProvider.credential(
        email: email,
        password: currentPassword,
      );
      await user.reauthenticateWithCredential(credential);
      await user.updatePassword(newPassword);
    } on FirebaseAuthException catch (e) {
      if (e.code == 'wrong-password' ||
          e.code == 'invalid-credential' ||
          e.code == 'INVALID_LOGIN_CREDENTIALS') {
        throw const AuthException(
          code: AuthErrorCode.invalidCredentials,
          message: 'Current password is incorrect.',
        );
      }
      throw _mapFirebaseException(e);
    }
  }

  // ── Logout ──────────────────────────────────────────────────────────────

  /// Signs out of Firebase Auth **and** Google Sign-In (if active).
  Future<void> signOut() async {
    // Sign out of Google first (best-effort)
    try {
      await _googleAdapter.signOut().timeout(const Duration(seconds: 5));
    } catch (_) {
      // Don't block sign-out if Google SDK errors
    }

    await _firebaseAuth.signOut();
  }

  // ── Session Restore (for Splash) ────────────────────────────────────────

  /// Checks the signed-in user again when the app opens.
  /// Returns `null` if no user is signed in.
  Future<UserModel?> restoreSession() async {
    final firebaseUser = _firebaseAuth.currentUser;
    if (firebaseUser == null) return null;

    try {
      await firebaseUser.reload();
    } on FirebaseAuthException catch (e) {
      if (e.code == 'user-disabled') {
        await signOut();
        throw const AuthException(
          code: AuthErrorCode.accountInactive,
          message: 'Your account has been deactivated.',
        );
      }
      if (e.code == 'user-not-found' ||
          e.code == 'user-token-expired' ||
          e.code == 'invalid-user-token') {
        await signOut();
        throw const AuthException(
          code: AuthErrorCode.invalidCredentials,
          message: 'Invalid email or password.',
        );
      }
    } catch (_) {
      // Without internet the next call shows the error
    }

    return _verifyProfile();
  }

  // ═════════════════════════════════════════════════════════════════════════
  //  Private helpers
  // ═════════════════════════════════════════════════════════════════════════

  /// Loads the profile from the backend and checks it.
  ///
  /// The user is signed out when the account may not be used. A pending user,
  /// a user without internet and a user who has not finished registration stay
  /// signed in.
  Future<UserModel> _verifyProfile({bool isGoogleSignIn = false}) async {
    final UserModel? profile;
    try {
      profile = await _userRepo.getMyProfile();
    } on AuthException catch (e) {
      if (e.code != AuthErrorCode.networkError) await signOut();
      rethrow;
    }

    if (profile == null) {
      throw AuthException(
        code: isGoogleSignIn
            ? AuthErrorCode.googleNoAccount
            : AuthErrorCode.missingProfile,
        message: isGoogleSignIn
            ? 'No account found for this Google identity. Please register first.'
            : 'Please finish your registration.',
      );
    }

    try {
      _checkProfile(profile);
      return profile;
    } on AuthException catch (e) {
      if (e.code != AuthErrorCode.pendingApproval) await signOut();
      rethrow;
    }
  }

  /// The role comes from MySQL, and the backend checks it again in every call.
  void _checkProfile(UserModel profile) {
    if (!AppStrings.allRoles.contains(profile.role)) {
      throw const AuthException(
        code: AuthErrorCode.invalidRole,
        message: 'Your account role or department configuration is invalid.',
      );
    }
    if (profile.isRejected) {
      throw const AuthException(
        code: AuthErrorCode.accountRejected,
        message:
            'Your account has been rejected. '
            'Please contact the administrator.',
      );
    }
    if (!profile.isActive) {
      throw const AuthException(
        code: AuthErrorCode.accountInactive,
        message: 'Your account has been deactivated.',
      );
    }
    if (profile.isPending) {
      throw const AuthException(
        code: AuthErrorCode.pendingApproval,
        message: 'Your account is pending approval.',
      );
    }
  }

  /// Maps a [FirebaseAuthException] to our typed [AuthException].
  AuthException _mapFirebaseException(FirebaseAuthException e) {
    switch (e.code) {
      case 'user-not-found':
      case 'wrong-password':
      case 'invalid-credential':
      case 'INVALID_LOGIN_CREDENTIALS':
        return const AuthException(
          code: AuthErrorCode.invalidCredentials,
          message: 'Invalid email or password.',
        );
      case 'email-already-in-use':
        return const AuthException(
          code: AuthErrorCode.emailAlreadyInUse,
          message: 'This email is already registered.',
        );
      case 'weak-password':
        return const AuthException(
          code: AuthErrorCode.weakPassword,
          message: 'Password must be at least 8 characters.',
        );
      case 'too-many-requests':
        return const AuthException(
          code: AuthErrorCode.tooManyRequests,
          message: 'Too many attempts. Please wait a moment and try again.',
        );
      case 'network-request-failed':
        return const AuthException(
          code: AuthErrorCode.networkError,
          message: 'Network error. Please check your connection.',
        );
      case 'invalid-email':
        return const AuthException(
          code: AuthErrorCode.invalidCredentials,
          message: 'Invalid email or password.',
        );
      case 'user-disabled':
        return const AuthException(
          code: AuthErrorCode.accountInactive,
          message: 'Your account has been deactivated.',
        );
      case 'account-exists-with-different-credential':
      case 'credential-already-in-use':
        return const AuthException(
          code: AuthErrorCode.credentialAlreadyInUse,
          message:
              'An account already exists with this email using a different sign-in method.',
        );
      default:
        return AuthException(
          code: AuthErrorCode.unknown,
          message: e.message ?? 'An unexpected error occurred.',
        );
    }
  }
}

// ═════════════════════════════════════════════════════════════════════════════
//  Google Sign-In Adapter
//  Wraps google_sign_in 7.x API behind a simple interface so tests can
//  substitute a fake without depending on the concrete GoogleSignIn singleton.
// ═════════════════════════════════════════════════════════════════════════════

/// Seam that isolates the google_sign_in 7.x SDK calls.
abstract class GoogleSignInAdapter {
  const GoogleSignInAdapter();

  /// Triggers the interactive Google sign-in flow and returns an
  /// [OAuthCredential] that can be passed to
  /// `FirebaseAuth.signInWithCredential`.
  ///
  /// Throws [AuthException] on cancellation or failure.
  Future<OAuthCredential> authenticateAndGetCredential();

  /// Signs the user out of Google (best-effort).
  Future<void> signOut();
}

/// Production adapter that talks to [GoogleSignIn.instance].
class _DefaultGoogleSignInAdapter extends GoogleSignInAdapter {
  const _DefaultGoogleSignInAdapter();

  static bool _initialized = false;

  Future<void> _ensureInitialized() async {
    if (_initialized) return;
    try {
      await GoogleSignIn.instance.initialize();
      _initialized = true;
    } catch (_) {
      // Best-effort initialization
      _initialized = true;
    }
  }

  @override
  Future<OAuthCredential> authenticateAndGetCredential() async {
    await _ensureInitialized();

    final GoogleSignInAccount account;
    try {
      account = await GoogleSignIn.instance.authenticate();
    } on GoogleSignInException catch (e) {
      if (e.code == GoogleSignInExceptionCode.canceled ||
          e.code == GoogleSignInExceptionCode.interrupted) {
        throw const AuthException(
          code: AuthErrorCode.googleSignInCancelled,
          message: 'Google Sign-In was cancelled.',
        );
      }
      throw AuthException(
        code: AuthErrorCode.googleSignInFailed,
        message: 'Google Sign-In failed: ${e.description ?? e.code.name}',
      );
    } catch (e) {
      throw const AuthException(
        code: AuthErrorCode.googleSignInFailed,
        message: 'Google Sign-In failed. Please try again.',
      );
    }

    final idToken = account.authentication.idToken;
    if (idToken == null || idToken.isEmpty) {
      throw const AuthException(
        code: AuthErrorCode.missingIdToken,
        message: 'Google authentication failed: ID token is missing.',
      );
    }

    return GoogleAuthProvider.credential(idToken: idToken);
  }

  @override
  Future<void> signOut() async {
    await GoogleSignIn.instance.signOut();
  }
}
