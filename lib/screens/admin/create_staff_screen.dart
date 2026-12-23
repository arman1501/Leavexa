import 'package:flutter/material.dart';

import '../../core/utils/validators.dart';
import '../../models/department_model.dart';
import '../../repositories/user_repository.dart';
import '../../widgets/app_widgets.dart';

/// Admin: a login for a new Department Head or Registrar.
class CreateStaffScreen extends StatefulWidget {
  final UserRepository? userRepository;

  const CreateStaffScreen({super.key, this.userRepository});

  @override
  State<CreateStaffScreen> createState() => _CreateStaffScreenState();
}

class _CreateStaffScreenState extends State<CreateStaffScreen> {
  late final _repository = widget.userRepository ?? UserRepository();
  final _form = GlobalKey<FormState>();
  final _name = TextEditingController();
  final _employeeId = TextEditingController();
  final _email = TextEditingController();
  final _phone = TextEditingController();
  final _designation = TextEditingController();
  final _password = TextEditingController();
  String _role = 'department_head';
  String? _departmentId;
  bool _isBusy = false;

  @override
  void dispose() {
    for (final controller in [
      _name,
      _employeeId,
      _email,
      _phone,
      _designation,
      _password,
    ]) {
      controller.dispose();
    }
    super.dispose();
  }

  String? _textOrNull(TextEditingController controller) =>
      controller.text.trim().isEmpty ? null : controller.text.trim();

  Future<void> _save() async {
    if (!_form.currentState!.validate()) return;
    setState(() => _isBusy = true);
    try {
      await _repository.createStaffAccount(
        email: _email.text.trim().toLowerCase(),
        password: _password.text,
        fullName: _name.text.trim(),
        employeeId: _employeeId.text.trim().toUpperCase(),
        role: _role,
        departmentId: _role == 'department_head' ? _departmentId : null,
        designation: _textOrNull(_designation),
        phone: _textOrNull(_phone),
      );
      if (!mounted) return;
      showMessage(context, 'Account created.');
      Navigator.pop(context);
    } catch (e) {
      if (!mounted) return;
      setState(() => _isBusy = false);
      showMessage(context, '$e');
    }
  }

  @override
  Widget build(BuildContext context) => Loader<List<DepartmentModel>>(
    load: _repository.getDepartments,
    frame: (child) => AppPage(title: 'Create Staff Account', child: child),
    builder: (departments, _) => AppPage(
      title: 'Create Staff Account',
      isFirstButtonSmall: true,
      buttons: [
        AppButton(
          'Cancel',
          look: ButtonLook.outlined,
          onPressed: _isBusy ? null : () => Navigator.pop(context),
        ),
        AppButton('Create Account', isBusy: _isBusy, onPressed: _save),
      ],
      child: Form(
        key: _form,
        child: ListView(
          padding: const EdgeInsets.all(20),
          children: [
            for (final field in [
              SelectField<String>(
                label: 'Role',
                value: _role,
                options: const {
                  'department_head': 'Department Head',
                  'registrar': 'Registrar / Dean',
                },
                onChanged: (value) => setState(() => _role = value!),
              ),
              AppTextField(
                label: 'Full name',
                controller: _name,
                validator: Validators.fullName,
                capitalization: TextCapitalization.words,
              ),
              AppTextField(
                label: 'Employee ID',
                controller: _employeeId,
                validator: Validators.employeeId,
                capitalization: TextCapitalization.characters,
              ),
              AppTextField(
                label: 'Email address',
                controller: _email,
                keyboardType: TextInputType.emailAddress,
                validator: Validators.email,
              ),
              if (_role == 'department_head')
                SelectField<String>(
                  label: 'Department',
                  value: _departmentId,
                  options: {for (final item in departments) item.id: item.name},
                  validator: (value) =>
                      value == null ? 'Select a department' : null,
                  onChanged: (value) => _departmentId = value,
                ),
              PasswordField(
                label: 'Password',
                controller: _password,
                validator: Validators.password,
              ),
              AppTextField(
                label: 'Designation (optional)',
                controller: _designation,
                capitalization: TextCapitalization.words,
              ),
              AppTextField(
                label: 'Phone (optional)',
                controller: _phone,
                hint: '01XXXXXXXXX',
                keyboardType: TextInputType.phone,
                inputFormatters: Validators.phoneInput,
                validator: (value) =>
                    (value ?? '').isEmpty ? null : Validators.phone(value),
              ),
            ])
              Padding(padding: const EdgeInsets.only(bottom: 16), child: field),
          ],
        ),
      ),
    ),
  );
}
