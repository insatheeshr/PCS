import 'package:flutter/material.dart' hide Text;

import '../api.dart';
import '../models.dart';
import '../session.dart';
import '../theme.dart';
import '../widgets/common.dart';
import '../widgets/renewals_card.dart';
import 'customer_list_screen.dart';
import '../i18n.dart';

int _n(dynamic v) => (v as num?)?.toInt() ?? 0;

class DashboardTab extends StatefulWidget {
  const DashboardTab({super.key, required this.onGoTasks, required this.onGoProfile});

  final VoidCallback onGoTasks;
  final VoidCallback onGoProfile;

  @override
  State<DashboardTab> createState() => _DashboardTabState();
}

class _DashboardTabState extends State<DashboardTab> {
  final _search = TextEditingController();
  Map<String, dynamic>? _dash;
  String? _error;
  bool _loading = true;
  int _refreshTick = 0; // a new value redraws the renewals card

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
      _refreshTick++;
    });
    try {
      final d = await Api.instance.dashboard();
      if (mounted) setState(() => _dash = d);
    } on ApiException catch (e) {
      if (mounted) setState(() => _error = e.message);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  void _open(String title, {int? serviceId, String filter = 'all', String? q}) {
    Navigator.of(context)
        .push(MaterialPageRoute(
          builder: (_) => CustomerListScreen(title: title, serviceId: serviceId, filter: filter, q: q),
        ))
        .then((_) => _load());
  }

  void _doSearch(String text) {
    final q = text.trim();
    if (q.isEmpty) return;
    _open('Search', q: q);
  }

  Widget _searchField() {
    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        boxShadow: const [BoxShadow(color: Color(0x33000000), blurRadius: 14, offset: Offset(0, 6))],
      ),
      child: TextField(
        controller: _search,
        textInputAction: TextInputAction.search,
        onSubmitted: _doSearch,
        decoration: InputDecoration(
          hintText: tr('Search name, phone or any detail'),
          filled: false,
          border: InputBorder.none,
          enabledBorder: InputBorder.none,
          focusedBorder: InputBorder.none,
          prefixIcon: const Icon(Icons.search),
          suffixIcon: IconButton(
            icon: const Icon(Icons.arrow_forward_rounded, color: pcsBlue),
            onPressed: () => _doSearch(_search.text),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final user = Session.instance.user!;
    final name = user.fullName.isEmpty ? user.username : user.fullName;
    return RefreshIndicator(
      onRefresh: _load,
      child: ListView(
        padding: EdgeInsets.zero,
        physics: const AlwaysScrollableScrollPhysics(),
        children: [
          PcsHeader(
            title: name,
            subtitle: 'Hello,',
            bottomPadding: 26,
            trailing: GestureDetector(
              onTap: widget.onGoProfile,
              child: InitialsAvatar(name: name, onDark: true, size: 46),
            ),
            child: _searchField(),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 18, 16, 24),
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: _content()),
          ),
        ],
      ),
    );
  }

  List<Widget> _content() {
    final d = _dash;
    if (_loading && d == null) {
      return const [Padding(padding: EdgeInsets.all(48), child: Center(child: CircularProgressIndicator()))];
    }
    if (d == null) {
      return [ErrorBox(message: _error ?? 'Could not load the dashboard.', onRetry: _load)];
    }
    final session = Session.instance;
    final services = (d['by_service'] as List).cast<Map<String, dynamic>>();
    final pending = _n(d['pending_installations']);
    final na = d['needs_attention'];

    return [
      Row(children: [
        Expanded(child: _StatTile('Total', _n(d['total']), Icons.people_alt_outlined, pcsBlue)),
        const SizedBox(width: 10),
        Expanded(child: _StatTile('Active', _n(d['active']), Icons.check_circle_outline, Colors.green.shade700)),
        const SizedBox(width: 10),
        Expanded(child: _StatTile('Deactive', _n(d['deactive']), Icons.pause_circle_outline, Colors.red.shade600)),
      ]),
      RenewalsCard(key: ValueKey(_refreshTick)),
      const SizedBox(height: 14),
      if (session.canWrite) ...[
        _PendingBanner(count: pending, onTap: widget.onGoTasks),
        const SizedBox(height: 14),
      ],
      Card(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            const Row(children: [
              Icon(Icons.trending_up_rounded, color: pcsBlue),
              SizedBox(width: 8),
              Text('New installations',
                  style: TextStyle(fontSize: 15, fontWeight: FontWeight.w800, color: pcsDeepBlue)),
            ]),
            const SizedBox(height: 14),
            Row(children: [
              Expanded(child: _MiniStat('This week', _n(d['new_this_week']))),
              Expanded(child: _MiniStat('This month', _n(d['new_this_month']))),
              Expanded(child: _MiniStat('Last month', _n(d['new_last_month']))),
            ]),
          ]),
        ),
      ),
      if (na is Map) ..._attention(na),
      const SectionTitle('Services'),
      for (final s in services) _ServiceCard(data: s, onTap: () => _open(s['name'] as String, serviceId: _n(s['service_id']))),
      if (services.isEmpty)
        const EmptyState(
          icon: Icons.wifi_off_outlined,
          title: 'No services yet',
          subtitle: 'Ask the admin to give you access to a service.',
        ),
    ];
  }

  List<Widget> _attention(Map na) {
    final rows = <Widget>[];
    void add(IconData icon, String label, int n, VoidCallback? onTap) {
      if (n > 0) rows.add(_AttentionRow(icon: icon, label: label, count: n, onTap: onTap));
    }

    add(Icons.help_outline, 'Status missing', _n(na['status_missing']),
        () => _open('No status', filter: 'nostatus'));
    add(Icons.location_off_outlined, 'Location not captured', _n(na['location_missing']),
        () => _open('Location needed', filter: 'nolocation'));
    add(Icons.phone_disabled, 'Mobile number missing', _n(na['mobile_missing']), null);
    add(Icons.copy_all, 'Duplicate mobile numbers', _n(na['duplicate_mobiles']), null);

    return [
      const SectionTitle('Needs attention'),
      Card(
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 6),
          child: rows.isEmpty
              ? const ListTile(
                  leading: Icon(Icons.verified_outlined, color: Colors.green),
                  title: Text('Everything looks good'),
                )
              : Column(children: rows),
        ),
      ),
    ];
  }
}

