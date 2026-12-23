import 'package:flutter/material.dart';

import '../theme.dart';
import '../widgets/common.dart';
import '../widgets/customer_list_view.dart';
import '../i18n.dart';

/// To-do list for staff in the field: pending installations, and customers with no saved location.
class FieldTasksView extends StatelessWidget {
  const FieldTasksView({super.key});

  @override
  Widget build(BuildContext context) {
    return DefaultTabController(
      length: 2,
      child: Column(children: [
        PcsHeader(
          title: 'Field tasks',
          subtitle: 'Your to-do list',
          bottomPadding: 18,
          child: Container(
            padding: const EdgeInsets.all(4),
            decoration: BoxDecoration(
              color: Colors.white.withAlpha(45),
              borderRadius: BorderRadius.circular(14),
            ),
            child: TabBar(
              dividerColor: Colors.transparent,
              indicatorSize: TabBarIndicatorSize.tab,
              indicator: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(10)),
              labelColor: pcsBlue,
              unselectedLabelColor: Colors.white,
              labelStyle: const TextStyle(fontWeight: FontWeight.w700),
              tabs: [
                Tab(height: 40, text: tr('Installations')),
                Tab(height: 40, text: tr('Location needed')),
              ],
            ),
          ),
        ),
        const Expanded(
          child: TabBarView(children: [
            CustomerListView(installation: 'pending', emptyText: 'No pending installations. Great work!'),
            CustomerListView(location: 'missing', emptyText: 'Every installed customer has a location.'),
          ]),
        ),
      ]),
    );
  }
}
