import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../core/routes/app_routes.dart';
import '../../models/user_model.dart';
import '../../widgets/app_widgets.dart';
import 'home_tab.dart';
import 'leaves_tab.dart';
import 'main_data.dart';

/// Admin: the new registrations, or all users.
class PeopleTab extends StatefulWidget {
  final MainData data;
  final bool isApprovals;
  final OpenScreen onOpen;

  const PeopleTab({
    super.key,
    required this.data,
    required this.isApprovals,
    required this.onOpen,
  });

  @override
  State<PeopleTab> createState() => _PeopleTabState();
}

class _PeopleTabState extends State<PeopleTab> {
  static final Map<String, bool Function(UserModel)> _filters = {
    'All': (_) => true,
    'Faculty': (user) => user.isFaculty,
    'Heads': (user) => user.isDeptHead,
    'Registrars': (user) => user.isRegistrar,
    'Inactive': (user) => user.isApproved && !user.isActive,
    'Rejected': (user) => user.isRejected,
  };

  String _search = '';
  int _selected = 0;

  bool _matches(UserModel user) =>
      '${user.fullName} ${user.employeeId} ${user.email}'
          .toLowerCase()
          .contains(_search);

  String _status(UserModel user) => user.isApproved
      ? (user.isActive ? 'active' : 'inactive')
      : user.approvalStatus;

  @override
  Widget build(BuildContext context) {
    final isApprovals = widget.isApprovals;
    final pending = widget.data.pendingUsers;
    final filters = isApprovals
        ? {
            'All': (UserModel _) => true,
            for (final code in {
              for (final user in pending) user.departmentCode,
            })
              code: (UserModel user) => user.departmentCode == code,
          }
        : _filters;
    final selected = _selected < filters.length ? _selected : 0;
    final users = (isApprovals ? pending : widget.data.users)
        .where(filters.values.elementAt(selected))
        .where(_matches)
        .toList();

    final list = ListTabView(
      isBlank: isApprovals && pending.isEmpty,
      search: SearchBox(
        hint: 'Search by name, ID or email',
        onChanged: (text) =>
            setState(() => _search = text.trim().toLowerCase()),
      ),
      tabs: TextTabs(
        labels: filters.keys.toList(),
        selected: selected,
        onSelected: (i) => setState(() => _selected = i),
      ),
      empty: StateMessage(
        title: isApprovals ? 'No pending registrations' : 'No users here',
        message: isApprovals
            ? 'New faculty registrations will appear here.'
            : 'Try another tab or another name.',
      ),
      count: users.length,
      itemBuilder: (_, i) {
        final user = users[i];
        return UserRow(
          user: user,
          subtitle: isApprovals
              ? '${user.designation}, ${user.departmentCode}'
              : user.isFaculty || user.isDeptHead
              ? '${user.roleName}, ${user.departmentCode}'
              : user.roleName,
          trailing: isApprovals
              ? SideText(DateFormat('d MMM').format(user.createdAt))
              : StatusText(_status(user)),
          onTap: () =>
              widget.onOpen(AppRoutes.userDetails, arguments: user.uid),
        );
      },
    );
    if (isApprovals) return list;

    return Column(
      children: [
        Expanded(child: list),
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 12),
          child: SizedBox(
            width: double.infinity,
            child: AppButton(
              'Create Staff Account',
              onPressed: () => widget.onOpen(AppRoutes.createStaff),
            ),
          ),
        ),
      ],
    );
  }
}
