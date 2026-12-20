import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../session.dart';
import 'customer_form_screen.dart';
import 'customers_tab.dart';
import 'dashboard_tab.dart';
import 'field_tasks_screen.dart';
import 'profile_tab.dart';

/// The app shell: bottom navigation with Home, Customers, Tasks (not for viewers) and Profile.
class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  int _index = 0;
  int _nonce = 0; // bumped after adding a customer so every tab reloads
  int _homeNonce = 0; // bumped when coming back to Home so the counts are fresh

  void _select(int i) {
    setState(() {
      if (i == 0 && _index != 0) _homeNonce++;
      _index = i;
    });
  }

  Future<void> _add() async {
    final saved = await Navigator.of(context)
        .push<bool>(MaterialPageRoute(builder: (_) => const CustomerFormScreen()));
    if (saved == true && mounted) setState(() => _nonce++);
  }

  @override
  Widget build(BuildContext context) {
    final showTasks = Session.instance.canWrite;
    final tasksIndex = showTasks ? 2 : 0;
    final profileIndex = showTasks ? 3 : 2;

    final pages = <Widget>[
      DashboardTab(
        key: ValueKey('home$_nonce-$_homeNonce'),
        onGoTasks: () => _select(tasksIndex),
        onGoProfile: () => _select(profileIndex),
      ),
      CustomersTab(key: ValueKey('customers$_nonce')),
      if (showTasks) FieldTasksView(key: ValueKey('tasks$_nonce')),
      const ProfileTab(),
    ];
    final index = _index >= pages.length ? 0 : _index;

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light,
      child: Scaffold(
        body: IndexedStack(index: index, children: pages),
        floatingActionButton: (showTasks && index <= 1)
            ? FloatingActionButton.extended(
                onPressed: _add,
                icon: const Icon(Icons.person_add_alt_1),
                label: const Text('Add customer'),
              )
            : null,
        bottomNavigationBar: NavigationBar(
          selectedIndex: index,
          onDestinationSelected: _select,
          destinations: [
            const NavigationDestination(
              icon: Icon(Icons.dashboard_outlined),
              selectedIcon: Icon(Icons.dashboard),
              label: 'Home',
            ),
            const NavigationDestination(
              icon: Icon(Icons.people_outline),
              selectedIcon: Icon(Icons.people),
              label: 'Customers',
            ),
            if (showTasks)
              const NavigationDestination(
                icon: Icon(Icons.engineering_outlined),
                selectedIcon: Icon(Icons.engineering),
                label: 'Tasks',
              ),
            const NavigationDestination(
              icon: Icon(Icons.person_outline),
              selectedIcon: Icon(Icons.person),
              label: 'Profile',
            ),
          ],
        ),
      ),
    );
  }
}
