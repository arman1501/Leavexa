import 'package:flutter/material.dart';

import '../../core/theme/app_palette.dart';
import '../../core/utils/format.dart';
import '../../models/notification_model.dart';
import '../../services/fcm_service.dart';
import '../../services/notification_service.dart';
import '../../widgets/app_widgets.dart';
import '../../widgets/main_tabs_bar.dart';

class NotificationsScreen extends StatefulWidget {
  final NotificationService? service;

  const NotificationsScreen({super.key, this.service});

  @override
  State<NotificationsScreen> createState() => _NotificationsScreenState();
}

class _NotificationsScreenState extends State<NotificationsScreen> {
  late final _service = widget.service ?? NotificationService();
  int _tab = 0;

  Future<void> _markRead(
    Iterable<NotificationModel> items,
    Future<void> Function() reload,
  ) async {
    try {
      await Future.wait([for (final item in items) _service.markRead(item.id)]);
      await reload();
    } catch (e) {
      if (mounted) showMessage(context, '$e');
    }
  }

  static const _empty = StateMessage(
    title: 'No notifications',
    message: 'News about leave requests will appear here.',
  );

  void _open(NotificationModel item, Future<void> Function() reload) {
    if (!item.isRead) _markRead([item], reload);
    if (item.relatedApplicationId == null && item.type != 'registration_new') {
      return;
    }
    FcmService.openNotification({
      'type': item.type,
      'relatedApplicationId': item.relatedApplicationId,
    });
  }

  @override
  Widget build(BuildContext context) => Loader(
    load: _service.getNotifications,
    frame: (child) => AppPage(
      title: 'Notifications',
      tabsBar: const MainTabsBar(),
      child: child,
    ),
    builder: (all, reload) {
      final unread = all.where((item) => !item.isRead).toList();
      final items = _tab == 0 ? all : unread;
      return AppPage(
        title: 'Notifications',
        tabsBar: const MainTabsBar(),
        actions: [
          if (unread.isNotEmpty)
            IconButton(
              tooltip: 'Mark all as read',
              icon: const Icon(Icons.done_all),
              onPressed: () => _markRead(unread, reload),
            ),
        ],
        child: RefreshIndicator(
          onRefresh: reload,
          child: all.isEmpty
              ? const CenteredMessage(_empty)
              : ListView(
                  padding: const EdgeInsets.fromLTRB(20, 8, 20, 20),
                  children: [
                    TextTabs(
                      labels: const ['All', 'Unread'],
                      selected: _tab,
                      onSelected: (i) => setState(() => _tab = i),
                    ),
                    if (items.isEmpty) _empty,
                    for (final item in items)
                      _row(item, () => _open(item, reload)),
                  ],
                ),
        ),
      );
    },
  );

  Widget _row(NotificationModel item, VoidCallback onTap) {
    final palette = AppPalette.of(context);
    final (icon, status) = switch (item.type) {
      final type when type.contains('approved') || type.contains('confirmed') =>
        (Icons.check_circle_outline, 'approved'),
      final type when type.contains('rejected') => (
        Icons.cancel_outlined,
        'rejected',
      ),
      final type when type.contains('forwarded') => (
        Icons.forward_to_inbox_outlined,
        'forwarded',
      ),
      'leave_cancelled' => (Icons.block, 'cancelled'),
      _ => (Icons.schedule, 'pending'),
    };
    return InkWell(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 14),
        decoration: BoxDecoration(
          border: Border(bottom: BorderSide(color: palette.line)),
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(icon, size: 22, color: palette.status(status).$2),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    item.body.isEmpty ? item.title : item.body,
                    style: TextStyle(
                      fontSize: 14,
                      height: 1.45,
                      fontWeight: item.isRead
                          ? FontWeight.w400
                          : FontWeight.w600,
                      color: palette.text,
                    ),
                  ),
                  const SizedBox(height: 3),
                  Text(
                    formatDateTime(item.createdAt),
                    style: TextStyle(fontSize: 13, color: palette.sub),
                  ),
                ],
              ),
            ),
            if (!item.isRead)
              Padding(
                padding: const EdgeInsets.only(left: 10, top: 7),
                child: CircleAvatar(radius: 4, backgroundColor: palette.bar),
              ),
          ],
        ),
      ),
    );
  }
}
