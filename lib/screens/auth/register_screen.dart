import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:firebase_auth/firebase_auth.dart';

import '../../core/constants/app_constants.dart';
import '../../core/routes/app_routes.dart';
import '../../core/theme/app_typography.dart';
import '../../core/utils/validators.dart';
import '../../models/registration_state.dart';
import '../../repositories/auth_repository.dart';
import '../../repositories/user_repository.dart';
import '../../services/auth_exception.dart';
import 'verify_email_screen.dart';

// ─────────────────────────────────────────────────────────────────────────────
//  Leavexa – Register Screen
//  Pixel-perfect implementation matching the reference UI
// ─────────────────────────────────────────────────────────────────────────────

class RegisterScreen extends StatefulWidget {
  final AuthRepository? authRepository;
  final UserRepository? userRepository;

  /// Set when the user is already signed in but has no profile yet: a new
  /// Google user, or someone who stopped before opening the email link. The
  /// email is fixed and no password is needed.
  final User? signedInUser;

  const RegisterScreen({
    super.key,
    this.authRepository,
    this.userRepository,
    this.signedInUser,
  });

  @override
  State<RegisterScreen> createState() => _RegisterScreenState();
}

class _RegisterScreenState extends State<RegisterScreen>
    with SingleTickerProviderStateMixin {
  final _formKey = GlobalKey<FormState>();

  // Controllers
  final _nameCtrl = TextEditingController();
  final _empIdCtrl = TextEditingController();
  final _emailCtrl = TextEditingController();
  final _phoneCtrl = TextEditingController();
  final _passCtrl = TextEditingController();
  final _confirmPassCtrl = TextEditingController();

  late final AuthRepository _authRepository =
      widget.authRepository ?? AuthRepository();

  // Dropdown states
  String? _selectedDept;
  String? _selectedDesignation;

  // Toggle states
  bool _obscurePass = true;
  bool _obscureConfirmPass = true;
  bool _agreeTerms = false;
  bool _isLoading = false;
  RegistrationState _regState = const RegistrationState();

  late final AnimationController _fadeCtrl;
  late final Animation<double> _fade;
  late final Animation<Offset> _rise;

  Map<String, String> _departments = AppConstants.departments;

  final List<String> _designations = [
    'Associate Professor',
    'Assistant Professor',
    'Lecturer',
    'Adjunct Lecturer',
  ];

  @override
  void initState() {
    super.initState();
    _fadeCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 600),
    );
    _fade = CurvedAnimation(parent: _fadeCtrl, curve: Curves.easeOut);
    _rise = Tween<Offset>(
      begin: const Offset(0, 0.05),
      end: Offset.zero,
    ).animate(CurvedAnimation(parent: _fadeCtrl, curve: Curves.easeOutCubic));
    _fadeCtrl.forward();
    _nameCtrl.text = widget.signedInUser?.displayName ?? '';
    _emailCtrl.text = widget.signedInUser?.email ?? '';
    _loadDepartments();
  }

  Future<void> _loadDepartments() async {
    try {
      final repository = widget.userRepository ?? UserRepository();
      final departments = {
        for (final item in await repository.getDepartments()) item.id: item.name,
      };
      if (departments.isEmpty || !mounted) return;
      setState(() {
        _departments = departments;
        if (!departments.containsKey(_selectedDept)) _selectedDept = null;
      });
    } catch (_) {
      // Keep the built-in list when the server cannot be reached
    }
  }

  @override
  void dispose() {
    _fadeCtrl.dispose();
    _nameCtrl.dispose();
    _empIdCtrl.dispose();
    _emailCtrl.dispose();
    _phoneCtrl.dispose();
    _passCtrl.dispose();
    _confirmPassCtrl.dispose();
    super.dispose();
  }

  /// Without a password the account exists already, only the profile is saved.
  Future<void> _register(String? password) => _authRepository.registerFaculty(
    fullName: _nameCtrl.text.trim(),
    employeeId: _empIdCtrl.text.trim().toUpperCase(),
    email: _emailCtrl.text.trim(),
    phone: _phoneCtrl.text.trim(),
    departmentId: _selectedDept!,
    designation: _selectedDesignation!,
    password: password,
    onStateChanged: (state) {
      if (mounted) setState(() => _regState = state);
    },
  );

  Future<void> _onRegister() async {
    if (_isLoading || _regState.isLoading) return;

    if (!_agreeTerms) {
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          const SnackBar(
            content: Text('Please agree to the Terms & Privacy Policy'),
            backgroundColor: Color(0xFFDC2626),
          ),
        );
      return;
    }

    if (!_formKey.currentState!.validate()) return;

    if (_selectedDept == null || _selectedDesignation == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Please select your department and designation'),
          backgroundColor: Color(0xFFDC2626),
        ),
      );
      return;
    }

    setState(() {
      _isLoading = true;
      _regState = const RegistrationState(
        step: RegistrationStep.validating,
        message: 'Validating form details...',
      );
    });

    try {
      await _register(widget.signedInUser == null ? _passCtrl.text : null);

      if (!mounted) return;

      setState(() {
        _regState = const RegistrationState(
          step: RegistrationStep.completed,
          message:
              'Registration successful! Your account is pending admin approval.',
        );
      });

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Registration successful! Your account is pending admin approval.',
          ),
          backgroundColor: Color(0xFF1B4332),
        ),
      );

      await Future.delayed(const Duration(seconds: 2));
      if (!mounted) return;
      Navigator.pushNamedAndRemoveUntil(
        context,
        AppRoutes.pendingApproval,
        (_) => false,
      );
    } on AuthException catch (e) {
      if (!mounted) return;
      if (e.code == AuthErrorCode.emailNotVerified) {
        setState(() => _regState = const RegistrationState());
        Navigator.push(
          context,
          MaterialPageRoute(
            builder: (_) => VerifyEmailScreen(
              email: _emailCtrl.text.trim(),
              onContinue: () => _register(null),
              authRepository: _authRepository,
            ),
          ),
        );
        return;
      }
      final isRecoverable = e.code == AuthErrorCode.networkError;
      setState(() {
        _regState = RegistrationState(
          step: isRecoverable
              ? RegistrationStep.recoverableFailure
              : RegistrationStep.permanentFailure,
          message: e.message,
          errorCode: e.code,
          isRecoverable: isRecoverable,
        );
      });
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(e.message),
          backgroundColor: const Color(0xFFDC2626),
        ),
      );
    } catch (e) {
      if (!mounted) return;
      final message = 'Registration failed: $e';
      setState(() {
        _regState = RegistrationState(
          step: RegistrationStep.recoverableFailure,
          message: message,
          isRecoverable: true,
        );
      });
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(message),
          backgroundColor: const Color(0xFFDC2626),
        ),
      );
    } finally {
      if (mounted) {
        setState(() => _isLoading = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final bottom = MediaQuery.of(context).padding.bottom;
    final viewInsetsBottom = MediaQuery.of(context).viewInsets.bottom;

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: const SystemUiOverlayStyle(
        statusBarColor: Colors.transparent,
        statusBarIconBrightness: Brightness.dark,
        statusBarBrightness: Brightness.light,
        systemNavigationBarColor: Colors.white,
        systemNavigationBarIconBrightness: Brightness.dark,
      ),
      child: Scaffold(
        resizeToAvoidBottomInset: false,
        backgroundColor: const Color(0xFFFFFFFF),
        body: PopScope(
          onPopInvokedWithResult: (didPop, _) {
            // Going back before finishing ends the session
            if (didPop && widget.signedInUser != null) _authRepository.logout();
          },
          child: Stack(
          children: [
            // ── MAIN FORM CONTENT ────────────────────────────────────────────
            SafeArea(
              child: SingleChildScrollView(
                physics: const ClampingScrollPhysics(),
                padding: EdgeInsets.only(
                  left: 24,
                  right: 24,
                  bottom: viewInsetsBottom + bottom + 16,
                ),
                child: FadeTransition(
                  opacity: _fade,
                  child: SlideTransition(
                    position: _rise,
                    child: Form(
                      key: _formKey,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.center,
                        children: [
                          const SizedBox(height: 40),

                          // ── HEADING & SUBTITLE ──────────────────────────────
                          Text(
                            'Create Your Account',
                            style: AppTypography.screenTitle(
                              fontSize: 24,
                              fontWeight: FontWeight.w600,
                              color: const Color(0xFF0F172A),
                              letterSpacing: -0.3,
                            ),
                          ),

                          const SizedBox(height: 4),

                          Text(
                            'Register as Faculty',
                            style: AppTypography.bodyMedium(
                              fontSize: 14,
                              fontWeight: FontWeight.w400,
                              color: const Color(0xFF64748B),
                            ),
                          ),

                          const SizedBox(height: 16),

                          // ── FULL NAME ───────────────────────────────────────
                          _InputField(
                            controller: _nameCtrl,
                            hint: 'Full Name',
                            prefixIcon: Icons.person_outline_rounded,
                            validator: (v) => v == null || v.trim().isEmpty
                                ? 'Please enter your full name'
                                : null,
                          ),

                          const SizedBox(height: 8),

                          // ── EMPLOYEE ID ─────────────────────────────────────
                          _InputField(
                            controller: _empIdCtrl,
                            hint: 'Employee ID',
                            prefixIcon: Icons.badge_outlined,
                            textCapitalization: TextCapitalization.characters,
                            inputFormatters: [
                              FilteringTextInputFormatter.allow(
                                RegExp(r'[a-zA-Z0-9_\-]'),
                              ),
                            ],
                            validator: (v) {
                              if (v == null || v.trim().isEmpty) {
                                return 'Please enter your employee ID';
                              }
                              if (v.trim().length < 3) {
                                return 'Employee ID must be at least 3 characters';
                              }
                              if (v.trim().length > 30) {
                                return 'Employee ID must not exceed 30 characters';
                              }
                              return null;
                            },
                          ),

                          const SizedBox(height: 8),

                          // ── UNIVERSITY EMAIL ────────────────────────────────
                          _InputField(
                            controller: _emailCtrl,
                            hint: 'University Email',
                            readOnly: widget.signedInUser != null,
                            prefixIcon: Icons.email_outlined,
                            keyboardType: TextInputType.emailAddress,
                            validator: (v) {
                              if (v == null || v.trim().isEmpty) {
                                return 'Please enter your university email';
                              }
                              return Validators.facultyEmail(v);
                            },
                          ),

                          const SizedBox(height: 8),

                          // ── PHONE NUMBER ────────────────────────────────────
                          _InputField(
                            controller: _phoneCtrl,
                            hint: 'Phone Number',
                            prefixIcon: Icons.phone_outlined,
                            keyboardType: TextInputType.phone,
                            inputFormatters: Validators.phoneInput,
                            validator: (v) => v == null || v.isEmpty
                                ? 'Please enter your phone number'
                                : Validators.phone(v),
                          ),

                          const SizedBox(height: 8),

                          // ── DEPARTMENT DROPDOWN ─────────────────────────────
                          _DropdownField(
                            hint: 'Department',
                            prefixIcon: Icons.account_balance_outlined,
                            value: _selectedDept,
                            items: _departments,
                            onChanged: (val) =>
                                setState(() => _selectedDept = val),
                          ),

                          const SizedBox(height: 8),

                          // ── DESIGNATION DROPDOWN ────────────────────
                          _DropdownField(
                            hint: 'Designation',
                            prefixIcon: Icons.work_outline_rounded,
                            value: _selectedDesignation,
                            items: {for (final item in _designations) item: item},
                            onChanged: (val) =>
                                setState(() => _selectedDesignation = val),
                          ),

                          const SizedBox(height: 8),

                          if (widget.signedInUser == null) ...[
                            // ── PASSWORD ────────────────────────────────
                            _InputField(
                              controller: _passCtrl,
                              hint: 'Password',
                              prefixIcon: Icons.lock_outline_rounded,
                              obscureText: _obscurePass,
                              suffixIcon: GestureDetector(
                                onTap: () =>
                                    setState(() => _obscurePass = !_obscurePass),
                                child: Icon(
                                  _obscurePass
                                      ? Icons.visibility_off_outlined
                                      : Icons.visibility_outlined,
                                  size: 20,
                                  color: const Color(0xFF94A3B8),
                                ),
                              ),
                              validator: (v) {
                                if (v == null || v.isEmpty) {
                                  return 'Please enter a password';
                                }
                                if (v.length < 8) {
                                  return 'Password must be at least 8 characters.';
                                }
                                return null;
                              },
                            ),

                            const SizedBox(height: 8),

                            // ── CONFIRM PASSWORD ────────────────────────
                            _InputField(
                              controller: _confirmPassCtrl,
                              hint: 'Confirm Password',
                              prefixIcon: Icons.lock_outline_rounded,
                              obscureText: _obscureConfirmPass,
                              suffixIcon: GestureDetector(
                                onTap: () => setState(
                                  () =>
                                      _obscureConfirmPass = !_obscureConfirmPass,
                                ),
                                child: Icon(
                                  _obscureConfirmPass
                                      ? Icons.visibility_off_outlined
                                      : Icons.visibility_outlined,
                                  size: 20,
                                  color: const Color(0xFF94A3B8),
                                ),
                              ),
                              validator: (v) {
                                if (v == null || v.isEmpty) {
                                  return 'Please confirm your password';
                                }
                                if (v != _passCtrl.text) {
                                  return 'Passwords do not match';
                                }
                                return null;
                              },
                            ),
                          ],

                          const SizedBox(height: 12),

                          // ── TERMS & PRIVACY POLICY CHECKBOX ─────────
                          Row(
                            children: [
                              SizedBox(
                                width: 20,
                                height: 20,
                                child: Checkbox(
                                  value: _agreeTerms,
                                  onChanged: (v) =>
                                      setState(() => _agreeTerms = v ?? false),
                                  activeColor: const Color(0xFF1B4332),
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(4),
                                  ),
                                  side: const BorderSide(
                                    color: Color(0xFF94A3B8),
                                    width: 1.5,
                                  ),
                                  materialTapTargetSize:
                                      MaterialTapTargetSize.shrinkWrap,
                                ),
                              ),
                              const SizedBox(width: 10),
                              Expanded(
                                child: GestureDetector(
                                  onTap: () => setState(
                                    () => _agreeTerms = !_agreeTerms,
                                  ),
                                  child: RichText(
                                    text: TextSpan(
                                      style: AppTypography.bodySmall(
                                        fontSize: 13,
                                        color: const Color(0xFF64748B),
                                      ),
                                      children: [
                                        const TextSpan(text: 'I agree to the '),
                                        TextSpan(
                                          text: 'Terms & Privacy Policy',
                                          style: AppTypography.labelMedium(
                                            fontSize: 13,
                                            fontWeight: FontWeight.w600,
                                            color: const Color(0xFF1B4332),
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                              ),
                            ],
                          ),

                          const SizedBox(height: 38),

                          // ── CREATE ACCOUNT BUTTON ───────────────────
                          _RegisterButton(
                            isEnabled: _agreeTerms,
                            isLoading: _isLoading,
                            onTap: _onRegister,
                          ),

                          const SizedBox(height: 26),

                          // ── LOGIN LINK ──────────────────────────────
                          Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Text(
                                'Already have an account? ',
                                style: AppTypography.bodySmall(
                                  fontSize: 13.5,
                                  color: const Color(0xFF64748B),
                                ),
                              ),
                              GestureDetector(
                                onTap: () => Navigator.pop(context),
                                child: Text(
                                  'Login',
                                  style: AppTypography.labelMedium(
                                    fontSize: 13.5,
                                    fontWeight: FontWeight.w600,
                                    color: const Color(0xFF1B4332),
                                  ),
                                ),
                              ),
                            ],
                          ),

                          const SizedBox(height: 16),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
        ),
      ),
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
//  Reusable Input Field
// ─────────────────────────────────────────────────────────────────────────────
class _InputField extends StatelessWidget {
  final TextEditingController controller;
  final String hint;
  final IconData prefixIcon;
  final bool obscureText;
  final Widget? suffixIcon;
  final bool readOnly;
  final TextInputType keyboardType;
  final String? Function(String?)? validator;

  final List<TextInputFormatter>? inputFormatters;
  final TextCapitalization textCapitalization;

  const _InputField({
    required this.controller,
    required this.hint,
    required this.prefixIcon,
    this.obscureText = false,
    this.suffixIcon,
    this.readOnly = false,
    this.keyboardType = TextInputType.text,
    this.inputFormatters,
    this.textCapitalization = TextCapitalization.none,
    this.validator,
  });

  @override
  Widget build(BuildContext context) {
    return TextFormField(
      controller: controller,
      obscureText: obscureText,
      readOnly: readOnly,
      keyboardType: keyboardType,
      inputFormatters: inputFormatters,
      textCapitalization: textCapitalization,
      validator: validator,
      style: AppTypography.bodyMedium(
        fontSize: 14.5,
        color: const Color(0xFF0F172A),
        fontWeight: FontWeight.w400,
      ),
      decoration: InputDecoration(
        hintText: hint,
        hintStyle: AppTypography.bodyMedium(
          fontSize: 14.5,
          color: const Color(0xFF94A3B8),
          fontWeight: FontWeight.w400,
        ),
        prefixIcon: Padding(
          padding: const EdgeInsets.only(left: 16, right: 12),
          child: Icon(prefixIcon, size: 20, color: const Color(0xFF94A3B8)),
        ),
        prefixIconConstraints: const BoxConstraints(minWidth: 0, minHeight: 0),
        suffixIcon: suffixIcon != null
            ? Padding(
                padding: const EdgeInsets.only(right: 14),
                child: suffixIcon,
              )
            : null,
        suffixIconConstraints: const BoxConstraints(minWidth: 0, minHeight: 0),
        filled: true,
        fillColor: const Color(0xFFF8FAFC),
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 16,
          vertical: 16,
        ),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: BorderSide.none,
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: const BorderSide(color: Color(0xFFE2E8F0), width: 1),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: const BorderSide(color: Color(0xFF1B4332), width: 1.5),
        ),
        errorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: const BorderSide(color: Color(0xFFDC2626), width: 1),
        ),
        focusedErrorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: const BorderSide(color: Color(0xFFDC2626), width: 1.5),
        ),
      ),
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
//  Reusable Dropdown Field
// ─────────────────────────────────────────────────────────────────────────────
class _DropdownField extends StatelessWidget {
  final String hint;
  final IconData prefixIcon;
  final String? value;
  final Map<String, String> items;
  final ValueChanged<String?> onChanged;

  const _DropdownField({
    required this.hint,
    required this.prefixIcon,
    required this.value,
    required this.items,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    return DropdownButtonFormField<String>(
      isExpanded: true,
      initialValue: value,
      onChanged: onChanged,
      icon: const Icon(
        Icons.keyboard_arrow_down_rounded,
        color: Color(0xFF94A3B8),
        size: 22,
      ),
      dropdownColor: Colors.white,
      style: AppTypography.bodyMedium(
        fontSize: 14.5,
        color: const Color(0xFF0F172A),
        fontWeight: FontWeight.w400,
      ),
      decoration: InputDecoration(
        hintText: hint,
        hintStyle: AppTypography.bodyMedium(
          fontSize: 14.5,
          color: const Color(0xFF94A3B8),
          fontWeight: FontWeight.w400,
        ),
        prefixIcon: Padding(
          padding: const EdgeInsets.only(left: 16, right: 12),
          child: Icon(prefixIcon, size: 20, color: const Color(0xFF94A3B8)),
        ),
        prefixIconConstraints: const BoxConstraints(minWidth: 0, minHeight: 0),
        filled: true,
        fillColor: const Color(0xFFF8FAFC),
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 16,
          vertical: 16,
        ),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: BorderSide.none,
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: const BorderSide(color: Color(0xFFE2E8F0), width: 1),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: const BorderSide(color: Color(0xFF1B4332), width: 1.5),
        ),
      ),
      items: [
        for (final MapEntry(:key, :value) in items.entries)
          DropdownMenuItem(
            value: key,
            child: Text(value, overflow: TextOverflow.ellipsis),
          ),
      ],
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
//  Register Button with press-scale animation, faded until the terms are ticked
// ─────────────────────────────────────────────────────────────────────────────
class _RegisterButton extends StatefulWidget {
  final bool isEnabled;
  final bool isLoading;
  final VoidCallback onTap;
  const _RegisterButton({
    required this.isEnabled,
    required this.isLoading,
    required this.onTap,
  });

  @override
  State<_RegisterButton> createState() => _RegisterButtonState();
}

class _RegisterButtonState extends State<_RegisterButton>
    with SingleTickerProviderStateMixin {
  late final AnimationController _ctrl = AnimationController(
    vsync: this,
    lowerBound: 0.96,
    upperBound: 1.0,
    value: 1.0,
    duration: const Duration(milliseconds: 100),
  );

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTapDown: (_) => _ctrl.reverse(),
      onTapUp: (_) {
        _ctrl.forward();
        if (!widget.isLoading) widget.onTap();
      },
      onTapCancel: () => _ctrl.forward(),
      child: ScaleTransition(
        scale: _ctrl,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 200),
          height: 56,
          width: double.infinity,
          decoration: BoxDecoration(
            color: const Color(
              0xFF1B4332,
            ).withValues(alpha: widget.isEnabled ? 1 : 0.35),
            borderRadius: BorderRadius.circular(14),
          ),
          child: Center(
            child: widget.isLoading
                ? const SizedBox(
                    width: 22,
                    height: 22,
                    child: CircularProgressIndicator(
                      color: Colors.white,
                      strokeWidth: 2.5,
                    ),
                  )
                : Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        'Create Account',
                        style: AppTypography.button(
                          fontSize: 16,
                          fontWeight: widget.isEnabled
                              ? FontWeight.w700
                              : FontWeight.w500,
                          color: Colors.white,
                          letterSpacing: 0.3,
                        ),
                      ),
                      const SizedBox(width: 8),
                      const Icon(
                        Icons.arrow_forward_rounded,
                        color: Colors.white,
                        size: 18,
                      ),
                    ],
                  ),
          ),
        ),
      ),
    );
  }
}
