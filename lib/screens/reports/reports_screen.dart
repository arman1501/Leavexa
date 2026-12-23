import 'package:flutter/material.dart';

import '../../core/theme/app_palette.dart';
import '../../core/utils/format.dart';
import '../../models/report_row_model.dart';
import '../../repositories/leave_repository.dart';
import '../../widgets/app_widgets.dart';

/// Registrar and Admin: leave numbers of a year.
class ReportsScreen extends StatefulWidget {
  const ReportsScreen({super.key});

  @override
  State<ReportsScreen> createState() => _ReportsScreenState();
}

class _ReportsScreenState extends State<ReportsScreen> {
  static const _allDepartments = 'All departments';

  final _repository = LeaveRepository();
  int _year = DateTime.now().year;
  String _department = _allDepartments;

  @override
  Widget build(BuildContext context) => AppPage(
    title: 'Reports',
    child: Loader(
      key: ValueKey(_year), // a new year loads the report again
      load: () => _repository.getReport(_year),
      frame: (child) => child,
      builder: (rows, reload) => RefreshIndicator(
        onRefresh: reload,
        child: ListView(
          padding: const EdgeInsets.all(20),
          children: _content(context, rows),
        ),
      ),
    ),
  );

  List<Widget> _content(BuildContext context, List<ReportRowModel> all) {
    final departments = {for (final row in all) row.departmentName};
    final selected = departments.contains(_department)
        ? _department
        : _allDepartments;
    final rows = [
      for (final row in all)
        if (selected == _allDepartments || row.departmentName == selected) row,
    ];
    final thisYear = DateTime.now().year;

    return [
      Row(
        children: [
          SizedBox(
            width: 112,
            child: SelectField(
              label: 'Year',
              value: _year,
              options: {
                for (var year = thisYear + 1; year > thisYear - 3; year--)
                  year: '$year',
              },
              onChanged: (year) => setState(() => _year = year!),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: SelectField(
              label: 'Department',
              value: selected,
              options: {
                _allDepartments: _allDepartments,
                for (final name in departments) name: name,
              },
              onChanged: (name) => setState(() => _department = name!),
            ),
          ),
        ],
      ),
      if (rows.isEmpty)
        const StateMessage(
          title: 'No leave requests',
          message: 'There are no leave requests in this year.',
        )
      else ...[
        const SizedBox(height: 20),
        DetailRows({
          'Total requests': '${_requests(rows)}',
          'Waiting': '${_requests(rows, const ['pending', 'forwarded'])}',
          'Approved': '${_requests(rows, const ['approved'])}',
          'Rejected': '${_requests(rows, const ['rejected'])}',
          'Cancelled': '${_requests(rows, const ['cancelled'])}',
          'Approved leave days': formatDays(_approvedDays(rows)),
        }),
        const SizedBox(height: 28),
        const SectionTitle('By Leave Type'),
        ..._groups(rows, Icons.event_note_outlined, (row) => row.leaveTypeName),
        if (selected == _allDepartments) ...[
          const SizedBox(height: 28),
          const SectionTitle('By Department'),
          ..._groups(rows, Icons.apartment, (row) => row.departmentName),
        ],
      ],
    ];
  }

  int _requests(Iterable<ReportRowModel> rows, [List<String>? statuses]) => rows
      .where((row) => statuses?.contains(row.status) ?? true)
      .fold(0, (sum, row) => sum + row.requests);

  int _approvedDays(Iterable<ReportRowModel> rows) => rows
      .where((row) => row.status == 'approved')
      .fold(0, (sum, row) => sum + row.days);

  List<Widget> _groups(
    List<ReportRowModel> rows,
    IconData icon,
    String Function(ReportRowModel row) nameOf,
  ) {
    final palette = AppPalette.of(context);
    final names = {for (final row in rows) nameOf(row)}.toList()..sort();
    return [
      for (final name in names)
        () {
          final group = rows.where((row) => nameOf(row) == name);
          final requests = _requests(group);
          return ListRow(
            leading: Icon(icon, color: palette.sub),
            title: name,
            subtitle:
                '$requests ${requests == 1 ? 'request' : 'requests'}, '
                '${_requests(group, const ['approved'])} approved',
            trailing: Text(
              formatDays(_approvedDays(group)),
              style: TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w600,
                color: palette.primary,
              ),
            ),
          );
        }(),
    ];
  }
}
