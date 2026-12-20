import 'dart:async';

import 'package:flutter/material.dart';

import '../theme.dart';
import 'customer_list_view.dart';

/// Search box + filter chips + the customer list. Used on the Customers tab and on pushed list screens.
class CustomerBrowser extends StatefulWidget {
  const CustomerBrowser({super.key, this.serviceId, this.initialQuery, this.initialFilter = 'all'});

  final int? serviceId;
  final String? initialQuery;
  final String initialFilter;

  @override
  State<CustomerBrowser> createState() => _CustomerBrowserState();
}

class _CustomerBrowserState extends State<CustomerBrowser> {
  static const Map<String, String> _filters = {
    'all': 'All',
    'active': 'Active',
    'deactive': 'DeActive',
    'pending': 'Pending install',
    'nolocation': 'No location',
    'nostatus': 'No status',
  };

  late final TextEditingController _ctl;
  Timer? _debounce;
  late String _q;
  late String _filter;

  @override
  void initState() {
    super.initState();
    _q = (widget.initialQuery ?? '').trim();
    _ctl = TextEditingController(text: _q);
    _filter = _filters.containsKey(widget.initialFilter) ? widget.initialFilter : 'all';
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _ctl.dispose();
    super.dispose();
  }

  void _changed(String value) {
    setState(() {}); // shows or hides the clear button
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 400), () {
      if (mounted) setState(() => _q = value.trim());
    });
  }

  void _clear() {
    _debounce?.cancel();
    _ctl.clear();
    setState(() => _q = '');
  }

  String? get _status {
    switch (_filter) {
      case 'active':
        return 'Active';
      case 'deactive':
        return 'DeActive';
      case 'nostatus':
        return 'missing';
      default:
        return null;
    }
  }

  @override
  Widget build(BuildContext context) {
    return Column(children: [
      Padding(
        padding: const EdgeInsets.fromLTRB(16, 14, 16, 8),
        child: TextField(
          controller: _ctl,
          textInputAction: TextInputAction.search,
          onChanged: _changed,
          onSubmitted: (v) {
            _debounce?.cancel();
            setState(() => _q = v.trim());
          },
          decoration: InputDecoration(
            hintText: 'Search name, phone or any detail',
            prefixIcon: const Icon(Icons.search),
            suffixIcon: _ctl.text.isEmpty
                ? null
                : IconButton(icon: const Icon(Icons.close), onPressed: _clear),
          ),
        ),
      ),
      SizedBox(
        height: 42,
        child: ListView(
          scrollDirection: Axis.horizontal,
          padding: const EdgeInsets.symmetric(horizontal: 16),
          children: [
            for (final e in _filters.entries)
              Padding(
                padding: const EdgeInsets.only(right: 8),
                child: ChoiceChip(
                  label: Text(e.value),
                  selected: _filter == e.key,
                  showCheckmark: false,
                  selectedColor: pcsBlue,
                  backgroundColor: Colors.white,
                  side: BorderSide(color: _filter == e.key ? pcsBlue : const Color(0xFFD5DEEA)),
                  labelStyle: TextStyle(
                    fontWeight: FontWeight.w600,
                    color: _filter == e.key ? Colors.white : pcsDeepBlue,
                  ),
                  onSelected: (_) => setState(() => _filter = e.key),
                ),
              ),
          ],
        ),
      ),
      const SizedBox(height: 4),
      Expanded(
        child: CustomerListView(
          key: ValueKey('$_q|$_filter|${widget.serviceId}'),
          serviceId: widget.serviceId,
          q: _q.isEmpty ? null : _q,
          status: _status,
          installation: _filter == 'pending' ? 'pending' : null,
          location: _filter == 'nolocation' ? 'missing' : null,
          emptyText: _q.isEmpty ? 'No customers found.' : 'No customers match "$_q".',
        ),
      ),
    ]);
  }
}
