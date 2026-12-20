import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../api.dart';
import '../fields.dart';
import '../models.dart';
import '../screens/customer_detail_screen.dart';
import '../session.dart';
import '../theme.dart';
import 'common.dart';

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
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 96),
        itemCount: _items.length + 2,
        itemBuilder: (context, i) {
          if (i == 0) {
            return Padding(
              padding: const EdgeInsets.fromLTRB(4, 4, 4, 6),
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

IconData? _iconFor(String key) {
  switch (key) {
    case 'mobile':
      return Icons.phone_outlined;
    case 'plan':
    case 'plan_type':
      return Icons.speed_outlined;
    case 'address':
      return Icons.location_on_outlined;
    case 'email':
      return Icons.mail_outline;
    case 'pon_id':
      return Icons.router_outlined;
    case 'mac':
      return Icons.memory_outlined;
    case 'isp_user_id':
      return Icons.badge_outlined;
    case 'install_date':
      return Icons.event_outlined;
    default:
      return null;
  }
}

class _CustomerCard extends StatelessWidget {
  const _CustomerCard({required this.customer, required this.onTap});
  final Customer customer;
  final VoidCallback onTap;

  Widget _fieldRow(String key) {
    final icon = _iconFor(key);
    final value = fieldValue(customer, key);
    return Padding(
      padding: const EdgeInsets.only(top: 4),
      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        if (icon != null) ...[
          Icon(icon, size: 15, color: pcsMuted),
          const SizedBox(width: 6),
        ],
        Expanded(
          child: Text(
            icon != null ? value : '${labelFor(key)}: $value',
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(fontSize: 13, color: Color(0xFF2B3A4F)),
          ),
        ),
      ]),
    );
  }

  @override
  Widget build(BuildContext context) {
    final service = Session.instance.serviceById[customer.serviceId];
    final accent = service?.color ?? pcsBlue;
    final fields = (service?.cardFields.isNotEmpty ?? false) ? service!.cardFields : defaultCardFields;
    final shown = fields.where((f) => f != 'name' && f != 'nickname' && f != 'status').toList();
    final nick = (customer.nickname ?? '').trim();
    final mobile = (customer.mobile ?? '').trim();
    final sub = [if (nick.isNotEmpty) nick, if (service != null) service.name].join('  ·  ');
    final needsTag = !customer.installationStatus || customer.locationMissing;

    return Card(
      margin: const EdgeInsets.symmetric(vertical: 5),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(14, 12, 6, 12),
          child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            InitialsAvatar(name: customer.name, color: accent, size: 46),
            const SizedBox(width: 12),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Row(children: [
                  Expanded(
                    child: Text(
                      customer.name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700, color: pcsDeepBlue),
                    ),
                  ),
                  const SizedBox(width: 8),
                  StatusPill(customer.status),
                ]),
                if (sub.isNotEmpty)
                  Padding(
                    padding: const EdgeInsets.only(top: 2),
                    child: Text(sub, style: const TextStyle(fontSize: 12.5, color: pcsMuted)),
                  ),
                for (final f in shown)
                  if (fieldValue(customer, f).isNotEmpty) _fieldRow(f),
                if (needsTag)
                  Padding(
                    padding: const EdgeInsets.only(top: 8),
                    child: Wrap(spacing: 6, runSpacing: 4, children: [
                      if (!customer.installationStatus)
                        Pill('Pending install',
                            background: Colors.orange.shade50, foreground: Colors.orange.shade900),
                      if (customer.locationMissing) const NoLocationPill(),
                    ]),
                  ),
              ]),
            ),
            if (mobile.isNotEmpty)
              IconButton(
                tooltip: 'Call',
                icon: const Icon(Icons.call_outlined, color: pcsBlue),
                onPressed: () => _callNumber(context, mobile),
              )
            else
              const SizedBox(width: 8),
          ]),
        ),
      ),
    );
  }
}
