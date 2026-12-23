import 'package:flutter/material.dart';

import '../../core/routes/app_routes.dart';
import '../../core/theme/app_palette.dart';
import '../../core/utils/format.dart';
import '../../models/leave_application_model.dart';
import '../../models/user_model.dart';
import '../../core/utils/helpers.dart';
import '../../widgets/app_widgets.dart';
import 'main_data.dart';

typedef OpenScreen = Future<void> Function(String route, {Object? arguments});

class HomeTab extends StatelessWidget {
  final UserModel user;
  final MainData data;
  final OpenScreen onOpen;
  final ValueChanged<int> onTab;

  const HomeTab({
    super.key,
    required this.user,
    required this.data,
    required this.onOpen,
    required this.onTab,
  });

  int _countLeaves(String status) =>
      data.leaves.where((leave) => leave.status == status).length;

  int _countUsers(String status) => data.users
      .where((user) => user.isFaculty && user.approvalStatus == status)
      .length;

  List<(String, int)> get _numbers => switch (user.role) {
    'admin' => [
      for (final status in ['pending', 'approved', 'rejected'])
        (status, _countUsers(status)),
    ],
    'department_head' => [
      for (final status in ['pending', 'forwarded', 'rejected'])
        (status, _countLeaves(status)),
    ],
    'registrar' => [
      for (final status in ['forwarded', 'approved', 'rejected'])
        (status, _countLeaves(status)),
    ],
    _ => [
      for (final status in ['pending', 'approved', 'rejected'])
        (status, _countLeaves(status)),
    ],
  };

  String get _subtitle {
    if (user.isFaculty) return '${user.position}, ${user.workplace}';
    if (!user.hasOwnName) return user.workplace;
    return user.hasOwnDesignation
        ? '${user.fullName}, ${user.designation}'
        : user.fullName;
  }

  (String, IconData) get _mainButton => switch (user.role) {
    'admin' => ('Review Registrations', Icons.fact_check_outlined),
    'department_head' => ('Review Pending Requests', Icons.fact_check_outlined),
    'registrar' => ('Review Forwarded Requests', Icons.fact_check_outlined),
    _ => ('Apply for Leave', Icons.add),
  };

  /// The rows of the card with bars: name, bar from 0 to 1, text.
  (String, List<(String, double, String)>) get _bars {
    switch (user.role) {
      case 'admin':
        const roles = {
          'faculty': 'Faculty',
          'department_head': 'Department Head',
          'registrar': 'Registrar / Dean',
          'admin': 'Super Admin',
        };
        return (
          'Users by Role',
          _share({
            for (final MapEntry(:key, :value) in roles.entries)
              value: data.users.where((user) => user.role == key).length,
          }),
        );
      case 'department_head':
        final waiting = data.leaves.where((leave) => leave.isPending);
        return (
          'Pending by Leave Type',
          _share({
            for (final type in data.leaveTypes)
              _short(type.name): waiting
                  .where((leave) => leave.leaveTypeId == type.id)
                  .length,
          }),
        );
      case 'registrar':
        final waiting = data.leaves.where((leave) => leave.isForwarded);
        final counts = {
          for (final department in data.departments)
            department.shortCode: waiting
                .where((leave) => leave.departmentId == department.id)
                .length,
        };
        final largest = counts.entries.toList()
          ..sort((a, b) => b.value.compareTo(a.value));
        return (
          'Forwarded by Department',
          _share(Map.fromEntries(largest.take(5))),
        );
      default:
        return ('Leave Balance', const []);
    }
  }

  static String _short(String leaveType) => leaveType.replaceAll(' Leave', '');

  static List<(String, double, String)> _share(Map<String, int> counts) {
    final total = counts.values.fold(0, (sum, count) => sum + count);
    return [
      for (final MapEntry(:key, :value) in counts.entries)
        (key, total == 0 ? 0 : value / total, '$value'),
    ];
  }

