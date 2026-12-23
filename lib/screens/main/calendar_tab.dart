import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../core/routes/app_routes.dart';
import '../../core/theme/app_palette.dart';
import '../../core/utils/format.dart';
import '../../models/leave_application_model.dart';
import '../../models/user_model.dart';
import '../../widgets/app_widgets.dart';
import 'home_tab.dart';
import 'main_data.dart';

/// A month with the leave days in colour, and the upcoming leaves.
class CalendarTab extends StatefulWidget {
  final UserModel user;
  final MainData data;
  final OpenScreen onOpen;
  final VoidCallback onViewAll;

  const CalendarTab({
    super.key,
    required this.user,
    required this.data,
    required this.onOpen,
    required this.onViewAll,
  });

  @override
  State<CalendarTab> createState() => _CalendarTabState();
}

class _CalendarTabState extends State<CalendarTab> {
  static const _shownStatuses = ['approved', 'pending', 'forwarded'];

  final _today = LeaveApplicationModel.today;
  late DateTime _month = DateTime(_today.year, _today.month);
  int _typeIndex = 0;

  List<LeaveApplicationModel> get _leaves {
    final typeId = _typeIndex == 0
        ? null
        : widget.data.leaveTypes[_typeIndex - 1].id;
    return [
      for (final leave in widget.data.leaves)
        if (_shownStatuses.contains(leave.status) &&
            (typeId == null || leave.leaveTypeId == typeId))
          leave,
    ];
  }

  /// The most important status of a day: approved, then pending, forwarded.
  String? _statusOf(DateTime day, List<LeaveApplicationModel> leaves) {
    final statuses = {
      for (final leave in leaves)
        if (!day.isBefore(leave.startDate) && !day.isAfter(leave.endDate))
          leave.status,
    };
    return _shownStatuses.where(statuses.contains).firstOrNull;
  }

  void _move(int months) =>
      setState(() => _month = DateTime(_month.year, _month.month + months));

