import 'package:flutter/material.dart' hide Text;
import 'package:flutter/services.dart';

import '../session.dart';
import 'admin_tab.dart';
import 'customer_form_screen.dart';
import 'customers_tab.dart';
import 'dashboard_tab.dart';
import 'field_tasks_screen.dart';
import 'profile_tab.dart';
import '../i18n.dart';

enum _Tab { home, customers, tasks, admin, profile }

/// The app shell: bottom navigation. Tasks is hidden for viewers, Admin is only for the admin.
class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  _Tab _current = _Tab.home;
  int _nonce = 0; // bumped after adding a customer so every tab reloads
  int _homeNonce = 0; // bumped when coming back to Home so the counts are fresh

  List<_Tab> get _tabs {
    final s = Session.instance;
    return [
      _Tab.home,
      _Tab.customers,
      if (s.canWrite) _Tab.tasks,
      if (s.isAdmin) _Tab.admin,
      _Tab.profile,
    ];
  }

  void _go(_Tab tab) {
    if (!_tabs.contains(tab)) return;
    setState(() {
      if (tab == _Tab.home && _current != _Tab.home) _homeNonce++;
      _current = tab;
    });
  }

  Future<void> _add() async {
    final saved = await Navigator.of(context)
        .push<bool>(MaterialPageRoute(builder: (_) => const CustomerFormScreen()));
    if (saved == true && mounted) setState(() => _nonce++);
  }

  Widget _page(_Tab tab) {
    switch (tab) {
      case _Tab.home:
        return DashboardTab(
          key: ValueKey('home$_nonce-$_homeNonce'),
          onGoTasks: () => _go(_Tab.tasks),
          onGoProfile: () => _go(_Tab.profile),
        );
      case _Tab.customers:
        return CustomersTab(key: ValueKey('customers$_nonce'));
      case _Tab.tasks:
        return FieldTasksView(key: ValueKey('tasks$_nonce'));
      case _Tab.admin:
        return const AdminTab();
      case _Tab.profile:
        return const ProfileTab();
    }
  }

  NavigationDestination _destination(_Tab tab) {
    switch (tab) {
      case _Tab.home:
        return NavigationDestination(
            icon: Icon(Icons.dashboard_outlined), selectedIcon: Icon(Icons.dashboard), label: tr('Home'));
      case _Tab.customers:
        return NavigationDestination(
            icon: Icon(Icons.people_outline), selectedIcon: Icon(Icons.people), label: tr('Customers'));
      case _Tab.tasks:
        return NavigationDestination(
            icon: Icon(Icons.engineering_outlined), selectedIcon: Icon(Icons.engineering), label: tr('Tasks'));
      case _Tab.admin:
        return NavigationDestination(
            icon: Icon(Icons.admin_panel_settings_outlined),
            selectedIcon: Icon(Icons.admin_panel_settings),
            label: tr('Admin'));
      case _Tab.profile:
        return NavigationDestination(
            icon: Icon(Icons.person_outline), selectedIcon: Icon(Icons.person), label: tr('Profile'));
    }
  }

  @override
  Widget build(BuildContext context) {
    final tabs = _tabs;
    final current = tabs.contains(_current) ? _current : _Tab.home;
    final index = tabs.indexOf(current);
    final canAdd = Session.instance.canWrite && (current == _Tab.home || current == _Tab.customers);

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light,
      child: Scaffold(
        body: IndexedStack(index: index, children: [for (final t in tabs) _page(t)]),
        floatingActionButton: canAdd
            ? FloatingActionButton.extended(
                onPressed: _add,
                icon: const Icon(Icons.person_add_alt_1),
                label: const Text('Add customer'),
              )
            : null,
        bottomNavigationBar: NavigationBar(
          selectedIndex: index,
          onDestinationSelected: (i) => _go(tabs[i]),
          destinations: [for (final t in tabs) _destination(t)],
        ),
      ),
    );
  }
}
