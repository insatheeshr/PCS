import 'package:flutter/material.dart';

import '../api.dart';
import '../models.dart';
import '../session.dart';
import '../theme.dart';
import '../widgets/common.dart';
import 'change_password_screen.dart';
import 'customer_form_screen.dart';
import 'customer_list_screen.dart';
import 'field_tasks_screen.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  final _search = TextEditingController();
  Map<String, dynamic>? _dash;
  String? _error;
  bool _loading = true;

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

  void _doSearch(String text) {
    final q = text.trim();
    if (q.isEmpty) return;
    Navigator.of(context)
        .push(MaterialPageRoute(builder: (_) => CustomerListScreen(title: 'Search: $q', q: q)))
        .then((_) => _load());
  }

  Future<void> _add() async {
    final saved = await Navigator.of(context).push<bool>(MaterialPageRoute(builder: (_) => const CustomerFormScreen()));
    if (saved == true) _load();
  }

  @override
  Widget build(BuildContext context) {
    final session = Session.instance;
    final user = session.user!;
    final d = _dash;

    return Scaffold(
      appBar: AppBar(
        title: const Text('PCS'),
        actions: [
          PopupMenuButton<String>(
            onSelected: (v) {
              if (v == 'password') {
                Navigator.of(context).push(MaterialPageRoute(builder: (_) => const ChangePasswordScreen()));
              } else if (v == 'signout') {
                session.signOut();
              }
            },
            itemBuilder: (_) => const [
              PopupMenuItem(value: 'password', child: Text('Change password')),
              PopupMenuItem(value: 'signout', child: Text('Sign out')),
            ],
          ),
        ],
      ),
      floatingActionButton: session.canWrite
          ? FloatingActionButton.extended(
              onPressed: _add,
              icon: const Icon(Icons.person_add),
              label: const Text('Add customer'),
            )
          : null,
      body: RefreshIndicator(
        onRefresh: _load,
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 96),
          children: [
            Text('Hello, ${user.fullName.isEmpty ? user.username : user.fullName}',
                style: Theme.of(context).textTheme.titleMedium),
            Text(user.role[0].toUpperCase() + user.role.substring(1),
                style: Theme.of(context).textTheme.bodySmall),
            const SizedBox(height: 12),
            TextField(
              controller: _search,
              textInputAction: TextInputAction.search,
              onSubmitted: _doSearch,
              decoration: InputDecoration(
                hintText: 'Search name, phone or any detail',
                prefixIcon: const Icon(Icons.search),
                filled: true,
                fillColor: Colors.white,
                suffixIcon: IconButton(icon: const Icon(Icons.arrow_forward), onPressed: () => _doSearch(_search.text)),
              ),
            ),
            const SizedBox(height: 16),
            if (_loading && d == null) const Padding(padding: EdgeInsets.all(32), child: Center(child: CircularProgressIndicator())),
            if (_error != null) ...[
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 24),
                child: ErrorBox(message: _error!, onRetry: _load),
              ),
            ],
            if (d != null) ...[
              Row(children: [
                _Stat('Total', d['total'], pcsBlue),
                const SizedBox(width: 8),
                _Stat('Active', d['active'], Colors.green.shade700),
                const SizedBox(width: 8),
                _Stat('Deactive', d['deactive'], Colors.red.shade700),
              ]),
              const SizedBox(height: 16),
              if (session.canWrite)
                Card(
                  child: ListTile(
                    leading: const Icon(Icons.engineering, color: pcsBlue),
                    title: const Text('Field tasks'),
                    subtitle: Text('${d['pending_installations'] ?? 0} installations pending'),
                    trailing: const Icon(Icons.chevron_right),
                    onTap: () => Navigator.of(context)
                        .push(MaterialPageRoute(builder: (_) => const FieldTasksScreen()))
                        .then((_) => _load()),
                  ),
                ),
              const SizedBox(height: 8),
              Text('Services', style: Theme.of(context).textTheme.titleMedium),
              const SizedBox(height: 8),
              for (final s in (d['by_service'] as List).cast<Map<String, dynamic>>())
                Card(
                  child: ListTile(
                    leading: CircleAvatar(radius: 8, backgroundColor: colorFromHex(s['color'] as String)),
                    title: Text(s['name'] as String, style: const TextStyle(fontWeight: FontWeight.w600)),
                    subtitle: Text('${s['active']} active · ${s['deactive']} deactive'),
                    trailing: Row(mainAxisSize: MainAxisSize.min, children: [
                      Text('${s['total']}', style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700)),
                      const Icon(Icons.chevron_right),
                    ]),
                    onTap: () => Navigator.of(context)
                        .push(MaterialPageRoute(
                          builder: (_) => CustomerListScreen(title: s['name'] as String, serviceId: s['service_id'] as int),
                        ))
                        .then((_) => _load()),
                  ),
                ),
              if ((d['by_service'] as List).isEmpty)
                const Padding(
                  padding: EdgeInsets.all(16),
                  child: Text('No services are assigned to you yet. Ask the admin.'),
                ),
            ],
          ],
        ),
      ),
    );
  }
}

class _Stat extends StatelessWidget {
  const _Stat(this.label, this.value, this.color);
  final String label;
  final dynamic value;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Card(
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 14),
          child: Column(children: [
            Text('${value ?? 0}', style: TextStyle(fontSize: 26, fontWeight: FontWeight.w800, color: color)),
            Text(label, style: const TextStyle(fontSize: 12)),
          ]),
        ),
      ),
    );
  }
}
