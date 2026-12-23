import 'package:flutter/material.dart';

import '../../core/theme/app_palette.dart';
import '../../core/utils/format.dart';
import '../../models/activity_model.dart';
import '../../repositories/user_repository.dart';
import '../../widgets/app_widgets.dart';
import '../main/leaves_tab.dart';

/// Admin: the latest actions of all users.
class ActivityLogScreen extends StatefulWidget {
  const ActivityLogScreen({super.key});

  @override
  State<ActivityLogScreen> createState() => _ActivityLogScreenState();
}

class _ActivityLogScreenState extends State<ActivityLogScreen> {
  final _repository = UserRepository();
  String _search = '';
  int _tab = 0;

  bool _matches(ActivityModel item) {
    final isLeave = item.targetType == 'leave_request';
    if (_tab == 1 && !isLeave || _tab == 2 && isLeave) return false;
    return '${item.title} ${item.userName} ${item.target}'
        .toLowerCase()
        .contains(_search);
  }

  IconData _icon(ActivityModel item) => switch (item.targetType) {
    'leave_request' => Icons.description_outlined,
    'user' => Icons.person_outline,
    'department' => Icons.apartment,
    'leave_type' => Icons.event_note_outlined,
    _ => Icons.settings_outlined,
  };

  @override
  Widget build(BuildContext context) => AppPage(
    title: 'Activity Log',
    child: Loader(
      load: _repository.getActivityLog,
      frame: (child) => child,
      builder: (log, reload) {
        final items = log.where(_matches).toList();
        return RefreshIndicator(
          onRefresh: reload,
          child: ListTabView(
            search: SearchBox(
              hint: 'Search by name or action',
              onChanged: (text) =>
                  setState(() => _search = text.trim().toLowerCase()),
            ),
            tabs: TextTabs(
              labels: const ['All', 'Leaves', 'Administration'],
              selected: _tab,
              onSelected: (i) => setState(() => _tab = i),
            ),
            empty: const StateMessage(
              title: 'No activity here',
              message: 'Actions of all users will appear here.',
            ),
            count: items.length,
            itemBuilder: (context, i) {
              final item = items[i];
              return ListRow(
                leading: Icon(_icon(item), color: AppPalette.of(context).sub),
                title: item.target.isEmpty
                    ? item.title
                    : '${item.title}: ${item.target}',
                subtitle:
                    'By ${item.userName}, ${formatDateTime(item.createdAt)}',
              );
            },
          ),
        );
      },
    ),
  );
}
