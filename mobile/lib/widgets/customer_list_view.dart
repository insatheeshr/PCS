import 'package:flutter/material.dart';

import '../api.dart';
import '../fields.dart';
import '../models.dart';
import '../screens/customer_detail_screen.dart';
import '../session.dart';
import 'common.dart';

/// A scrolling list of customer cards that loads more as you scroll.
class CustomerListView extends StatefulWidget {
  const CustomerListView({
    super.key,
    this.serviceId,
    this.q,
    this.installation,
    this.location,
    this.emptyText = 'No customers found.',
  });

  final int? serviceId;
  final String? q;
  final String? installation; // 'pending' | 'done'
  final String? location; // 'missing' | 'captured'
  final String emptyText;

  @override
  State<CustomerListView> createState() => _CustomerListViewState();
}

class _CustomerListViewState extends State<CustomerListView> {
  final _scroll = ScrollController();
  final List<Customer> _items = [];
  int _total = 0;
  bool _loading = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _scroll.addListener(() {
      if (_scroll.position.pixels > _scroll.position.maxScrollExtent - 300) _loadMore();
    });
    _reload();
  }

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  Future<void> _reload() async {
    setState(() {
      _items.clear();
      _total = 0;
      _error = null;
    });
    await _loadMore();
  }

  Future<void> _loadMore() async {
    if (_loading) return;
    if (_items.isNotEmpty && _items.length >= _total) return;
    setState(() => _loading = true);
    try {
      final page = await Api.instance.customers(
        serviceId: widget.serviceId,
        q: widget.q,
        installation: widget.installation,
        location: widget.location,
        offset: _items.length,
      );
      if (!mounted) return;
      setState(() {
        _items.addAll(page.items);
        _total = page.total;
        _error = null;
      });
    } on ApiException catch (e) {
      if (mounted) setState(() => _error = e.message);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _open(Customer c) async {
    await Navigator.of(context).push(MaterialPageRoute(builder: (_) => CustomerDetailScreen(customerId: c.id)));
    if (mounted) _reload();
  }

  @override
  Widget build(BuildContext context) {
    if (_error != null && _items.isEmpty) {
      return ErrorBox(message: _error!, onRetry: _reload);
    }
    if (_items.isEmpty && _loading) {
      return const Center(child: CircularProgressIndicator());
    }
    if (_items.isEmpty) {
      return RefreshIndicator(
        onRefresh: _reload,
        child: ListView(children: [
          Padding(padding: const EdgeInsets.all(32), child: Center(child: Text(widget.emptyText))),
        ]),
      );
    }
    return RefreshIndicator(
      onRefresh: _reload,
      child: ListView.builder(
        controller: _scroll,
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(12, 8, 12, 96),
        itemCount: _items.length + 2,
        itemBuilder: (context, i) {
          if (i == 0) {
            return Padding(
              padding: const EdgeInsets.only(bottom: 6),
              child: Text('$_total customer${_total == 1 ? '' : 's'}',
                  style: Theme.of(context).textTheme.bodySmall),
            );
          }
          if (i == _items.length + 1) {
            if (_error != null) {
              return TextButton(onPressed: _loadMore, child: Text('$_error  (tap to retry)'));
            }
            return _loading
                ? const Padding(padding: EdgeInsets.all(16), child: Center(child: CircularProgressIndicator()))
                : const SizedBox.shrink();
          }
          final c = _items[i - 1];
          return _CustomerCard(customer: c, onTap: () => _open(c));
        },
      ),
    );
  }
}

class _CustomerCard extends StatelessWidget {
  const _CustomerCard({required this.customer, required this.onTap});
  final Customer customer;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final service = Session.instance.serviceById[customer.serviceId];
    final fields = (service?.cardFields.isNotEmpty ?? false) ? service!.cardFields : defaultCardFields;
    final shown = fields.where((f) => f != 'name' && f != 'nickname' && f != 'status').toList();
    final nick = (customer.nickname ?? '').trim();

    return Card(
      margin: const EdgeInsets.only(bottom: 8),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: IntrinsicHeight(
          child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Container(width: 5, color: service?.color ?? Colors.blue),
            Expanded(
              child: Padding(
                padding: const EdgeInsets.all(12),
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Row(children: [
                    Expanded(
                      child: Text(
                        customer.name,
                        style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
                      ),
                    ),
                    StatusPill(customer.status),
                  ]),
                  const SizedBox(height: 4),
                  Wrap(spacing: 6, runSpacing: 4, children: [
                    if (nick.isNotEmpty) Pill(nick, background: pcsTagBg, foreground: pcsTagFg),
                    if (service != null)
                      Pill(service.name, background: Colors.grey.shade200, foreground: Colors.grey.shade800),
                    if (!customer.installationStatus)
                      Pill('Pending install', background: Colors.orange.shade50, foreground: Colors.orange.shade900),
                    if (customer.locationMissing) const NoLocationPill(),
                  ]),
                  const SizedBox(height: 6),
                  for (final f in shown)
                    if (fieldValue(customer, f).isNotEmpty)
                      Padding(
                        padding: const EdgeInsets.only(top: 2),
                        child: Text('${labelFor(f)}: ${fieldValue(customer, f)}',
                            style: const TextStyle(fontSize: 13)),
                      ),
                ]),
              ),
            ),
          ]),
        ),
      ),
    );
  }
}

const Color pcsTagBg = Color(0xFFE6F1FB);
const Color pcsTagFg = Color(0xFF0C447C);
