import 'package:flutter/material.dart';

import '../../core/theme/app_palette.dart';
import '../../core/utils/format.dart';
import '../../core/utils/validators.dart';
import '../../models/department_model.dart';
import '../../models/user_model.dart';
import '../../repositories/auth_repository.dart';
import '../../repositories/user_repository.dart';
import '../../services/university_info_service.dart';
import '../../widgets/app_avatar.dart';
import '../../widgets/app_widgets.dart';

typedef _Data = ({
  UserModel user,
  List<DepartmentModel> departments,
  bool isInDirectory,
});

/// Admin: one user. A new registration is approved or rejected here.
class UserDetailsScreen extends StatelessWidget {
  final String? uid;
  final UserRepository? userRepository;

  const UserDetailsScreen({super.key, this.uid, this.userRepository});

  Future<_Data> _load(UserRepository repository, String uid) async {
    final users = await repository.getUsers();
    final user = users.firstWhere((item) => item.uid == uid);
    return (
      user: user,
      departments: await repository.getDepartments(),
      isInDirectory: UniversityInfoService.isInDirectory(
        await UniversityInfoService().getDirectory(),
        user.fullName,
        user.departmentId,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final repository = userRepository ?? UserRepository();
    final id = uid ?? ModalRoute.of(context)!.settings.arguments! as String;
    return Loader(
      load: () => _load(repository, id),
      frame: (child) => AppPage(title: 'User Details', child: child),
      builder: (data, reload) =>
          _UserDetails(data: data, repository: repository, reload: reload),
    );
  }
}

class _UserDetails extends StatefulWidget {
  final _Data data;
  final UserRepository repository;
  final Future<void> Function() reload;

  const _UserDetails({
    required this.data,
    required this.repository,
    required this.reload,
  });

  @override
  State<_UserDetails> createState() => _UserDetailsState();
}

class _UserDetailsState extends State<_UserDetails> {
  static const _rejectReasons = [
    'Incomplete documentation',
    'Unverified academic credentials',
    'NID / Identity mismatch',
    'Department criteria not satisfied',
  ];

  final _comment = TextEditingController();
  bool _isBusy = false;

  @override
  void dispose() {
    _comment.dispose();
    super.dispose();
  }

  UserModel get _user => widget.data.user;
  UserRepository get _repository => widget.repository;

  Future<void> _run(Future<void> Function() action, String done) async {
    setState(() => _isBusy = true);
    try {
      await action();
      await widget.reload();
      if (mounted) showMessage(context, done);
    } catch (e) {
      if (mounted) showMessage(context, '$e');
    } finally {
      if (mounted) setState(() => _isBusy = false);
    }
  }

  /// Opens a form and reloads the user after it was saved.
  Future<void> _edit({
    required String title,
    required String message,
    required List<Widget> Function(StateSetter setState) fields,
    required String action,
    required Future<void> Function() onSubmit,
    required String done,
    bool isDanger = false,
  }) async {
    final isDone = await showFormSheet(
      context,
      title: title,
      message: message,
      fields: fields,
      action: action,
      isDanger: isDanger,
      onSubmit: onSubmit,
    );
    if (isDone) await _run(() async {}, done);
  }

  Future<void> _approve() async {
    final isSure = await confirm(
      context,
      title: 'Approve this registration?',
      message: '${_user.fullName} can log in to Leavexa after this.',
      action: 'Approve',
    );
    if (isSure) {
      await _run(
        () => _repository.approveFaculty(_user.uid, _comment.text.trim()),
        'Registration approved.',
      );
    }
  }

  Future<void> _reject() {
    String? reason;
    return _edit(
      title: 'Reject Registration',
      message: '${_user.fullName} will see your reason.',
      fields: (setState) => [
        SelectField<String>(
          label: 'Reason',
          value: reason,
          options: {for (final item in _rejectReasons) item: item},
          validator: (value) => value == null ? 'Select a reason' : null,
          onChanged: (value) => reason = value,
        ),
        AppTextField(
          label: 'Comment (optional)',
          controller: _comment,
          maxLines: 2,
          capitalization: TextCapitalization.sentences,
        ),
      ],
      action: 'Reject',
      isDanger: true,
      onSubmit: () => _repository.rejectFaculty(
        _user.uid,
        [
          reason!,
          if (_comment.text.trim().isNotEmpty) _comment.text.trim(),
        ].join('. '),
      ),
      done: 'Registration rejected.',
    );
  }

  Future<void> _changeDepartment() {
    String? departmentId = _user.departmentId;
    return _edit(
      title: 'Change Department',
      message: 'New leave requests go to the Head of the new department.',
      fields: (setState) => [
        SelectField<String>(
          label: 'Department',
          value: departmentId,
          options: {
            for (final item in widget.data.departments) item.id: item.name,
          },
          onChanged: (value) => departmentId = value,
        ),
      ],
      action: 'Save',
      onSubmit: () => _repository.changeDepartment(_user.uid, departmentId!),
      done: 'Department changed.',
    );
  }

  Future<void> _resetPassword() {
    final password = TextEditingController();
    return _edit(
      title: 'Reset Password',
      message:
          'Set a new password for ${_user.fullName} and tell it to them. '
          'Nobody can see the old password.',
      fields: (_) => [
        PasswordField(
          label: 'New password',
          controller: password,
          validator: Validators.password,
        ),
      ],
      action: 'Reset Password',
      onSubmit: () => _repository.resetPassword(_user.uid, password.text),
      done: 'Password changed. Old logins are closed.',
    );
  }

  Future<void> _changeEmail() {
    final email = TextEditingController(text: _user.email);
    return _edit(
      title: 'Change Login Email',
      message: '${_user.fullName} will log in with the new email.',
      fields: (_) => [
        AppTextField(
          label: 'Email address',
          controller: email,
          keyboardType: TextInputType.emailAddress,
          validator: Validators.email,
        ),
      ],
      action: 'Save',
      onSubmit: () => _repository.changeStaffEmail(
        _user.uid,
        email.text.trim().toLowerCase(),
      ),
      done: 'Email changed.',
    );
  }

  Future<void> _setActive(bool isActive) async {
    final isSure = await confirm(
      context,
      title: isActive ? 'Activate this account?' : 'Deactivate this account?',
      message: isActive
          ? '${_user.fullName} can log in again.'
          : '${_user.fullName} cannot use Leavexa until you activate the '
                'account again. No data is deleted.',
      action: isActive ? 'Activate' : 'Deactivate',
      isDanger: !isActive,
    );
    if (isSure) {
      await _run(
        () => _repository.setUserActive(_user.uid, isActive),
        isActive ? 'Account activated.' : 'Account deactivated.',
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final palette = AppPalette.of(context);
    final isMe = _user.uid == AuthRepository.activeUser?.uid;

    return AppPage(
      title: _user.isPending ? 'Review Registration' : 'User Details',
      buttons: [
        if (_user.isPending)
          AppButton(
            'Reject Request',
            look: ButtonLook.danger,
            onPressed: _isBusy ? null : _reject,
          ),
        if (!_user.isApproved)
          AppButton('Approve Request', isBusy: _isBusy, onPressed: _approve),
      ],
      child: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          Row(
            crossAxisAlignment: _user.isPending
                ? CrossAxisAlignment.start
                : CrossAxisAlignment.center,
            children: [
              if (!_user.isPending) ...[
                AppAvatar.user(_user, size: 56),
                const SizedBox(width: 14),
              ],
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      _user.fullName,
                      style: TextStyle(
                        fontSize: 21,
                        fontWeight: FontWeight.w700,
                        color: palette.text,
                      ),
                    ),
                    Text(
                      [
                        _user.designation.isEmpty
                            ? _user.roleName
                            : _user.designation,
                        if (_user.departmentCode.isNotEmpty)
                          _user.departmentCode,
                      ].join(', '),
                      style: TextStyle(fontSize: 14, color: palette.sub),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 10),
              StatusText(
                _user.isApproved
                    ? (_user.isActive ? 'active' : 'inactive')
                    : _user.approvalStatus,
              ),
            ],
          ),
          const SizedBox(height: 18),
          DetailRows({
            if (!_user.isPending) 'Role': _user.roleName,
            'Employee ID': _user.employeeId,
            'Email': _user.email,
            'Phone': _user.phone ?? '',
            if (_user.office?.isNotEmpty ?? false) 'Office': _user.office!,
            if (_user.departmentName.isNotEmpty)
              'Department': _user.departmentName,
            if (_user.isFaculty) 'Applied on': formatDate(_user.createdAt),
          }),
          if (_user.isFaculty && !_user.isApproved)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 16),
              child: _directoryNote(palette),
            ),
          if (_user.isPending)
            AppTextField(
              label: 'Comment (optional)',
              controller: _comment,
              hint: 'Write a comment for the applicant',
              maxLines: 3,
              capitalization: TextCapitalization.sentences,
            ),
          if (_user.isApproved && !_isBusy) ...[
            const SizedBox(height: 8),
            if (_user.isFaculty)
              MenuRow(
                icon: Icons.apartment,
                label: 'Change Department',
                onTap: _changeDepartment,
              ),
            if (!_user.isFaculty)
              MenuRow(
                icon: Icons.alternate_email,
                label: 'Change Login Email',
                onTap: _changeEmail,
              ),
            MenuRow(
              icon: Icons.lock_reset,
              label: 'Reset Password',
              onTap: _resetPassword,
            ),
            if (!isMe)
              MenuRow(
                icon: _user.isActive ? Icons.block : Icons.check_circle_outline,
                label: _user.isActive
                    ? 'Deactivate Account'
                    : 'Activate Account',
                isDanger: _user.isActive,
                onTap: () => _setActive(!_user.isActive),
              ),
          ],
        ],
      ),
    );
  }

  Widget _directoryNote(AppPalette palette) {
    final isFound = widget.data.isInDirectory;
    return Row(
      children: [
        Icon(
          isFound ? Icons.verified_outlined : Icons.help_outline,
          color: isFound ? palette.approved.$2 : palette.pending.$2,
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                isFound
                    ? 'Found in the university directory'
                    : 'Not found in the university directory',
                style: TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w500,
                  color: palette.text,
                ),
              ),
              Text(
                isFound
                    ? 'Name and department match'
                    : 'Check the name and Employee ID before you approve',
                style: TextStyle(fontSize: 13, color: palette.sub),
              ),
            ],
          ),
        ),
      ],
    );
  }
}