  @override
  Widget build(BuildContext context) {
    final palette = AppPalette.of(context);
    final leaves = _leaves;
    final upcoming =
        leaves.where((leave) => !leave.endDate.isBefore(_today)).toList()
          ..sort((a, b) => a.startDate.compareTo(b.startDate));
    final isHead = widget.user.isDeptHead;

    return LayoutBuilder(
      builder: (context, size) {
        final side = size.maxWidth > 600 ? (size.maxWidth - 560) / 2 : 20.0;
        return ListView(
          padding: EdgeInsets.fromLTRB(side, 10, side, 24),
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    DateFormat('MMMM yyyy').format(_month),
                    style: TextStyle(
                      fontSize: 17,
                      fontWeight: FontWeight.w600,
                      color: palette.text,
                    ),
                  ),
                ),
                if (isHead)
                  PopupMenuButton<int>(
                    tooltip: 'Leave type',
                    icon: Icon(
                      Icons.filter_list,
                      color: _typeIndex == 0 ? palette.sub : palette.primary,
                    ),
                    initialValue: _typeIndex,
                    onSelected: (i) => setState(() => _typeIndex = i),
                    itemBuilder: (_) => [
                      const PopupMenuItem(value: 0, child: Text('All types')),
                      for (final (i, type) in widget.data.leaveTypes.indexed)
                        PopupMenuItem(value: i + 1, child: Text(type.name)),
                    ],
                  ),
                IconButton(
                  tooltip: 'Previous month',
                  onPressed: () => _move(-1),
                  icon: Icon(Icons.chevron_left, color: palette.text),
                ),
                IconButton(
                  tooltip: 'Next month',
                  onPressed: () => _move(1),
                  icon: Icon(Icons.chevron_right, color: palette.text),
                ),
              ],
            ),
            Row(
              children: [
                for (final day in const [
                  'Sun',
                  'Mon',
                  'Tue',
                  'Wed',
                  'Thu',
                  'Fri',
                  'Sat',
                ])
                  Expanded(
                    child: Padding(
                      padding: const EdgeInsets.symmetric(vertical: 6),
                      child: Text(
                        day,
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w500,
                          color: palette.sub,
                        ),
                      ),
                    ),
                  ),
              ],
            ),
            ..._weeks(palette, leaves),
            Padding(
              padding: const EdgeInsets.only(top: 10, bottom: 18),
              child: Wrap(
                spacing: 18,
                runSpacing: 6,
                children: [
                  for (final status in _shownStatuses)
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Container(
                          width: 12,
                          height: 12,
                          decoration: BoxDecoration(
                            color: palette.status(status).$1,
                            shape: BoxShape.circle,
                            border: Border.all(
                              color: palette.status(status).$2,
                            ),
                          ),
                        ),
                        const SizedBox(width: 6),
                        Text(
                          capitalize(status),
                          style: TextStyle(fontSize: 13, color: palette.sub),
                        ),
                      ],
                    ),
                ],
              ),
            ),
            SectionTitle(
              'Upcoming Leave',
              action: 'View All',
              onAction: widget.onViewAll,
            ),
            Divider(height: 1, color: palette.line),
            if (upcoming.isEmpty)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 24),
                child: Text(
                  'No upcoming leave.',
                  textAlign: TextAlign.center,
                  style: TextStyle(fontSize: 14, color: palette.sub),
                ),
              ),
            for (final leave in upcoming.take(5))
              LeaveRow(
                leave: leave,
                showName: isHead,
                showStatus: !isHead,
                padding: 13,
                onTap: () =>
                    widget.onOpen(AppRoutes.leaveDetails, arguments: leave.id),
              ),
          ],
        );
      },
    );
  }

  List<Widget> _weeks(AppPalette palette, List<LeaveApplicationModel> leaves) {
    // weekday is 7 for Sunday, and the week starts on Sunday
    final empty = _month.weekday % 7;
    final daysInMonth = DateTime(_month.year, _month.month + 1, 0).day;
    final statuses = [
      for (var day = 1; day <= daysInMonth; day++)
        _statusOf(DateTime(_month.year, _month.month, day), leaves),
    ];
    String? statusAt(int day) =>
        day < 1 || day > daysInMonth ? null : statuses[day - 1];

    return [
      for (var first = 1 - empty; first <= daysInMonth; first += 7)
        Row(
          children: [
            for (var column = 0; column < 7; column++)
              Expanded(
                child: _DayCell(
                  day: first + column,
                  isShown: first + column >= 1 && first + column <= daysInMonth,
                  isWeekend: column > 4,
                  isToday:
                      DateTime(_month.year, _month.month, first + column) ==
                      _today,
                  status: statusAt(first + column),
                  isStart:
                      column == 0 ||
                      statusAt(first + column - 1) != statusAt(first + column),
                  isEnd:
                      column == 6 ||
                      statusAt(first + column + 1) != statusAt(first + column),
                ),
              ),
          ],
        ),
    ];
  }
}

class _DayCell extends StatelessWidget {
  final int day;
  final bool isShown;
  final bool isWeekend;
  final bool isToday;
  final String? status;
  final bool isStart;
  final bool isEnd;

  const _DayCell({
    required this.day,
    required this.isShown,
    required this.isWeekend,
    required this.isToday,
    required this.status,
    required this.isStart,
    required this.isEnd,
  });

  @override
  Widget build(BuildContext context) {
    if (!isShown) return const SizedBox(height: 40);
    final palette = AppPalette.of(context);
    final colors = status == null ? null : palette.status(status!);
    const round = Radius.circular(17);

    return Container(
      height: 34,
      margin: EdgeInsets.fromLTRB(
        colors != null && isStart ? 5 : 0,
        3,
        colors != null && isEnd ? 5 : 0,
        3,
      ),
      decoration: BoxDecoration(
        color: colors?.$1,
        borderRadius: BorderRadius.horizontal(
          left: isStart ? round : Radius.zero,
          right: isEnd ? round : Radius.zero,
        ),
      ),
      alignment: Alignment.center,
      child: Container(
        width: 34,
        height: 34,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: isToday ? palette.primary : null,
          shape: BoxShape.circle,
        ),
        child: Text(
          '$day',
          style: TextStyle(
            fontSize: 14,
            fontWeight: isToday || colors != null
                ? FontWeight.w600
                : FontWeight.w400,
            color: isToday
                ? palette.onPrimary
                : colors?.$2 ?? (isWeekend ? palette.sub : palette.text),
          ),
        ),
      ),
    );
  }
}