  @override
  Widget build(BuildContext context) {
    final palette = AppPalette.ofHome(context);
    final (buttonLabel, buttonIcon) = _mainButton;
    final (barsTitle, bars) = _bars;
    final sickLeave = data.leaves
        .where((leave) => leave.canSubmitJoining && leave.joiningDate == null)
        .firstOrNull;

    return LayoutBuilder(
      builder: (context, size) {
        // On a tablet the content stays in the middle
        final side = size.maxWidth > 752 ? (size.maxWidth - 720) / 2 : 16.0;
        return ListView(
          padding: EdgeInsets.zero,
          children: [
            Stack(
              children: [
                Positioned.fill(
                  bottom: 31,
                  child: ColoredBox(color: palette.header),
                ),
                Padding(
                  padding: EdgeInsets.symmetric(horizontal: side),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const SizedBox(height: 3),
                      Text(
                        user.title,
                        style: const TextStyle(
                          fontSize: 23,
                          height: 1.25,
                          fontWeight: FontWeight.w700,
                          color: Colors.white,
                        ),
                      ),
                      const SizedBox(height: 3),
                      Text(
                        _subtitle,
                        style: TextStyle(
                          fontSize: 14,
                          height: 1.4,
                          color: palette.headerSub,
                        ),
                      ),
                      const SizedBox(height: 14),
                      _NumbersCard(_numbers),
                    ],
                  ),
                ),
              ],
            ),
            Padding(
              padding: EdgeInsets.fromLTRB(side, 14, side, 24),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  AppButton(
                    buttonLabel,
                    icon: buttonIcon,
                    onPressed: () => user.isFaculty
                        ? onOpen(AppRoutes.applyLeave)
                        : onTab(1),
                  ),
                  const SizedBox(height: 14),
                  if (user.isFaculty && sickLeave != null) ...[
                    _Card(
                      onTap: () => onOpen(
                        AppRoutes.leaveDetails,
                        arguments: sickLeave.id,
                      ),
                      child: _notice(palette),
                    ),
                    const SizedBox(height: 14),
                  ],
                  _Card(
                    onTap: user.isFaculty
                        ? () => onOpen(AppRoutes.leaveBalance)
                        : null,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          barsTitle,
                          style: TextStyle(
                            fontSize: 16,
                            height: 1.3,
                            fontWeight: FontWeight.w700,
                            color: palette.text,
                          ),
                        ),
                        const SizedBox(height: 2),
                        if (user.isFaculty)
                          for (final balance in data.balances)
                            _Bar(
                              label: _short(balance.leaveTypeName),
                              value: balance.total == 0
                                  ? 0
                                  : balance.remaining / balance.total,
                              text: '${balance.remaining} of ${balance.total}',
                            )
                        else
                          for (final (label, value, text) in bars)
                            _Bar(label: label, value: value, text: text),
                      ],
                    ),
                  ),
                  const SizedBox(height: 5),
                  SectionTitle(
                    switch (user.role) {
                      'admin' => 'Pending Registrations',
                      'faculty' => 'Recent Requests',
                      _ => 'Pending Approvals',
                    },
                    action: 'View All',
                    onAction: () => onTab(1),
                  ),
                  const SizedBox(height: 2),
                  ..._recent(context),
                ],
              ),
            ),
          ],
        );
      },
    );
  }

  Widget _notice(AppPalette palette) => Row(
    children: [
      Icon(Icons.event_available_outlined, color: palette.primary),
      const SizedBox(width: 12),
      Expanded(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Are you back from your sick leave?',
              style: TextStyle(
                fontSize: 15,
                fontWeight: FontWeight.w600,
                color: palette.text,
              ),
            ),
            const SizedBox(height: 2),
            Text(
              'Submit your joining date to count the final leave days.',
              style: TextStyle(fontSize: 13, color: palette.sub),
            ),
          ],
        ),
      ),
      Icon(Icons.chevron_right, color: palette.sub),
    ],
  );

  List<Widget> _recent(BuildContext context) {
    if (user.isAdmin) {
      final people = data.pendingUsers.take(3).toList();
      if (people.isEmpty) return const [_EmptyCard('No pending registrations')];
      return [
        for (final person in people)
          _ItemCard(
            leading: _Square.name(person.fullName),
            title: person.fullName,
            subtitle: '${person.designation}, ${person.departmentCode}',
            icon: Icons.badge_outlined,
            detail: 'Employee ID ${person.employeeId}',
            status: person.approvalStatus,
            onTap: () => onOpen(AppRoutes.userDetails, arguments: person.uid),
          ),
      ];
    }

    final leaves = switch (user.role) {
      'department_head' => data.leaves.where((leave) => leave.isPending),
      'registrar' => data.leaves.where((leave) => leave.isForwarded),
      _ => data.leaves,
    }.take(3).toList();
    if (leaves.isEmpty) {
      return [
        _EmptyCard(
          user.isFaculty ? 'No leave requests yet' : 'No pending requests',
        ),
      ];
    }
    return [
      for (final leave in leaves)
        _ItemCard(
          leading: user.isFaculty
              ? _Square.icon(_iconOf(leave))
              : _Square.name(leave.applicantName),
          title: user.isFaculty ? leave.leaveTypeName : leave.applicantName,
          subtitle: switch (user.role) {
            'faculty' => 'Applied on ${formatDate(leave.appliedAt)}',
            'registrar' => '${leave.departmentCode}, ${leave.leaveTypeName}',
            _ => leave.leaveTypeName,
          },
          icon: Icons.event_outlined,
          detail:
              '${formatShortRange(leave.startDate, leave.endDate)}, '
              '${leave.days.toLowerCase()}',
          status: leave.status,
          onTap: () => onOpen(AppRoutes.leaveDetails, arguments: leave.id),
        ),
    ];
  }
}

