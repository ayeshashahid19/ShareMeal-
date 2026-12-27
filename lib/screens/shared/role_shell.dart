import 'package:flutter/material.dart';

import '../../widgets/domain_widgets.dart';

class ShellTab {
  const ShellTab(
    this.label,
    this.icon,
    this.selectedIcon,
    this.child, {
    this.title,
  });
  final String label;
  final String? title;
  final IconData icon;
  final IconData selectedIcon;
  final Widget child;
}

/// Lets a page inside the shell switch tabs.
class ShellScope extends InheritedWidget {
  const ShellScope({super.key, required this.goTo, required super.child});
  final ValueChanged<int> goTo;

  static void open(BuildContext context, int tab) =>
      context.getInheritedWidgetOfExactType<ShellScope>()!.goTo(tab);

  @override
  bool updateShouldNotify(ShellScope old) => false;
}

/// Home layout shared by all four roles.
class RoleShell extends StatefulWidget {
  const RoleShell({super.key, required this.tabs, this.fab});
  final List<ShellTab> tabs;
  final Widget? Function(int tab)? fab;

  @override
  State<RoleShell> createState() => _RoleShellState();
}

class _RoleShellState extends State<RoleShell> {
  int _index = 0;
  final _opened = {0}; // Tabs load only when first opened.

  void _goTo(int i) => setState(() {
    _index = i;
    _opened.add(i);
  });

  @override
  Widget build(BuildContext context) {
    final tab = widget.tabs[_index];
    return PopScope(
      canPop: _index == 0,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _goTo(0);
      },
      child: Scaffold(
        appBar: AppBar(
          title: Text(tab.title ?? tab.label),
          actions: const [NotificationBell(), SizedBox(width: 8)],
        ),
        body: ShellScope(
          goTo: _goTo,
          child: IndexedStack(
            index: _index,
            children: [
              for (final (i, t) in widget.tabs.indexed)
                _opened.contains(i) ? t.child : const SizedBox(),
            ],
          ),
        ),
        floatingActionButton: widget.fab?.call(_index),
        bottomNavigationBar: NavigationBar(
          selectedIndex: _index,
          onDestinationSelected: _goTo,
          destinations: [
            for (final t in widget.tabs)
              NavigationDestination(
                icon: Icon(t.icon),
                selectedIcon: Icon(t.selectedIcon),
                label: t.label,
              ),
          ],
        ),
      ),
    );
  }
}
