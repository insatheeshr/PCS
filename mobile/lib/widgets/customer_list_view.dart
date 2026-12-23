import 'package:flutter/material.dart' hide Text;
import 'package:url_launcher/url_launcher.dart';

import '../api.dart';
import '../fields.dart';
import '../models.dart';
import '../screens/customer_detail_screen.dart';
import '../session.dart';
import '../theme.dart';
import 'common.dart';
import '../i18n.dart';

/// A scrolling list of customer cards that loads more as you scroll.
class CustomerListView extends StatefulWidget {
  const CustomerListView({
    super.key,
    this.serviceId,
    this.q,
    this.status, // 'Active' | 'DeActive' | 'missing'
    this.installation, // 'pending' | 'done'
    this.location, // 'missing' | 'captured'
    this.emptyText = 'No customers found.',
  });

  final int? serviceId;
  final String? q;
  final String? status;
  final String? installation;
  final String? location;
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
        status: widget.status,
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
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          children: [
            const SizedBox(height: 40),
            EmptyState(icon: Icons.people_outline, title: widget.emptyText),
          ],
        ),
      );
    }
    return RefreshIndicator(
      onRefresh: _reload,
      child: ListView.builder(
        controller: _scroll,
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(12, 2, 12, 96),
        itemCount: _items.length + 2,
        itemBuilder: (context, i) {
          if (i == 0) {
            return Padding(
              padding: const EdgeInsets.fromLTRB(6, 2, 4, 4),
              child: Text('$_total customer${_total == 1 ? '' : 's'}',
                  style: const TextStyle(color: pcsMuted, fontWeight: FontWeight.w600)),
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

Future<void> _callNumber(BuildContext context, String number) async {
  final ok = await launchUrl(Uri(scheme: 'tel', path: number));
  if (!ok && context.mounted) showMessage(context, 'Could not open the phone dialer.', error: true);
}

/// Slim two-line card, so many customers fit on one screen.
class _CustomerCard extends StatelessWidget {
  const _CustomerCard({required this.customer, required this.onTap});
  final Customer customer;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final service = Session.instance.serviceById[customer.serviceId];
    final accent = service?.color ?? pcsBlue;
    final fields = (service?.cardFields.isNotEmpty ?? false) ? service!.cardFields : defaultCardFields;
    final values = [
      for (final f in fields)
        if (f != 'name' && f != 'nickname' && f != 'status' && fieldValue(customer, f).isNotEmpty)
          fieldValue(customer, f),
    ];
    final nick = (customer.nickname ?? '').trim();
    final subtitle = [if (nick.isNotEmpty) nick, ...values].join('  ·  ');
    final mobile = (customer.mobile ?? '').trim();

    final Color statusColor;
    final String statusText;
    switch (customer.status) {
      case 'Active':
        statusColor = Colors.green.shade600;
        statusText = 'Active';
      case 'DeActive':
        statusColor = Colors.red.shade600;
        statusText = 'DeActive';
      default:
        statusColor = Colors.grey.shade500;
        statusText = 'No status';
    }

    return Container(
      margin: const EdgeInsets.symmetric(vertical: 3),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: const Color(0xFFE1E8F2)),
        boxShadow: const [BoxShadow(color: Color(0x1A000000), blurRadius: 8, offset: Offset(0, 3))],
      ),
      child: Material(
        color: Colors.transparent,
        borderRadius: BorderRadius.circular(14),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: Container(
            decoration: BoxDecoration(
              border: Border(left: BorderSide(color: accent, width: 5)),
            ),
            padding: const EdgeInsets.fromLTRB(9, 8, 6, 8),
            child: Row(children: [
              Container(
                width: 40,
                height: 40,
                alignment: Alignment.center,
                decoration: BoxDecoration(color: accent.withAlpha(30), borderRadius: BorderRadius.circular(12)),
                child: Text(
                  initialsOf(customer.name),
                  style: TextStyle(color: accent, fontSize: 15, fontWeight: FontWeight.w800),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Row(children: [
                    Flexible(
                      child: Text(
                        customer.name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700, color: pcsDeepBlue),
                      ),
                    ),
                    if (!customer.installationStatus)
                      Padding(
                        padding: const EdgeInsets.only(left: 6),
                        child: Icon(Icons.construction, size: 15, color: Colors.orange.shade700),
                      ),
                    if (customer.locationMissing)
                      Padding(
                        padding: const EdgeInsets.only(left: 4),
                        child: Icon(Icons.location_off, size: 15, color: Colors.amber.shade800),
                      ),
                  ]),
                  if (subtitle.isNotEmpty)
                    Text(
                      subtitle,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(fontSize: 12.5, color: pcsMuted),
                    ),
                ]),
              ),
              const SizedBox(width: 8),
              Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
                Row(mainAxisSize: MainAxisSize.min, children: [
                  Container(
                    width: 7,
                    height: 7,
                    decoration: BoxDecoration(color: statusColor, shape: BoxShape.circle),
                  ),
                  const SizedBox(width: 4),
                  Text(statusText,
                      style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700, color: statusColor)),
                ]),
                if (service != null)
                  Text(service.name,
                      style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700, color: accent)),
              ]),
              if (mobile.isNotEmpty)
                InkWell(
                  customBorder: const CircleBorder(),
                  onTap: () => _callNumber(context, mobile),
                  child: Padding(
                    padding: const EdgeInsets.all(8),
                    child: Icon(Icons.call, size: 20, color: accent),
                  ),
                )
              else
                const SizedBox(width: 10),
            ]),
          ),
        ),
      ),
    );
  }
}
