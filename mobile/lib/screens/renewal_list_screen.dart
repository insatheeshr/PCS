import 'package:flutter/material.dart' hide Text;

import '../api.dart';
import '../fields.dart';
import '../models.dart';
import '../session.dart';
import '../theme.dart';
import '../widgets/common.dart';
import '../widgets/renewal_actions.dart';
import 'customer_detail_screen.dart';
import '../i18n.dart';

const renewalTitles = {
  'expired': 'Expired',
  'today': 'Expires today',
  'soon': 'Expiring soon',
  'missing': 'No expiry date',
};

/// Customers of prepaid services for one renewal tile, soonest expiry first.
class RenewalListScreen extends StatefulWidget {
  const RenewalListScreen({super.key, required this.window, this.serviceId});
  final String window; // expired | today | soon | missing
  final int? serviceId;

  @override
  State<RenewalListScreen> createState() => _RenewalListScreenState();
}

class _RenewalListScreenState extends State<RenewalListScreen> {
  final _scroll = ScrollController();
  final List<Customer> _items = [];
  int _total = 0;
  bool _loading = false;
  String? _error;
  int? _serviceId;

  List<Service> get _prepaid => Session.instance.services.where((s) => s.isPrepaid && s.isActive).toList();

  @override
  void initState() {
    super.initState();
    _serviceId = widget.serviceId;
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
          serviceId: _serviceId, renewal: widget.window, offset: _items.length);
      if (!mounted) return;
      setState(() {
        _items.addAll(page.items);
        _total = page.total;
      });
    } on ApiException catch (e) {
      if (mounted) setState(() => _error = e.message);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  void _replace(Customer updated) {
    final i = _items.indexWhere((x) => x.id == updated.id);
    if (i >= 0) setState(() => _items[i] = updated);
  }

  void _remove(Customer c) {
    setState(() {
      _items.removeWhere((x) => x.id == c.id);
      _total = _total > 0 ? _total - 1 : 0;
    });
  }

  @override
  Widget build(BuildContext context) {
    final title = renewalTitles[widget.window] ?? 'Renewals';
    return Scaffold(
        appBar: pcsAppBar(tr(title)),
        body: Column(children: [
          if (_prepaid.length > 1)
            SizedBox(
              height: 54,
              child: ListView(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.fromLTRB(12, 10, 12, 4),
                children: [
                  _chip(tr('All services'), null, pcsBlue),
                  for (final s in _prepaid) _chip(s.name, s.id, s.color),
                ],
              ),
            ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 4),
            child: Row(children: [
              Text(tr('$_total customers'), style: const TextStyle(color: pcsMuted, fontWeight: FontWeight.w600)),
            ]),
          ),
          Expanded(child: _list()),
        ]),
    );
  }

  Widget _chip(String label, int? id, Color color) {
    final selected = _serviceId == id;
    return Padding(
      padding: const EdgeInsets.only(right: 8),
      child: ChoiceChip(
        label: Text(label),
        selected: selected,
        selectedColor: color.withAlpha(38),
        side: BorderSide(color: selected ? color : const Color(0xFFE1E8F2)),
        onSelected: (_) {
          setState(() => _serviceId = id);
          _reload();
        },
      ),
    );
  }

  Widget _list() {
    if (_error != null && _items.isEmpty) {
      return ListView(children: [ErrorBox(message: _error!, onRetry: _reload)]);
    }
    if (!_loading && _items.isEmpty) {
      return RefreshIndicator(
        onRefresh: _reload,
        child: ListView(children: const [
          EmptyState(icon: Icons.event_available, title: 'Nothing here', subtitle: 'No customers in this list right now.'),
        ]),
      );
    }
    return RefreshIndicator(
      onRefresh: _reload,
      child: ListView.builder(
        controller: _scroll,
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(12, 4, 12, 24),
        itemCount: _items.length + (_loading ? 1 : 0),
        itemBuilder: (context, i) {
          if (i >= _items.length) {
            return const Padding(padding: EdgeInsets.all(16), child: Center(child: CircularProgressIndicator()));
          }
          return _RenewalCard(
            customer: _items[i],
            onChanged: _replace,
            onRemoved: _remove,
          );
        },
      ),
    );
  }
}

