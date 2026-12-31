import 'package:flutter/material.dart' hide Text;

import '../api.dart';
import '../screens/renewal_list_screen.dart';
import '../session.dart';
import '../theme.dart';
import '../i18n.dart';

/// Home dashboard card for prepaid services: expired, today, next N days, no expiry date.
class RenewalsCard extends StatefulWidget {
  const RenewalsCard({super.key});

  @override
  State<RenewalsCard> createState() => _RenewalsCardState();
}

class _RenewalsCardState extends State<RenewalsCard> {
  Map<String, dynamic>? _data;
  bool _failed = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final d = await Api.instance.renewalSummary();
      if (mounted) setState(() {
        _data = d;
        _failed = false;
      });
    } on ApiException {
      if (mounted) setState(() => _failed = true);
    }
  }

  Future<void> _open(String window) async {
    await Navigator.of(context).push(MaterialPageRoute(builder: (_) => RenewalListScreen(window: window)));
    _load();
  }

  @override
  Widget build(BuildContext context) {
    final hasPrepaid = Session.instance.services.any((s) => s.isPrepaid && s.isActive);
    if (!hasPrepaid) return const SizedBox.shrink();
    final d = _data;
    int n(String k) => (d?[k] as num?)?.toInt() ?? 0;
    final days = (d?['days'] as num?)?.toInt() ?? 5;
    final grace = (d?['grace_days'] as num?)?.toInt() ?? 15;
    return Card(
      margin: const EdgeInsets.only(top: 14),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            const Icon(Icons.autorenew, color: pcsBlue),
            const SizedBox(width: 8),
            const Expanded(
              child: Text('Renewals',
                  style: TextStyle(fontSize: 15, fontWeight: FontWeight.w800, color: pcsDeepBlue)),
            ),
            if (_failed)
              IconButton(onPressed: _load, icon: const Icon(Icons.refresh, color: pcsMuted), tooltip: tr('Try again')),
          ]),
          const SizedBox(height: 4),
          Text(tr('Prepaid customers to call for renewal'), style: const TextStyle(fontSize: 12.5, color: pcsMuted)),
          const SizedBox(height: 12),
          if (d == null && !_failed)
            const Padding(padding: EdgeInsets.all(12), child: Center(child: CircularProgressIndicator()))
          else ...[
            Row(children: [
              Expanded(
                child: _Tile(
                  label: tr('Expired'),
                  hint: tr('Last $grace days'),
                  value: n('expired'),
                  color: const Color(0xFFB3261E),
                  onTap: () => _open('expired'),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: _Tile(
                  label: tr('Today'),
                  hint: tr('Expires today'),
                  value: n('today'),
                  color: const Color(0xFFD9480F),
                  onTap: () => _open('today'),
                ),
              ),
            ]),
            const SizedBox(height: 8),
            Row(children: [
              Expanded(
                child: _Tile(
                  label: tr('Next $days days'),
                  hint: tr('Expiring soon'),
                  value: n('soon'),
                  color: const Color(0xFF8A5A00),
                  onTap: () => _open('soon'),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: _Tile(
                  label: tr('No expiry date'),
                  hint: tr('Needs a sync'),
                  value: n('missing'),
                  color: pcsMuted,
                  onTap: () => _open('missing'),
                ),
              ),
            ]),
          ],
        ]),
      ),
    );
  }
}

class _Tile extends StatelessWidget {
  const _Tile({required this.label, required this.hint, required this.value, required this.color, required this.onTap});
  final String label;
  final String hint;
  final int value;
  final Color color;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: color.withAlpha(20),
      borderRadius: BorderRadius.circular(12),
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(12, 10, 10, 10),
          child: Row(children: [
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(fontWeight: FontWeight.w700, color: color, fontSize: 13)),
                Text(hint,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontSize: 11.5, color: pcsMuted)),
              ]),
            ),
            Text('$value', style: TextStyle(fontSize: 22, fontWeight: FontWeight.w800, color: color)),
          ]),
        ),
      ),
    );
  }
}
