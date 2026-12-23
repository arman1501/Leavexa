import 'dart:async';

import 'package:flutter/material.dart';

import '../../core/routes/app_routes.dart';
import '../../core/theme/app_palette.dart';
import '../../models/user_model.dart';
import '../../repositories/auth_repository.dart';
import '../../repositories/leave_repository.dart';
import '../../repositories/user_repository.dart';
import '../../services/fcm_service.dart';
import '../../services/notification_service.dart';
import '../../widgets/app_widgets.dart';
import '../../widgets/main_tabs_bar.dart';
import '../account/logout.dart';
import 'calendar_tab.dart';
import 'home_tab.dart';
import 'leaves_tab.dart';
import 'main_data.dart';
import 'people_tab.dart';
import 'profile_tab.dart';

/// The screen after login. All four roles use it with their own tabs.
class MainScreen extends StatefulWidget {
  final LeaveRepository? leaveRepository;
  final UserRepository? userRepository;
  final NotificationService? notificationService;

  const MainScreen({
    super.key,
    this.leaveRepository,
    this.userRepository,
    this.notificationService,
  });

  @override
  State<MainScreen> createState() => _MainScreenState();
}

class _MainScreenState extends State<MainScreen> {
  late final _leaves = widget.leaveRepository ?? LeaveRepository();
  late final _users = widget.userRepository ?? UserRepository();
  late final _notifications =
      widget.notificationService ?? NotificationService();

  final _scaffold = GlobalKey<ScaffoldState>();
  Timer? _timer;
  MainData? _data;
  Object? _error;
  int _tab = 0;

  @override
  void initState() {
    super.initState();
    _reload();
    FcmService.received.addListener(_reload);
    FcmService().openFirstNotification();
    _timer = Timer.periodic(const Duration(seconds: 30), (_) => _reload());
  }

  @override
  void dispose() {
    _timer?.cancel();
    FcmService.received.removeListener(_reload);
    super.dispose();
  }

  Future<void> _reload() async {
    final user = AuthRepository.activeUser;
    if (user == null) return;
    try {
      final data = await MainData.load(
        user,
        leaves: _leaves,
        users: _users,
        notifications: _notifications,
      );
      if (mounted) {
        setState(() {
          _data = data;
          _error = null;
        });
      }
    } catch (e) {
      if (mounted) setState(() => _error = e);
    }
  }

  void _openTab(int tab) => setState(() => _tab = tab);

  /// Opens a screen and reloads the numbers when it is closed.
  Future<void> _open(String route, {Object? arguments}) async {
    await Navigator.pushNamed(context, route, arguments: arguments);
    await _reload();
  }

  List<MainTab> _tabs(UserModel user) => [
    ('Home', Icons.home_outlined, Icons.home),
    ...switch (user.role) {
      'department_head' => const [
        ('Requests', Icons.assignment_outlined, Icons.assignment),
        ('Calendar', Icons.calendar_today_outlined, Icons.calendar_today),
      ],
      'registrar' => const [
        ('Requests', Icons.assignment_outlined, Icons.assignment),
        ('History', Icons.history, Icons.history),
      ],
      'admin' => const [
        ('Approvals', Icons.assignment_outlined, Icons.assignment),
        ('Users', Icons.people_outlined, Icons.people),
      ],
      _ => const [
        ('My Leaves', Icons.description_outlined, Icons.description),
        ('Calendar', Icons.calendar_today_outlined, Icons.calendar_today),
      ],
    },
    ('Profile', Icons.person_outline, Icons.person),
  ];

  @override
  Widget build(BuildContext context) => ValueListenableBuilder(
    valueListenable: AuthRepository.activeUserNotifier,
    builder: (context, user, _) =>
        user == null ? const Scaffold() : _buildFor(user),
  );

  Widget _buildFor(UserModel user) {
    final home = AppPalette.ofHome(context);
    final tabs = _tabs(user);
    final waiting = _data?.waitingFor(user) ?? 0;
    _shareTabs(user);

    return PopScope(
      canPop: _tab == 0,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _openTab(0);
      },
      child: Scaffold(
        key: _scaffold,
        backgroundColor: _tab == 0 ? home.page : AppPalette.of(context).page,
        appBar: AppTopBar(
          tabs[_tab].$1,
          leading: IconButton(
            tooltip: 'Open menu',
            icon: const Icon(Icons.menu),
            onPressed: () => _scaffold.currentState?.openDrawer(),
          ),
          actions: [
            IconButton(
              tooltip: 'Notifications',
              onPressed: () => _open(AppRoutes.notifications),
              icon: Badge(
                isLabelVisible: _data?.hasUnread ?? false,
                smallSize: 9,
                backgroundColor: const Color(0xFFFFB4A8),
                child: const Icon(Icons.notifications_none),
              ),
            ),
          ],
        ),
        drawer: _Menu(
          user: user,
          tabs: tabs,
          selected: _tab,
          waiting: waiting,
          onTab: _openTab,
          onOpen: _open,
        ),
        body: RefreshIndicator(onRefresh: _reload, child: _body(user)),
        bottomNavigationBar: BottomTabs(
          palette: _tab == 0 ? home : null,
          tabs: tabs,
          selected: _tab,
          waiting: waiting,
          onSelected: _openTab,
        ),
      ),
    );
  }

  /// Screens that are opened over this one show the same bottom bar.
  void _shareTabs(UserModel user) {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final waiting = _data?.waitingFor(user) ?? 0;
      if (MainTabs.current.value?.waiting == waiting &&
          MainTabs.current.value?.open == _openTab) {
        return;
      }
      MainTabs.current.value = MainTabs(
        tabs: _tabs(user),
        waiting: waiting,
        open: _openTab,
      );
    });
  }

  Widget _body(UserModel user) {
    if (_tab == 3) return ProfileTab(user: user, onOpen: _open);

    final data = _data;
    if (data == null) {
      if (_error == null) {
        return const LoadingRows();
      }
      return CenteredMessage(
        StateMessage(
          title: 'Could not load',
          message: '$_error',
          action: 'Try Again',
          onAction: () {
            setState(() => _error = null);
            _reload();
          },
        ),
      );
    }

    if (_tab == 0) {
      return HomeTab(user: user, data: data, onOpen: _open, onTab: _openTab);
    }
    if (user.isAdmin) {
      return PeopleTab(
        key: ValueKey(_tab),
        data: data,
        isApprovals: _tab == 1,
        onOpen: _open,
      );
    }
    if (_tab == 2 && !user.isRegistrar) {
      return CalendarTab(
        user: user,
        data: data,
        onOpen: _open,
        onViewAll: () => _openTab(1),
      );
    }
    return LeavesTab(
      key: ValueKey(_tab),
      user: user,
      data: data,
      isHistory: _tab == 2,
      onOpen: _open,
      onCalendar: () => _openTab(2),
    );
  }
}