IconData _iconOf(LeaveApplicationModel leave) => switch (leave.leaveTypeId) {
  'medical' => Icons.medical_services_outlined,
  'casual' => Icons.beach_access_outlined,
  'duty' => Icons.work_outline,
  'study' => Icons.school_outlined,
  'station' => Icons.location_on_outlined,
  _ => Icons.event_available_outlined,
};

class _Card extends StatelessWidget {
  final Widget child;
  final EdgeInsets padding;
  final VoidCallback? onTap;

  const _Card({
    required this.child,
    this.onTap,
    this.padding = const EdgeInsets.all(16),
  });

  @override
  Widget build(BuildContext context) {
    final palette = AppPalette.ofHome(context);
    final radius = BorderRadius.circular(16);
    return DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: radius,
        boxShadow: const [
          BoxShadow(
            color: Color(0x0F102118),
            blurRadius: 2,
            offset: Offset(0, 1),
          ),
          BoxShadow(
            color: Color(0x0F102118),
            blurRadius: 16,
            offset: Offset(0, 6),
          ),
        ],
      ),
      child: Material(
        color: palette.card,
        shape: RoundedRectangleBorder(
          borderRadius: radius,
          side: BorderSide(color: palette.line),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: Padding(padding: padding, child: child),
        ),
      ),
    );
  }
}

class _NumbersCard extends StatelessWidget {
  final List<(String, int)> numbers;

  const _NumbersCard(this.numbers);

