import 'package:flutter/material.dart';

import '../widgets/common.dart';
import '../widgets/customer_browser.dart';

class CustomerListScreen extends StatelessWidget {
  const CustomerListScreen({super.key, required this.title, this.serviceId, this.q, this.filter = 'all'});

  final String title;
  final int? serviceId;
  final String? q;
  final String filter;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: pcsAppBar(title),
      body: CustomerBrowser(serviceId: serviceId, initialQuery: q, initialFilter: filter),
    );
  }
}
