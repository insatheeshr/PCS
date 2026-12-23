import 'package:flutter/material.dart' hide Text;

import '../api.dart';
import '../models.dart';
import '../session.dart';
import '../theme.dart';
import '../widgets/common.dart';
import 'staff_form_screen.dart';
import '../i18n.dart';

String roleLabel(String role) => role.isEmpty ? role : role[0].toUpperCase() + role.substring(1);

class StaffScreen extends StatefulWidget {
  const StaffScreen({super.key});

  @override
  State<StaffScreen> createState() => _StaffScreenState();
}

class _StaffScreenState extends State<StaffScreen> {
  List<User>? _users;
  String? _error;
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final u = await Api.instance.users();
      if (mounted) setState(() => _users = u);
    } on ApiException catch (e) {
      if (mounted) setState(() => _error = e.message);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _open([User? user]) async {
    final changed = await Navigator.of(context)
        .push<bool>(MaterialPageRoute(builder: (_) => StaffFormScreen(existing: user)));
    if (changed == true) _load();
  }

  String _access(User u) {
    if (u.role == 'admin' || u.role == 'manager') return 'All services';
    final names = u.serviceIds
        .map((id) => Session.instance.serviceById[id]?.name)
        .whereType<String>()
        .toList();
    return names.isEmpty ? 'No services yet' : names.join(', ');
  }

  @override
  Widget build(BuildContext context) {
    final users = _users;
    Widget body;
    if (users == null) {
      body = _loading
          ? const Center(child: CircularProgressIndicator())
          : ErrorBox(message: _error ?? 'Could not load the staff list.', onRetry: _load);
    } else {
      body = RefreshIndicator(
        onRefresh: _load,
        child: ListView.builder(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 96),
          itemCount: users.length,
          itemBuilder: (context, i) {
            final u = users[i];
            final name = u.fullName.isEmpty ? u.username : u.fullName;
            return Card(
              margin: const EdgeInsets.symmetric(vertical: 5),
              clipBehavior: Clip.antiAlias,
              child: InkWell(
                onTap: () => _open(u),
                child: Padding(
                  padding: const EdgeInsets.all(14),
                  child: Row(children: [
                    InitialsAvatar(name: name, size: 46),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Text(name,
                            style: const TextStyle(
                                fontSize: 16, fontWeight: FontWeight.w700, color: pcsDeepBlue)),
                        Text('@${u.username}', style: const TextStyle(color: pcsMuted, fontSize: 13)),
                        const SizedBox(height: 4),
                        Text(_access(u), style: const TextStyle(fontSize: 13)),
                      ]),
                    ),
                    Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
                      Pill(roleLabel(u.role), background: pcsLightBlue, foreground: pcsDeepBlue),
                      if (!u.isActive) ...[
                        const SizedBox(height: 4),
                        Pill('Switched off', background: Colors.grey.shade200, foreground: Colors.grey.shade800),
                      ],
                    ]),
                  ]),
                ),
              ),
            );
          },
        ),
      );
    }
    return Scaffold(
      appBar: pcsAppBar('Staff and access'),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _open(),
        icon: const Icon(Icons.person_add_alt_1),
        label: const Text('Add staff'),
      ),
      body: body,
    );
  }
}
