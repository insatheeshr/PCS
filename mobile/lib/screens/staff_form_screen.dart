import 'dart:math';

import 'package:flutter/material.dart' hide Text;
import 'package:flutter/services.dart';

import '../api.dart';
import '../models.dart';
import '../session.dart';
import '../theme.dart';
import '../widgets/common.dart';
import 'staff_screen.dart' show roleLabel;
import '../i18n.dart';

/// Add a staff member (existing == null) or edit one.
class StaffFormScreen extends StatefulWidget {
  const StaffFormScreen({super.key, this.existing});
  final User? existing;

  @override
  State<StaffFormScreen> createState() => _StaffFormScreenState();
}

class _StaffFormScreenState extends State<StaffFormScreen> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _username;
  late final TextEditingController _fullName;
  late final TextEditingController _mobile;
  late final TextEditingController _email;
  final _password = TextEditingController();

  String _role = 'staff';
  bool _active = true;
  final Set<int> _serviceIds = {};
  bool _busy = false;
  String? _error;

  static final _emailRe = RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$');
  static const _roles = ['admin', 'manager', 'staff', 'viewer'];
  static const _roleHelp = {
    'admin': 'Full access, including staff, services and deleting.',
    'manager': 'Sees every service and the full dashboard. Cannot manage staff.',
    'staff': 'Works with the services given below. Can add and edit customers.',
    'viewer': 'Can only look at the services given below. Cannot change anything.',
  };

  bool get _editing => widget.existing != null;
  bool get _isSelf => _editing && widget.existing!.id == Session.instance.user?.id;
  bool get _seesAll => _role == 'admin' || _role == 'manager';

  @override
  void initState() {
    super.initState();
    final u = widget.existing;
    _username = TextEditingController(text: u?.username ?? '');
    _fullName = TextEditingController(text: u?.fullName ?? '');
    _mobile = TextEditingController(text: u?.mobile ?? '');
    _email = TextEditingController(text: u?.email ?? '');
    if (u != null) {
      _role = u.role;
      _active = u.isActive;
      _serviceIds.addAll(u.serviceIds);
    }
  }

  @override
  void dispose() {
    for (final c in [_username, _fullName, _mobile, _email, _password]) {
      c.dispose();
    }
    super.dispose();
  }

  String? _orNull(String t) => t.trim().isEmpty ? null : t.trim();

  void _generate() {
    const alphabet = 'abcdefghjkmnpqrstuvwxyzABCDEFGHJKMNPQRSTUVWXYZ23456789';
    final rnd = Random.secure();
    setState(() => _password.text = List.generate(10, (_) => alphabet[rnd.nextInt(alphabet.length)]).join());
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    final ids = _serviceIds.toList()..sort();
    try {
      if (_editing) {
        await Api.instance.updateUser(widget.existing!.id, {
          'full_name': _fullName.text.trim(),
          'mobile': _orNull(_mobile.text),
          'email': _orNull(_email.text),
          if (!_isSelf) 'role': _role,
          if (!_isSelf) 'is_active': _active,
          'service_ids': ids,
        });
      } else {
        await Api.instance.createUser({
          'username': _username.text.trim(),
          'full_name': _fullName.text.trim(),
          'mobile': _orNull(_mobile.text),
          'email': _orNull(_email.text),
          'role': _role,
          'password': _password.text,
          'service_ids': ids,
        });
      }
      if (mounted) Navigator.of(context).pop(true);
    } on ApiException catch (e) {
      if (mounted) setState(() => _error = e.message);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _reset() async {
    final u = widget.existing!;
    final name = u.fullName.isEmpty ? u.username : u.fullName;
    final yes = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Reset password?'),
        content: Text('$name will get a temporary password and must choose a new one at the next sign in.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
          FilledButton(
            style: FilledButton.styleFrom(minimumSize: const Size(100, 44)),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Reset'),
          ),
        ],
      ),
    );
    if (yes != true) return;
    try {
      final temp = await Api.instance.resetPassword(u.id);
      if (!mounted) return;
      await showDialog<void>(
        context: context,
        barrierDismissible: false,
        builder: (ctx) => AlertDialog(
          title: const Text('Temporary password'),
          content: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text('Give this to $name. It is shown only once.'),
            const SizedBox(height: 12),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(color: pcsLightBlue, borderRadius: BorderRadius.circular(12)),
              child: SelectableText(
                temp,
                style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w800, letterSpacing: 1.5),
              ),
            ),
          ]),
          actions: [
            TextButton(
              onPressed: () {
                Clipboard.setData(ClipboardData(text: temp));
                Navigator.pop(ctx);
              },
              child: const Text('Copy and close'),
            ),
          ],
        ),
      );
    } on ApiException catch (e) {
      if (mounted) showMessage(context, e.message, error: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final services = Session.instance.services;
    return Scaffold(
      appBar: pcsAppBar(_editing ? 'Edit staff' : 'Add staff'),
      body: Form(
        key: _formKey,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
          children: [
            _section(_editing ? 'Account' : 'Sign-in', [
              TextFormField(
                controller: _username,
                enabled: !_editing,
                autocorrect: false,
                decoration: InputDecoration(labelText: tr('Username *'), prefixIcon: Icon(Icons.alternate_email)),
                validator: (v) {
                  final t = (v ?? '').trim();
                  if (t.length < 3) return tr('At least 3 characters');
                  if (t.contains(' ')) return tr('No spaces please');
                  return null;
                },
              ),
              if (!_editing) ...[
                const SizedBox(height: 14),
                TextFormField(
                  controller: _password,
                  autocorrect: false,
                  decoration: InputDecoration(
                    labelText: tr('Temporary password *'),
                    prefixIcon: const Icon(Icons.key_outlined),
                    suffixIcon: TextButton(onPressed: _generate, child: const Text('Generate')),
                  ),
                  validator: (v) => (v ?? '').length < 8 ? tr('At least 8 characters') : null,
                ),
                const Padding(
                  padding: EdgeInsets.only(top: 6),
                  child: Text('They will be asked to choose their own password when they first sign in.',
                      style: TextStyle(color: pcsMuted, fontSize: 12.5)),
                ),
              ],
            ]),
            _section('Details', [
              TextFormField(
                controller: _fullName,
                textCapitalization: TextCapitalization.words,
                decoration: InputDecoration(labelText: tr('Full name *'), prefixIcon: Icon(Icons.person_outline)),
                validator: (v) => (v ?? '').trim().isEmpty ? tr('Enter the name') : null,
              ),
              const SizedBox(height: 14),
              TextFormField(
                controller: _mobile,
                keyboardType: TextInputType.phone,
                decoration: InputDecoration(labelText: tr('Mobile'), prefixIcon: Icon(Icons.phone_outlined)),
              ),
              const SizedBox(height: 14),
              TextFormField(
                controller: _email,
                keyboardType: TextInputType.emailAddress,
                decoration: InputDecoration(labelText: tr('Email'), prefixIcon: Icon(Icons.mail_outline)),
                validator: (v) {
                  final t = (v ?? '').trim();
                  if (t.isEmpty) return null;
                  return _emailRe.hasMatch(t) ? null : tr('This email does not look right');
                },
              ),
            ]),
            _section('Role and access', [
              DropdownButtonFormField<String>(
                initialValue: _role,
                isExpanded: true,
                decoration: InputDecoration(labelText: tr('Role'), prefixIcon: Icon(Icons.shield_outlined)),
                items: [for (final r in _roles) DropdownMenuItem(value: r, child: Text(roleLabel(r)))],
                onChanged: _isSelf ? null : (v) => setState(() => _role = v ?? _role),
              ),
              Padding(
                padding: const EdgeInsets.only(top: 6),
                child: Text(
                  _isSelf ? 'You cannot change your own role.' : (_roleHelp[_role] ?? ''),
                  style: const TextStyle(color: pcsMuted, fontSize: 12.5),
                ),
              ),
              if (_editing)
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Account is on'),
                  subtitle: Text(_isSelf ? 'You cannot switch yourself off.' : 'Switch off to stop them signing in.'),
                  value: _active,
                  onChanged: _isSelf ? null : (v) => setState(() => _active = v),
                ),
              const SizedBox(height: 6),
              const Text('Services', style: TextStyle(fontWeight: FontWeight.w700, color: pcsDeepBlue)),
              if (_seesAll)
                const Padding(
                  padding: EdgeInsets.only(top: 6),
                  child: Text('Admins and managers see every service.',
                      style: TextStyle(color: pcsMuted, fontSize: 12.5)),
                )
              else
                for (final s in services)
                  CheckboxListTile(
                    contentPadding: EdgeInsets.zero,
                    dense: true,
                    controlAffinity: ListTileControlAffinity.leading,
                    title: Text(s.isActive ? s.name : '${s.name} (switched off)'),
                    value: _serviceIds.contains(s.id),
                    onChanged: (v) => setState(() {
                      if (v == true) {
                        _serviceIds.add(s.id);
                      } else {
                        _serviceIds.remove(s.id);
                      }
                    }),
                  ),
            ]),
            if (_error != null)
              Container(
                margin: const EdgeInsets.only(top: 12),
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(color: Colors.red.shade50, borderRadius: BorderRadius.circular(12)),
                child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Icon(Icons.error_outline, size: 20, color: Colors.red.shade700),
                  const SizedBox(width: 8),
                  Expanded(child: Text(_error!, style: TextStyle(color: Colors.red.shade700))),
                ]),
              ),
            const SizedBox(height: 18),
            FilledButton(
              onPressed: _busy ? null : _save,
              child: _busy
                  ? const SizedBox(
                      height: 22, width: 22, child: CircularProgressIndicator(strokeWidth: 2.4, color: Colors.white))
                  : Text(_editing ? 'Save changes' : 'Add staff'),
            ),
            if (_editing && !_isSelf) ...[
              const SizedBox(height: 10),
              OutlinedButton.icon(
                onPressed: _reset,
                icon: const Icon(Icons.lock_reset),
                label: const Text('Reset password'),
              ),
              const Padding(
                padding: EdgeInsets.only(top: 8),
                child: Text(
                  'Passwords are stored scrambled, so nobody can read an old one. A reset gives a new temporary password.',
                  textAlign: TextAlign.center,
                  style: TextStyle(color: pcsMuted, fontSize: 12),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _section(String title, List<Widget> children) {
    return Card(
      margin: const EdgeInsets.only(top: 12),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(title, style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w800, color: pcsDeepBlue)),
          const SizedBox(height: 12),
          ...children,
        ]),
      ),
    );
  }
}