class _RenewalCard extends StatelessWidget {
  const _RenewalCard({required this.customer, required this.onChanged, required this.onRemoved});
  final Customer customer;
  final ValueChanged<Customer> onChanged;
  final ValueChanged<Customer> onRemoved;

  @override
  Widget build(BuildContext context) {
    final c = customer;
    final service = serviceOf(c);
    final accent = service?.color ?? pcsBlue;
    final color = daysLeftColor(c.daysLeft);
    final session = Session.instance;
    final plan = planText(c);
    return Container(
      margin: const EdgeInsets.symmetric(vertical: 4),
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
          onTap: () async {
            await Navigator.of(context)
                .push(MaterialPageRoute(builder: (_) => CustomerDetailScreen(customerId: c.id)));
            try {
              onChanged(await Api.instance.customer(c.id));
            } catch (_) {}
          },
          child: Container(
            decoration: BoxDecoration(border: Border(left: BorderSide(color: accent, width: 5))),
            padding: const EdgeInsets.fromLTRB(12, 10, 6, 6),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(c.name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700)),
                    const SizedBox(height: 2),
                    Text(
                      [c.ispUserId, if (c.mobile != null) c.mobile!, if (plan.isNotEmpty) plan].join('  ·  '),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(fontSize: 12.5, color: pcsMuted),
                    ),
                  ]),
                ),
                const SizedBox(width: 8),
                Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                    decoration: BoxDecoration(
                      color: color.withAlpha(26),
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: Text(daysLeftText(c.daysLeft),
                        style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700, color: color)),
                  ),
                  const SizedBox(height: 3),
                  Text(formatDate(c.expiryDate), style: const TextStyle(fontSize: 12, color: pcsMuted)),
                ]),
              ]),
              if (c.renewalNote != null && c.renewalNote!.isNotEmpty)
                Padding(
                  padding: const EdgeInsets.only(top: 6, right: 6),
                  child: Row(children: [
                    const Icon(Icons.sticky_note_2_outlined, size: 14, color: pcsMuted),
                    const SizedBox(width: 4),
                    Expanded(
                      child: Text(
                        '${c.renewalNote}${c.renewalNoteBy != null ? '  ·  ${c.renewalNoteBy}' : ''}'
                        '${c.renewalNoteAt != null ? ', ${formatDate(c.renewalNoteAt!.substring(0, 10))}' : ''}',
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(fontSize: 12, color: pcsDeepBlue, fontStyle: FontStyle.italic),
                      ),
                    ),
                  ]),
                ),
              const SizedBox(height: 4),
              Row(children: [
                _Action(icon: Icons.call_outlined, label: 'Call', onTap: () => callCustomer(context, c)),
                _Action(icon: Icons.sms_outlined, label: 'Message', onTap: () => textCustomer(context, c)),
                _Action(icon: Icons.autorenew, label: 'Renew', onTap: () => openRenewalSite(context, c)),
                const Spacer(),
                if (session.canWrite)
                  PopupMenuButton<String>(
                    icon: const Icon(Icons.more_vert, color: pcsMuted),
                    onSelected: (v) async {
                      if (v == 'note') {
                        final u = await addRenewalNote(context, c);
                        if (u != null) onChanged(u);
                      } else if (v == 'off') {
                        if (await deactivateCustomer(context, c)) onRemoved(c);
                      }
                    },
                    itemBuilder: (_) => [
                      PopupMenuItem(value: 'note', child: Text(tr('Add note'))),
                      PopupMenuItem(value: 'off', child: Text(tr('Deactivate'))),
                    ],
                  ),
              ]),
            ]),
          ),
        ),
      ),
    );
  }
}

class _Action extends StatelessWidget {
  const _Action({required this.icon, required this.label, required this.onTap});
  final IconData icon;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return TextButton.icon(
      onPressed: onTap,
      icon: Icon(icon, size: 18),
      label: Text(label),
      style: TextButton.styleFrom(
        foregroundColor: pcsBlue,
        padding: const EdgeInsets.symmetric(horizontal: 8),
        minimumSize: const Size(0, 36),
        visualDensity: VisualDensity.compact,
      ),
    );
  }
}
