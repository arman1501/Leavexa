import 'package:flutter/material.dart';

import '../../core/routes/app_routes.dart';
import '../../models/leave_application_model.dart';
import '../../models/user_model.dart';
import '../../widgets/app_widgets.dart';
import 'home_tab.dart';
import 'main_data.dart';

/// A list of leave requests with a search box and tabs.
class LeavesTab extends StatefulWidget {
  final UserModel user;
  final MainData data;
  final bool isHistory;
  final OpenScreen onOpen;
  final VoidCallback onCalendar;

  const LeavesTab({
    super.key,
    required this.user,
    required this.data,
    required this.isHistory,
    required this.onOpen,
    required this.onCalendar,
  });

  @override
  State<LeavesTab> createState() => _LeavesTabState();
}

typedef _Filter = bool Function(LeaveApplicationModel leave);

class _LeavesTabState extends State<LeavesTab> {
  String _search = '';
  int _selected = 0;

  Map<String, _Filter> get _filters {
    if (widget.isHistory) {
      return {
        'All': (leave) => leave.registrarActionAt != null,
        'Approved': (leave) =>
            leave.registrarActionAt != null && leave.isApproved,
        'Rejected': (leave) =>
            leave.registrarActionAt != null && leave.isRejected,
      };
    }
    return switch (widget.user.role) {
      'department_head' => {
        'Pending': (leave) => leave.isPending,
        'Joining Dates': (leave) => leave.isWaitingForJoiningCheck,
        'Reviewed': (leave) => leave.headActionAt != null,
        'All': (_) => true,
      },
      'registrar' => {
        'All': (leave) => leave.isForwarded,
        for (final department in widget.data.departments)
          if (widget.data.leaves.any(
            (leave) => leave.isForwarded && leave.departmentId == department.id,
          ))
            department.shortCode: (leave) =>
                leave.isForwarded && leave.departmentId == department.id,
      },
      _ => {
        'All': (_) => true,
        'Pending': (leave) => leave.isPending || leave.isForwarded,
        'Approved': (leave) => leave.isApproved,
        'Rejected': (leave) => leave.isRejected,
        'Cancelled': (leave) => leave.isCancelled,
      },
    };
  }

  bool _matches(LeaveApplicationModel leave) =>
      '${leave.applicantName} ${leave.applicantEmployeeId} '
              '${leave.leaveTypeName}'
          .toLowerCase()
          .contains(_search);

  @override
  Widget build(BuildContext context) {
    final filters = _filters;
    final selected = _selected < filters.length ? _selected : 0;
    final filter = filters.values.elementAt(selected);
    final leaves = widget.data.leaves
        .where((leave) => filter(leave) && _matches(leave))
        .toList();
    final isFaculty = widget.user.isFaculty;
    final isHead = widget.user.isDeptHead;
    // Every request in these tabs waits for this user, so the days are shown
    final isQueue =
        widget.user.isRegistrar && !widget.isHistory ||
        isHead && filters.keys.elementAt(selected) == 'Pending';
    final isBlank = isHead || isFaculty
        ? widget.data.leaves.isEmpty
        : !widget.data.leaves.any(filters['All']!);

    return ListTabView(
      isBlank: isBlank,
      search: SearchBox(
        hint: isFaculty ? 'Search by leave type' : 'Search by name',
        onChanged: (text) =>
            setState(() => _search = text.trim().toLowerCase()),
      ),
      tabs: TextTabs(
        labels: filters.keys.toList(),
        selected: selected,
        onSelected: (i) => setState(() => _selected = i),
      ),
      empty: isFaculty
          ? const StateMessage(
              title: 'No leave requests',
              message: 'Your leave requests will appear here.',
            )
          : StateMessage(
              title: widget.isHistory ? 'No decisions yet' : 'No requests here',
              message: widget.isHistory
                  ? 'Requests that you approve or reject will appear here.'
                  : widget.user.isRegistrar
                  ? 'Requests forwarded by Department Heads will appear here.'
                  : 'New leave requests from your department will appear here.',
              action: isHead ? 'View Calendar' : null,
              look: ButtonLook.outlined,
              onAction: widget.onCalendar,
            ),
      count: leaves.length,
      itemBuilder: (_, i) => LeaveRow(
        leave: leaves[i],
        showName: !isFaculty,
        showDepartment: widget.user.isRegistrar,
        showStatus: !isQueue,
        onTap: () =>
            widget.onOpen(AppRoutes.leaveDetails, arguments: leaves[i].id),
      ),
    );
  }
}

/// Search box, tabs and rows that scroll together.
class ListTabView extends StatelessWidget {
  final Widget search;
  final Widget? tabs;
  final Widget empty;

  /// True when there is nothing to search in.
  final bool isBlank;
  final int count;
  final IndexedWidgetBuilder itemBuilder;

  const ListTabView({
    super.key,
    required this.search,
    this.tabs,
    required this.empty,
    this.isBlank = false,
    required this.count,
    required this.itemBuilder,
  });

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, size) {
      if (isBlank) return CenteredMessage(empty);
      final side = size.maxWidth > 760 ? (size.maxWidth - 720) / 2 : 20.0;
      return ListView.builder(
        padding: EdgeInsets.fromLTRB(side, 20, side, 24),
        itemCount: count == 0 ? 2 : count + 1,
        itemBuilder: (context, i) {
          if (i == 0) {
            return Column(children: [search, const SizedBox(height: 6), ?tabs]);
          }
          return count == 0 ? empty : itemBuilder(context, i - 1);
        },
      );
    },
  );
}
