import 'package:flutter/material.dart';

import '../widgets/common.dart';
import '../widgets/customer_browser.dart';

class CustomersTab extends StatelessWidget {
  const CustomersTab({super.key});

  @override
  Widget build(BuildContext context) {
    return const Column(children: [
      PcsHeader(title: 'Customers', subtitle: 'Search and filter', bottomPadding: 20),
      Expanded(child: CustomerBrowser()),
    ]);
  }
}
