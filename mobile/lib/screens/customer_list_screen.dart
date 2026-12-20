import 'package:flutter/material.dart';

import '../widgets/customer_list_view.dart';

class CustomerListScreen extends StatelessWidget {
  const CustomerListScreen({super.key, required this.title, this.serviceId, this.q});

  final String title;
  final int? serviceId;
  final String? q;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(title)),
      body: CustomerListView(serviceId: serviceId, q: q),
    );
  }
}
