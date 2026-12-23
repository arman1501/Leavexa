import 'package:flutter/material.dart';

import '../../repositories/auth_repository.dart';
import '../../services/university_info_service.dart';
import '../../widgets/app_avatar.dart';
import '../../widgets/app_widgets.dart';
import '../main/leaves_tab.dart';

/// Contact details and the official faculty directory.
class UniversityScreen extends StatefulWidget {
  final UniversityInfoService? service;

  const UniversityScreen({super.key, this.service});

  @override
  State<UniversityScreen> createState() => _UniversityScreenState();
}

class _UniversityScreenState extends State<UniversityScreen> {
  late final _service = widget.service ?? UniversityInfoService();
  String _search = '';

  Future<(UniversityInfo, List<DirectoryMember>)> _load() async =>
      (await _service.getInfo(), await _service.getDirectory());

  /// Admin only. The backend checks the role too.
  Future<void> _edit(
    UniversityInfo info,
    Future<void> Function() reload,
  ) async {
    final fields = {
      'name': ('University name', TextEditingController(text: info.name)),
      'address': ('Address', TextEditingController(text: info.address)),
      'phone': ('Phone', TextEditingController(text: info.phone)),
      'email': ('Email', TextEditingController(text: info.email)),
      'website': ('Website', TextEditingController(text: info.website)),
    };
    final isDone = await showFormSheet(
      context,
      title: 'Edit Information',
      fields: (_) => [
        for (final (label, controller) in fields.values)
          AppTextField(
            label: label,
            controller: controller,
            validator: (value) =>
                (value ?? '').trim().isEmpty ? 'This field is required' : null,
          ),
      ],
      action: 'Save',
      onSubmit: () => _service.saveInfo({
        for (final MapEntry(:key, :value) in fields.entries)
          key: value.$2.text.trim(),
      }),
    );
    if (!isDone) return;
    await reload();
    if (mounted) showMessage(context, 'University information saved.');
  }

  @override
  Widget build(BuildContext context) => AppPage(
    title: 'University Information',
    child: Loader(
      load: _load,
      frame: (child) => child,
      builder: (data, reload) {
        final (info, directory) = data;
        final members = directory
            .where(
              (member) =>
                  '${member.name} ${member.department} ${member.designation}'
                      .toLowerCase()
                      .contains(_search),
            )
            .toList();
        return ListTabView(
          search: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              SectionTitle(
                info.name,
                action: AuthRepository.activeUser?.isAdmin ?? false
                    ? 'Edit'
                    : null,
                onAction: () => _edit(info, reload),
              ),
              const SizedBox(height: 12),
              DetailRows({
                'Address': info.address,
                'Phone': info.phone,
                'Email': info.email,
                'Website': info.website,
              }),
              const SizedBox(height: 24),
              const SectionTitle('Faculty Directory'),
              const SizedBox(height: 12),
              SearchBox(
                hint: 'Search by name or department',
                onChanged: (text) =>
                    setState(() => _search = text.trim().toLowerCase()),
              ),
            ],
          ),
          empty: const StateMessage(
            title: 'No one found',
            message: 'Try another name.',
          ),
          count: members.length,
          itemBuilder: (_, i) => ListRow(
            leading: AppAvatar(name: members[i].name),
            title: members[i].name,
            subtitle: '${members[i].designation}, ${members[i].department}',
          ),
        );
      },
    ),
  );
}