class _StatTile extends StatelessWidget {
  const _StatTile(this.label, this.value, this.icon, this.color);
  final String label;
  final int value;
  final IconData icon;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Container(
            width: 38,
            height: 38,
            decoration: BoxDecoration(color: color.withAlpha(30), shape: BoxShape.circle),
            child: Icon(icon, color: color, size: 22),
          ),
          const SizedBox(height: 10),
          Text('$value', style: TextStyle(fontSize: 26, fontWeight: FontWeight.w800, color: color)),
          Text(label, style: const TextStyle(fontSize: 12.5, color: pcsMuted, fontWeight: FontWeight.w600)),
        ]),
      ),
    );
  }
}

class _MiniStat extends StatelessWidget {
  const _MiniStat(this.label, this.value);
  final String label;
  final int value;

  @override
  Widget build(BuildContext context) {
    return Column(children: [
      Text('$value', style: const TextStyle(fontSize: 24, fontWeight: FontWeight.w800, color: pcsDeepBlue)),
      const SizedBox(height: 2),
      Text(label, style: const TextStyle(fontSize: 12.5, color: pcsMuted)),
    ]);
  }
}

class _PendingBanner extends StatelessWidget {
  const _PendingBanner({required this.count, required this.onTap});
  final int count;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final done = count == 0;
    final colors = done
        ? [const Color(0xFF2E9E6B), const Color(0xFF1E7B50)]
        : [const Color(0xFFF59E0B), const Color(0xFFEA580C)];
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(18),
      child: Ink(
        decoration: BoxDecoration(
          gradient: LinearGradient(colors: colors),
          borderRadius: BorderRadius.circular(18),
        ),
        padding: const EdgeInsets.all(16),
        child: Row(children: [
          Container(
            width: 46,
            height: 46,
            decoration: BoxDecoration(color: Colors.white.withAlpha(50), shape: BoxShape.circle),
            child: Icon(done ? Icons.task_alt : Icons.engineering_outlined, color: Colors.white),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(
                done ? 'All installations done' : '$count installation${count == 1 ? '' : 's'} pending',
                style: const TextStyle(color: Colors.white, fontSize: 16, fontWeight: FontWeight.w800),
              ),
              Text('Open your field tasks',
                  style: TextStyle(color: Colors.white.withAlpha(220), fontSize: 13)),
            ]),
          ),
          const Icon(Icons.chevron_right, color: Colors.white),
        ]),
      ),
    );
  }
}

class _AttentionRow extends StatelessWidget {
  const _AttentionRow({required this.icon, required this.label, required this.count, this.onTap});
  final IconData icon;
  final String label;
  final int count;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return ListTile(
      onTap: onTap,
      leading: Container(
        width: 38,
        height: 38,
        decoration: BoxDecoration(color: Colors.amber.shade50, shape: BoxShape.circle),
        child: Icon(icon, color: Colors.amber.shade900, size: 20),
      ),
      title: Text(label, style: const TextStyle(fontWeight: FontWeight.w600)),
      trailing: Row(mainAxisSize: MainAxisSize.min, children: [
        Pill('$count', background: Colors.amber.shade100, foreground: Colors.amber.shade900),
        if (onTap != null) const Icon(Icons.chevron_right, color: pcsMuted),
      ]),
    );
  }
}

class _ServiceCard extends StatelessWidget {
  const _ServiceCard({required this.data, required this.onTap});
  final Map<String, dynamic> data;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final color = colorFromHex((data['color'] ?? '#185FA5') as String);
    final name = (data['name'] ?? '') as String;
    final total = _n(data['total']);
    final active = _n(data['active']);
    final deactive = _n(data['deactive']);
    final ratio = total == 0 ? 0.0 : active / total;
    return Card(
      margin: const EdgeInsets.symmetric(vertical: 5),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Column(children: [
            Row(children: [
              Container(
                width: 46,
                height: 46,
                alignment: Alignment.center,
                decoration: BoxDecoration(color: color.withAlpha(32), borderRadius: BorderRadius.circular(14)),
                child: Text(
                  name.isEmpty ? '?' : name.substring(0, 1).toUpperCase(),
                  style: TextStyle(fontSize: 20, fontWeight: FontWeight.w800, color: color),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(name,
                      style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800, color: pcsDeepBlue)),
                  Text('$active active  ·  $deactive deactive',
                      style: const TextStyle(fontSize: 12.5, color: pcsMuted)),
                ]),
              ),
              Text('$total', style: TextStyle(fontSize: 24, fontWeight: FontWeight.w800, color: color)),
              const Icon(Icons.chevron_right, color: pcsMuted),
            ]),
            const SizedBox(height: 12),
            LinearProgressIndicator(
              value: ratio,
              minHeight: 6,
              borderRadius: BorderRadius.circular(6),
              color: color,
              backgroundColor: color.withAlpha(32),
            ),
          ]),
        ),
      ),
    );
  }
}
