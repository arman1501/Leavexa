import 'package:flutter/material.dart';

import '../../core/routes/app_routes.dart';
import '../../repositories/auth_repository.dart';
import '../../widgets/app_widgets.dart';

/// Asks first, then signs out and opens the login screen.
Future<void> logout(
  BuildContext context, {
  AuthRepository? authRepository,
}) async {
  final isSure = await confirm(
    context,
    title: 'Log out of Leavexa?',
    message: 'You will need to log in again to see your account.',
    action: 'Log Out',
    isDanger: true,
  );
  if (!isSure || !context.mounted) return;

  final navigator = Navigator.of(context);
  try {
    await (authRepository ?? AuthRepository()).logout();
    navigator.pushNamedAndRemoveUntil(AppRoutes.login, (_) => false);
  } catch (e) {
    if (context.mounted) showMessage(context, 'Failed to log out: $e');
  }
}
