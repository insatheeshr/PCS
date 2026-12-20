import 'package:flutter/material.dart';

import '../widgets/customer_list_view.dart';

/// To-do list for staff in the field: pending installations, and customers with no saved location.
class FieldTasksScreen extends StatelessWidget {
  const FieldTasksScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return DefaultTabController(
      length: 2,
      child: Scaffold(
        appBar: AppBar(
          title: const Text('Field tasks'),
          bottom: const TabBar(
            indicatorColor: Colors.white,
            labelColor: Colors.white,
            unselectedLabelColor: Colors.white70,
            tabs: [Tab(text: 'Installations'), Tab(text: 'Location needed')],
          ),
        ),
        body: const TabBarView(children: [
          CustomerListView(installation: 'pending', emptyText: 'No pending installations.'),
          CustomerListView(location: 'missing', emptyText: 'Every installed customer has a location.'),
        ]),
      ),
    );
  }
}
