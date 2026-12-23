import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../core/theme/app_palette.dart';
import '../../core/utils/format.dart';
import '../../models/leave_type_model.dart';
import '../../repositories/leave_repository.dart';
import '../../widgets/app_widgets.dart';

/// Admin: how many days each leave type gives in a year.
class LeaveDaysScreen extends StatelessWidget {
  final LeaveRepository? leaveRepository;

  const LeaveDaysScreen({super.key, this.leaveRepository});

  Future<void> _edit(
    BuildContext context,
    LeaveRepository repository,
    LeaveTypeModel type,
    Future<void> Function() reload,
  ) async {
    final days = TextEditingController(text: '${type.defaultDays}');
    final isDone = await showFormSheet(
      context,
      title: type.name,
      message:
          'Every faculty balance of this year gets the new total. '
          'Used days stay the same.',
      fields: (_) => [
        AppTextField(
          label: 'Days in a year',
          controller: days,
          keyboardType: TextInputType.number,
          inputFormatters: [
            FilteringTextInputFormatter.digitsOnly,
            LengthLimitingTextInputFormatter(3),
          ],
          validator: (value) =>
              (value ?? '').isEmpty ? 'Enter the number of days' : null,
        ),
      ],
      action: 'Save',
      onSubmit: () => repository.updateLeaveDays(type.id, int.parse(days.text)),
    );
    if (!isDone) return;
    await reload();
    if (context.mounted) showMessage(context, 'Leave days saved.');
  }

  @override
  Widget build(BuildContext context) {
    final repository = leaveRepository ?? LeaveRepository();
    return Loader(
      load: repository.getLeaveTypes,
      frame: (child) => AppPage(title: 'Yearly Leave Days', child: child),
      builder: (types, reload) => AppPage(
        title: 'Yearly Leave Days',
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 20),
          children: [
            for (final type in types)
              ListRow(
                leading: Icon(
                  Icons.event_note_outlined,
                  color: AppPalette.of(context).sub,
                ),
                title: type.name,
                subtitle: '${formatDays(type.defaultDays)} in a year',
                trailing: Icon(
                  Icons.edit_outlined,
                  size: 20,
                  color: AppPalette.of(context).primary,
                ),
                onTap: () => _edit(context, repository, type, reload),
              ),
          ],
        ),
      ),
    );
  }
}