  @override
  Widget build(BuildContext context) {
    final palette = AppPalette.ofHome(context);
    return _Card(
      padding: const EdgeInsets.all(14),
      child: IntrinsicHeight(
        child: Row(
          children: [
            for (final (i, (status, count)) in numbers.indexed) ...[
              if (i > 0) VerticalDivider(width: 1, color: palette.line),
              Expanded(
                child: Column(
                  children: [
                    Text(
                      '$count',
                      style: TextStyle(
                        fontSize: 24,
                        height: 1.15,
                        fontWeight: FontWeight.w700,
                        color: palette.text,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        CircleAvatar(
                          radius: 4,
                          backgroundColor: palette.status(status).$2,
                        ),
                        const SizedBox(width: 5),
                        Flexible(
                          child: Text(
                            capitalize(status),
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 12,
                              height: 1.4,
                              fontWeight: FontWeight.w500,
                              color: palette.sub,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _Bar extends StatelessWidget {
  final String label;
  final double value;
  final String text;

  const _Bar({required this.label, required this.value, required this.text});

  @override
  Widget build(BuildContext context) {
    final palette = AppPalette.ofHome(context);
    return Padding(
      padding: const EdgeInsets.only(top: 10),
      child: Row(
        children: [
          Expanded(
            flex: 120,
            child: Text(
              label,
              style: TextStyle(
                fontSize: 13,
                height: 1.4,
                fontWeight: FontWeight.w500,
                color: palette.text,
              ),
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            flex: 120,
            child: LinearProgressIndicator(
              value: value.clamp(0, 1),
              minHeight: 8,
              borderRadius: BorderRadius.circular(4),
              color: palette.bar,
              backgroundColor: palette.track,
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            flex: 64,
            child: Text(
              text,
              textAlign: TextAlign.right,
              style: TextStyle(
                fontSize: 13,
                height: 1.4,
                fontWeight: FontWeight.w600,
                color: palette.text,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// The green square of a card, with an icon or the initials of a person.
class _Square extends StatelessWidget {
  final IconData? icon;
  final String? name;

  const _Square.icon(this.icon) : name = null;
  const _Square.name(this.name) : icon = null;

  @override
  Widget build(BuildContext context) {
    final palette = AppPalette.ofHome(context);
    return Container(
      width: 42,
      height: 42,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: palette.mint,
        borderRadius: BorderRadius.circular(12),
      ),
      child: icon != null
          ? Icon(icon, color: palette.onMint, size: 22)
          : Text(
              AppHelpers.initials(name!),
              style: TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w700,
                color: palette.onMint,
              ),
            ),
    );
  }
}

class _ItemCard extends StatelessWidget {
  final Widget leading;
  final String title;
  final String subtitle;
  final IconData icon;
  final String detail;
  final String status;
  final VoidCallback onTap;

  const _ItemCard({
    required this.leading,
    required this.title,
    required this.subtitle,
    required this.icon,
    required this.detail,
    required this.status,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final palette = AppPalette.ofHome(context);
    final (background, foreground) = palette.status(status);
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: _Card(
        onTap: onTap,
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            leading,
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(
                        child: Text(
                          title,
                          style: TextStyle(
                            fontSize: 15,
                            height: 1.4,
                            fontWeight: FontWeight.w600,
                            color: palette.text,
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Container(
                        padding: const EdgeInsets.fromLTRB(6, 3, 9, 3),
                        decoration: BoxDecoration(
                          color: background,
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              switch (status) {
                                'approved' => Icons.check_circle_outline,
                                'rejected' => Icons.cancel_outlined,
                                'forwarded' => Icons.forward_to_inbox_outlined,
                                'cancelled' => Icons.block,
                                _ => Icons.schedule,
                              },
                              size: 14,
                              color: foreground,
                            ),
                            const SizedBox(width: 4),
                            Text(
                              capitalize(status),
                              style: TextStyle(
                                fontSize: 12,
                                height: 1.4,
                                fontWeight: FontWeight.w600,
                                color: foreground,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  Text(
                    subtitle,
                    style: TextStyle(
                      fontSize: 13,
                      height: 1.4,
                      color: palette.sub,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Row(
                    children: [
                      Icon(icon, size: 16, color: palette.sub),
                      const SizedBox(width: 6),
                      Expanded(
                        child: Text(
                          detail,
                          style: TextStyle(
                            fontSize: 13,
                            height: 1.4,
                            fontWeight: FontWeight.w500,
                            color: palette.text,
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _EmptyCard extends StatelessWidget {
  final String text;

  const _EmptyCard(this.text);

  @override
  Widget build(BuildContext context) => _Card(
    child: Center(
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 12),
        child: Text(
          text,
          style: TextStyle(fontSize: 14, color: AppPalette.ofHome(context).sub),
        ),
      ),
    ),
  );
}
