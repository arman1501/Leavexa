import 'package:flutter/material.dart';

import '../../core/constants/app_colors.dart';
import '../../core/routes/app_routes.dart';
import '../../core/theme/app_typography.dart';
import '../../repositories/auth_repository.dart';
import '../../services/auth_exception.dart';
import '../../widgets/app_widgets.dart';

/// Registration waits here until the link in the email was opened.
class VerifyEmailScreen extends StatefulWidget {
  final String email;
  final Future<void> Function() onContinue;
  final AuthRepository authRepository;

  const VerifyEmailScreen({
    super.key,
    required this.email,
    required this.onContinue,
    required this.authRepository,
  });

  @override
  State<VerifyEmailScreen> createState() => _VerifyEmailScreenState();
}

class _VerifyEmailScreenState extends State<VerifyEmailScreen> {
  bool _isBusy = false;

  Future<void> _run(Future<void> Function() action) async {
    setState(() => _isBusy = true);
    try {
      await action();
    } on AuthException catch (e) {
      _show(e.message);
    } catch (e) {
      _show('$e');
    } finally {
      if (mounted) setState(() => _isBusy = false);
    }
  }

  void _show(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(SnackBar(content: Text(message)));
  }

  Future<void> _continue() => _run(() async {
    await widget.onContinue();
    if (!mounted) return;
    Navigator.pushNamedAndRemoveUntil(
      context,
      AppRoutes.pendingApproval,
      (_) => false,
    );
  });

  Future<void> _resend() => _run(() async {
    await widget.authRepository.resendVerificationEmail();
    _show('A new link was sent.');
  });

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: const AppTopBar('Verify Email'),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 32, 20, 20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                'Open the link in your email.',
                style: AppTypography.bodyMedium(
                  fontSize: 18,
                  color: AppColors.textPrimary,
                  fontWeight: FontWeight.w600,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                'We sent a link to ${widget.email}. Open it, then come back '
                'here and continue. Check the spam folder too.',
                style: AppTypography.bodyMedium(
                  fontSize: 14.5,
                  color: AppColors.textSecondary,
                  fontWeight: FontWeight.w400,
                ),
              ),
              const SizedBox(height: 28),
              FilledButton(
                onPressed: _isBusy ? null : _continue,
                style: FilledButton.styleFrom(
                  backgroundColor: AppColors.primary,
                  minimumSize: const Size.fromHeight(48),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
                child: const Text('Continue'),
              ),
              const SizedBox(height: 8),
              TextButton(
                onPressed: _isBusy ? null : _resend,
                style: TextButton.styleFrom(
                  foregroundColor: AppColors.primary,
                  minimumSize: const Size.fromHeight(48),
                ),
                child: const Text('Send the link again'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