class _Menu extends StatelessWidget {
  final UserModel user;
  final List<MainTab> tabs;
  final int selected;
  final int waiting;
  final ValueChanged<int> onTab;
  final Future<void> Function(String route, {Object? arguments}) onOpen;

  const _Menu({
    required this.user,
    required this.tabs,
    required this.selected,
    required this.waiting,
    required this.onTab,
    required this.onOpen,
  });

  @override
  Widget build(BuildContext context) {
    final palette = AppPalette.of(context);

    Widget tabRow(int i) => _row(
      context,
      tabs[i].$2,
      tabs[i].$1,
      () => onTab(i),
      isSelected: i == selected,
      count: i == 1 ? waiting : 0,
    );
    Widget routeRow(IconData icon, String label, String route) =>
        _row(context, icon, label, () => onOpen(route));

    return Drawer(
      width: 300,
      backgroundColor: palette.page,
      shape: const RoundedRectangleBorder(),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Container(
            color: palette.header,
            padding: EdgeInsets.fromLTRB(
              20,
              18 + MediaQuery.paddingOf(context).top,
              20,
              19,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  user.fullName,
                  style: const TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w700,
                    color: Colors.white,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  user.position,
                  style: TextStyle(fontSize: 14, color: palette.headerSub),
                ),
              ],
            ),
          ),
          Expanded(
            child: ListView(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 12),
              children: [
                tabRow(0),
                if (user.isFaculty)
                  routeRow(
                    Icons.add_circle_outline,
                    'Apply for Leave',
                    AppRoutes.applyLeave,
                  ),
                tabRow(1),
                tabRow(2),
                if (user.isFaculty)
                  routeRow(
                    Icons.donut_large_outlined,
                    'Leave Balance',
                    AppRoutes.leaveBalance,
                  ),
                if (user.isAdmin) ...[
                  routeRow(
                    Icons.apartment,
                    'Manage Departments',
                    AppRoutes.departments,
                  ),
                  routeRow(
                    Icons.event_note_outlined,
                    'Yearly Leave Days',
                    AppRoutes.leaveDays,
                  ),
                  routeRow(
                    Icons.person_add_alt,
                    'Create Staff Account',
                    AppRoutes.createStaff,
                  ),
                ],
                if (user.isRegistrar || user.isAdmin)
                  routeRow(
                    Icons.bar_chart_outlined,
                    'Reports',
                    AppRoutes.reports,
                  ),
                if (user.isAdmin)
                  routeRow(
                    Icons.receipt_long_outlined,
                    'Activity Log',
                    AppRoutes.activityLog,
                  ),
                Divider(
                  height: 21,
                  indent: 12,
                  endIndent: 12,
                  color: palette.line,
                ),
                routeRow(
                  Icons.notifications_none,
                  'Notifications',
                  AppRoutes.notifications,
                ),
                tabRow(3),
                routeRow(
                  Icons.settings_outlined,
                  'Account Settings',
                  AppRoutes.settings,
                ),
                routeRow(
                  Icons.account_balance_outlined,
                  'University Information',
                  AppRoutes.university,
                ),
                routeRow(
                  Icons.help_outline,
                  'Help and Support',
                  AppRoutes.help,
                ),
              ],
            ),
          ),
          SafeArea(
            top: false,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(8, 0, 8, 12),
              child: _row(
                context,
                Icons.logout,
                'Log Out',
                () =>
                    logout(Navigator.of(context, rootNavigator: true).context),
                isDanger: true,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _row(
    BuildContext context,
    IconData icon,
    String label,
    VoidCallback onTap, {
    bool isSelected = false,
    bool isDanger = false,
    int count = 0,
  }) => MenuRow(
    icon: icon,
    label: label,
    isSelected: isSelected,
    isDanger: isDanger,
    padding: 12,
    trailing: count == 0
        ? null
        : Text(
            '$count',
            style: TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.w600,
              color: AppPalette.of(context).danger,
            ),
          ),
    onTap: () {
      Navigator.pop(context);
      onTap();
    },
  );
}
