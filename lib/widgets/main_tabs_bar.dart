import 'package:flutter/material.dart';

import '../core/theme/app_palette.dart';

typedef MainTab = (String label, IconData icon, IconData activeIcon);

/// The four tabs of the signed-in role. The main screen keeps this up to date.
class MainTabs {
  static final current = ValueNotifier<MainTabs?>(null);

  final List<MainTab> tabs;
  final int waiting;
  final ValueChanged<int> open;

  const MainTabs({
    required this.tabs,
    required this.waiting,
    required this.open,
  });
}

/// The same bottom bar on a screen that was opened over the main screen.
class MainTabsBar extends StatelessWidget {
  /// The tab this screen belongs to, if any.
  final int? selected;

  const MainTabsBar({super.key, this.selected});

  @override
  Widget build(BuildContext context) => ValueListenableBuilder(
    valueListenable: MainTabs.current,
    builder: (context, main, _) => main == null
        ? const SizedBox()
        : BottomTabs(
            tabs: main.tabs,
            selected: selected,
            waiting: main.waiting,
            onSelected: (i) {
              Navigator.popUntil(context, (route) => route.isFirst);
              main.open(i);
            },
          ),
  );
}

class BottomTabs extends StatelessWidget {
  final List<MainTab> tabs;
  final int? selected;
  final int waiting;
  final ValueChanged<int> onSelected;
  final AppPalette? palette;

  const BottomTabs({
    super.key,
    required this.tabs,
    this.selected,
    required this.waiting,
    required this.onSelected,
    this.palette,
  });

  @override
  Widget build(BuildContext context) {
    final palette = this.palette ?? AppPalette.of(context);
    return Container(
      decoration: BoxDecoration(
        color: palette.card,
        border: Border(top: BorderSide(color: palette.line)),
      ),
      child: SafeArea(
        minimum: const EdgeInsets.symmetric(horizontal: 6),
        child: Row(
          children: [
            for (final (i, (label, icon, activeIcon)) in tabs.indexed)
              Expanded(
                child: Semantics(
                  selected: i == selected,
                  button: true,
                  child: InkWell(
                    onTap: () => onSelected(i),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(vertical: 10),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Badge(
                            isLabelVisible: i == 1 && waiting > 0,
                            label: Text('$waiting'),
                            backgroundColor: const Color(0xFFB3261E),
                            textColor: Colors.white,
                            child: Icon(
                              i == selected ? activeIcon : icon,
                              size: 24,
                              color: i == selected
                                  ? palette.primary
                                  : palette.sub,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            label,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: i == selected
                                  ? FontWeight.w600
                                  : FontWeight.w500,
                              color: i == selected
                                  ? palette.primary
                                  : palette.sub,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
