import 'package:flutter/material.dart';

import '../../core/constants/app_colors.dart';
import '../../core/routes/app_routes.dart';
import '../../core/theme/app_typography.dart';
import '../../repositories/auth_repository.dart';
import '../../services/auth_exception.dart';
import '../../services/fcm_service.dart';

/// Shown to a registered faculty member until the Admin approves the account.
class PendingApprovalScreen extends StatefulWidget {
  final AuthRepository? authRepository;

  const PendingApprovalScreen({super.key, this.authRepository});

  @override
  State<PendingApprovalScreen> createState() => _PendingApprovalScreenState();
}

class _PendingApprovalScreenState extends State<PendingApprovalScreen> {
  late final AuthRepository _authRepository =
      widget.authRepository ?? AuthRepository();
  bool _isBusy = false;

  @override
  void initState() {
    super.initState();
    // A notification tells when the Admin has decided
    _authRepository.startPush();
    FcmService.received.addListener(_checkAgain);
  }

  @override
  void dispose() {
    FcmService.received.removeListener(_checkAgain);
    super.dispose();
  }

  Future<void> _checkAgain() async {
    if (_isBusy) return;
    setState(() => _isBusy = true);
    try {
      final user = await _authRepository.restoreSession();
      if (!mounted) return;
      ScaffoldMessenger.of(context).clearSnackBars();
      _goTo(user == null ? AppRoutes.login : AppRoutes.facultyDashboard);
    } on AuthException catch (e) {
      if (!mounted) return;
      setState(() => _isBusy = false);
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(e.message)));
      final canStay =
          e.code == AuthErrorCode.pendingApproval ||
          e.code == AuthErrorCode.networkError;
      if (!canStay) _goTo(AppRoutes.login);
    }
  }

  Future<void> _logout() async {
    setState(() => _isBusy = true);
    try {
      await _authRepository.logout();
    } finally {
      if (mounted) _goTo(AppRoutes.login);
    }
  }

  void _goTo(String route) =>
      Navigator.pushNamedAndRemoveUntil(context, route, (_) => false);

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        title: const Text('Pending Approval'),
        titleTextStyle: AppTypography.inter(
          fontSize: 18,
          fontWeight: FontWeight.w600,
          color: Colors.white,
        ),
        centerTitle: false,
        backgroundColor: AppColors.primary,
        foregroundColor: Colors.white,
        elevation: 0,
        automaticallyImplyLeading: false,
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 32, 20, 20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                'Your account is pending admin approval.',
                style: AppTypography.bodyMedium(
                  fontSize: 18,
                  color: AppColors.textPrimary,
                  fontWeight: FontWeight.w600,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                'You can use Leavexa after the Admin approves your account.',
                style: AppTypography.bodyMedium(
                  fontSize: 14.5,
                  color: AppColors.textSecondary,
                  fontWeight: FontWeight.w400,
                ),
              ),
              const SizedBox(height: 28),
              FilledButton(
                onPressed: _isBusy ? null : _checkAgain,
                style: FilledButton.styleFrom(
                  backgroundColor: AppColors.primary,
                  minimumSize: const Size.fromHeight(48),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
                child: const Text('Check again'),
              ),
              const SizedBox(height: 8),
              TextButton(
                onPressed: _isBusy ? null : _logout,
                style: TextButton.styleFrom(
                  foregroundColor: AppColors.primary,
                  minimumSize: const Size.fromHeight(48),
                ),
                child: const Text('Log Out'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
