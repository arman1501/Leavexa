import 'package:flutter/material.dart';

import '../../core/theme/app_palette.dart';
import '../../models/department_model.dart';
import '../../models/user_model.dart';
import '../../repositories/user_repository.dart';
import '../../widgets/app_widgets.dart';

class DepartmentsScreen extends StatelessWidget {
  final UserRepository? userRepository;

  const DepartmentsScreen({super.key, this.userRepository});

  Future<(List<DepartmentModel>, List<UserModel>)> _load(
    UserRepository repository,
  ) async => (await repository.getDepartments(), await repository.getUsers());

  Future<void> _edit(
    BuildContext context,
    UserRepository repository,
    Future<void> Function() reload, [
    DepartmentModel? department,
  ]) async {
    final name = TextEditingController(text: department?.name);
    final code = TextEditingController(text: department?.shortCode);
    String? required(String? value) =>
        (value ?? '').trim().isEmpty ? 'This field is required' : null;

    final isDone = await showFormSheet(
      context,
      title: department == null ? 'Add Department' : 'Edit Department',
      fields: (_) => [
        AppTextField(
          label: 'Department name',
          controller: name,
          validator: required,
          capitalization: TextCapitalization.words,
        ),
        AppTextField(
          label: 'Short name',
          controller: code,
          hint: 'For example, CSE',
          validator: required,
          capitalization: TextCapitalization.characters,
        ),
      ],
      action: 'Save',
      onSubmit: () => repository.saveDepartment(
        id: department?.id,
        name: name.text.trim(),
        shortCode: code.text.trim().toUpperCase(),
      ),
    );
    if (!isDone) return;
    await reload();
    if (context.mounted) showMessage(context, 'Department saved.');
  }

  @override
  Widget build(BuildContext context) {
    final repository = userRepository ?? UserRepository();
    return Loader(
      load: () => _load(repository),
      frame: (child) => AppPage(title: 'Manage Departments', child: child),
      builder: (data, reload) {
        final (departments, users) = data;
        return AppPage(
          title: 'Manage Departments',
          buttons: [
            AppButton(
              'Add Department',
              onPressed: () => _edit(context, repository, reload),
            ),
          ],
          child: ListView(
            padding: const EdgeInsets.fromLTRB(20, 8, 20, 20),
            children: [
              for (final department in departments)
                _row(context, department, users, () {
                  _edit(context, repository, reload, department);
                }),
            ],
          ),
        );
      },
    );
  }

  Widget _row(
    BuildContext context,
    DepartmentModel department,
    List<UserModel> users,
    VoidCallback onTap,
  ) {
    final palette = AppPalette.of(context);
    final people = users.where(
      (user) => user.departmentId == department.id && user.isActiveAndApproved,
    );
    final head = people.where((user) => user.isDeptHead).firstOrNull;
    final count = people.where((user) => user.isFaculty).length;

    return ListRow(
      onTap: onTap,
      leading: Container(
        width: 48,
        height: 44,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: palette.mint,
          borderRadius: BorderRadius.circular(12),
        ),
        padding: const EdgeInsets.symmetric(horizontal: 6),
        child: FittedBox(
          fit: BoxFit.scaleDown,
          child: Text(
            department.shortCode,
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w700,
              color: palette.onMint,
            ),
          ),
        ),
      ),
      title: department.name,
      subtitle: head?.fullName ?? 'No Department Head',
      trailing: Text(
        '$count faculty',
        style: TextStyle(fontSize: 13, color: palette.sub),
      ),
    );
  }
}
