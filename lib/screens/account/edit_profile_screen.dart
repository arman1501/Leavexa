import 'package:flutter/material.dart';

import '../../core/theme/app_palette.dart';
import '../../core/utils/validators.dart';
import '../../models/user_model.dart';
import '../../repositories/auth_repository.dart';
import '../../repositories/user_repository.dart';
import '../../services/storage_service.dart';
import '../../widgets/app_avatar.dart';
import '../../widgets/app_widgets.dart';
import 'profile_photo.dart';

class EditProfileScreen extends StatefulWidget {
  final UserRepository? userRepository;
  final StorageService? storageService;

  const EditProfileScreen({
    super.key,
    this.userRepository,
    this.storageService,
  });

  @override
  State<EditProfileScreen> createState() => _EditProfileScreenState();
}

class _EditProfileScreenState extends State<EditProfileScreen> {
  late final _repository = widget.userRepository ?? UserRepository();
  late final _storage = widget.storageService ?? StorageService();
  final _form = GlobalKey<FormState>();
  late final _name = TextEditingController(
    text: _user.hasOwnName ? _user.fullName : '',
  );
  late final _designation = TextEditingController(
    text: _user.hasOwnDesignation ? _user.designation : '',
  );
  late final _phone = TextEditingController(text: _user.phone);
  late final _office = TextEditingController(text: _user.office);
  bool _isBusy = false;
  bool _isPhotoBusy = false;

  UserModel get _user => AuthRepository.activeUser!;

  @override
  void dispose() {
    _name.dispose();
    _designation.dispose();
    _phone.dispose();
    _office.dispose();
    super.dispose();
  }

  void _setPhotoBusy(bool isBusy) => setState(() => _isPhotoBusy = isBusy);

  Future<void> _save() async {
    if (!_form.currentState!.validate()) return;
    setState(() => _isBusy = true);
    try {
      AuthRepository.activeUser = await _repository.updateMyProfile(
        fullName: _name.text.trim(),
        phone: _phone.text.trim(),
        office: _office.text.trim(),
        designation: _user.isFaculty ? null : _designation.text.trim(),
      );
      if (!mounted) return;
      showMessage(context, 'Profile updated.');
      Navigator.pop(context);
    } catch (e) {
      if (!mounted) return;
      setState(() => _isBusy = false);
      showMessage(context, '$e');
    }
  }

  @override
  Widget build(BuildContext context) => AppPage(
    title: 'Edit Profile',
    buttons: [AppButton('Save Changes', isBusy: _isBusy, onPressed: _save)],
    child: Form(
      key: _form,
      child: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          ValueListenableBuilder(
            valueListenable: AuthRepository.activeUserNotifier,
            builder: (context, user, _) =>
                user == null ? const SizedBox() : _photo(context, user),
          ),
          const SizedBox(height: 24),
          AppTextField(
            label: 'Full name',
            controller: _name,
            validator: Validators.fullName,
            capitalization: TextCapitalization.words,
          ),
          if (!_user.isFaculty) ...[
            const SizedBox(height: 16),
            AppTextField(
              label: 'Designation',
              controller: _designation,
              hint: 'For example, Professor',
              validator: (value) => (value ?? '').trim().length < 2
                  ? 'This field is required'
                  : null,
              capitalization: TextCapitalization.words,
            ),
          ],
          const SizedBox(height: 16),
          AppTextField(
            label: _user.isFaculty ? 'Phone number' : 'Phone number (optional)',
            controller: _phone,
            hint: '01XXXXXXXXX',
            keyboardType: TextInputType.phone,
            inputFormatters: Validators.phoneInput,
            validator: (value) => !_user.isFaculty && (value ?? '').isEmpty
                ? null
                : Validators.phone(value),
          ),
          const SizedBox(height: 16),
          AppTextField(label: 'Office (optional)', controller: _office),
          const SizedBox(height: 24),
          DetailRows({
            'Email': _user.email,
            'Employee ID': _user.employeeId,
            if (_user.departmentName.isNotEmpty)
              'Department': _user.departmentName,
          }),
          const SizedBox(height: 10),
          Text(
            'Only the Admin can change these.',
            style: TextStyle(fontSize: 13, color: AppPalette.of(context).sub),
          ),
        ],
      ),
    ),
  );

  Widget _photo(BuildContext context, UserModel user) {
    final hasPhoto = user.photoUrl?.isNotEmpty ?? false;
    final link = TextButton.styleFrom(
      foregroundColor: AppPalette.of(context).primary,
      textStyle: Theme.of(context).textTheme.labelLarge,
    );
    return Column(
      children: [
        AppAvatar.user(user, size: 96),
        const SizedBox(height: 8),
        if (_isPhotoBusy)
          const Padding(
            padding: EdgeInsets.all(12),
            child: SizedBox(
              width: 24,
              height: 24,
              child: CircularProgressIndicator(strokeWidth: 2),
            ),
          )
        else
          Wrap(
            alignment: WrapAlignment.center,
            children: [
              TextButton(
                style: link,
                onPressed: () => changeProfilePhoto(
                  context,
                  repository: _repository,
                  storage: _storage,
                  onBusy: _setPhotoBusy,
                ),
                child: Text(hasPhoto ? 'Change Photo' : 'Add Photo'),
              ),
              if (hasPhoto)
                TextButton(
                  style: link.copyWith(
                    foregroundColor: WidgetStatePropertyAll(
                      AppPalette.of(context).danger,
                    ),
                  ),
                  onPressed: () => removeProfilePhoto(
                    context,
                    repository: _repository,
                    onBusy: _setPhotoBusy,
                  ),
                  child: const Text('Remove Photo'),
                ),
            ],
          ),
        Text(
          'JPG or PNG, up to 5 MB, from the gallery or Google Drive',
          textAlign: TextAlign.center,
          style: TextStyle(fontSize: 13, color: AppPalette.of(context).sub),
        ),
      ],
    );
  }
}
