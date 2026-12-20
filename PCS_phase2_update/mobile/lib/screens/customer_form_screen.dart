import 'package:flutter/material.dart';

import '../api.dart';
import '../models.dart';
import '../session.dart';

/// Add a customer (existing == null) or edit one.
class CustomerFormScreen extends StatefulWidget {
  const CustomerFormScreen({super.key, this.existing});
  final Customer? existing;

  @override
  State<CustomerFormScreen> createState() => _CustomerFormScreenState();
}

class _CustomerFormScreenState extends State<CustomerFormScreen> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _name;
  late final TextEditingController _nick;
  late final TextEditingController _uid;
  final _password = TextEditingController();
  late final TextEditingController _plan;
  late final TextEditingController _pon;
  late final TextEditingController _mobile;
  late final TextEditingController _email;
  late final TextEditingController _address;
  late final TextEditingController _mac;

  int? _serviceId;
  String? _status;
  String? _planType;
  String? _owner;
  bool _hidePassword = true;
  bool _busy = false;
  String? _error;

  static final _ponRe = RegExp(r'^\d+-\d+(/\d+-\d+)?$');
  static final _emailRe = RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$');
  static const _owners = ['Rent', 'PCS', 'Customer'];

  bool get _editing => widget.existing != null;

  @override
  void initState() {
    super.initState();
    final c = widget.existing;
    _name = TextEditingController(text: c?.name ?? '');
    _nick = TextEditingController(text: c?.nickname ?? '');
    _uid = TextEditingController(text: c?.ispUserId ?? '');
    _plan = TextEditingController(text: c?.plan?.toString() ?? '');
    _pon = TextEditingController(text: c?.ponId ?? '');
    _mobile = TextEditingController(text: c?.mobile ?? '');
    _email = TextEditingController(text: c?.email ?? '');
    _address = TextEditingController(text: c?.address ?? '');
    _mac = TextEditingController(text: c?.mac ?? '');
    _status = c?.status;
    _planType = c?.planType;
    _owner = c?.deviceOwnedBy;
    _serviceId = c?.serviceId;
    if (_serviceId == null) {
      final active = Session.instance.services.where((s) => s.isActive).toList();
      if (active.length == 1) _serviceId = active.first.id;
    }
  }

  @override
  void dispose() {
    for (final c in [_name, _nick, _uid, _password, _plan, _pon, _mobile, _email, _address, _mac]) {
      c.dispose();
    }
    super.dispose();
  }

  String? _nullIfEmpty(String text) {
    final t = text.trim();
    return t.isEmpty ? null : t;
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    final plan = int.tryParse(_plan.text.trim());
    final body = <String, dynamic>{
      'name': _name.text.trim(),
      'nickname': _nullIfEmpty(_nick.text),
      'isp_user_id': _uid.text.trim(),
      'plan': plan,
      'plan_type': plan == null ? null : _planType,
      'pon_id': _nullIfEmpty(_pon.text.replaceAll(' ', '')),
      'mobile': _nullIfEmpty(_mobile.text),
      'email': _nullIfEmpty(_email.text),
      'address': _nullIfEmpty(_address.text),
      'mac': _nullIfEmpty(_mac.text),
      'device_owned_by': _owner,
      'status': _status,
      if (_password.text.isNotEmpty) 'password': _password.text,
    };
    try {
      if (_editing) {
        await Api.instance.updateCustomer(widget.existing!.id, body);
      } else {
        body['service_id'] = _serviceId;
        await Api.instance.createCustomer(body);
      }
      if (mounted) Navigator.of(context).pop(true);
    } on ApiException catch (e) {
      if (mounted) setState(() => _error = e.message);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final services = Session.instance.services.where((s) => s.isActive).toList();
    final ownerItems = <String?>[null, ..._owners, if (_owner != null && !_owners.contains(_owner)) _owner];

    return Scaffold(
      appBar: AppBar(title: Text(_editing ? 'Edit customer' : 'Add customer')),
      body: Form(
        key: _formKey,
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            if (!_editing)
              Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: DropdownButtonFormField<int>(
                  value: _serviceId,
                  decoration: const InputDecoration(labelText: 'Service *'),
                  items: [for (final s in services) DropdownMenuItem(value: s.id, child: Text(s.name))],
                  onChanged: (v) => setState(() => _serviceId = v),
                  validator: (v) => v == null ? 'Choose the service' : null,
                ),
              ),
            _field(_name, 'Name *', validator: (v) => (v ?? '').trim().isEmpty ? 'Enter the name' : null),
            _field(_nick, 'Nickname'),
            _field(_uid, 'User ID *',
                validator: (v) => (v ?? '').trim().isEmpty ? 'Enter the user ID' : null),
            Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: TextFormField(
                controller: _password,
                obscureText: _hidePassword,
                autocorrect: false,
                decoration: InputDecoration(
                  labelText: _editing ? 'Password (leave empty to keep the old one)' : 'Password',
                  suffixIcon: IconButton(
                    icon: Icon(_hidePassword ? Icons.visibility : Icons.visibility_off),
                    onPressed: () => setState(() => _hidePassword = !_hidePassword),
                  ),
                ),
              ),
            ),
            Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Expanded(
                child: _field(_plan, 'Plan (number)', keyboard: TextInputType.number, validator: (v) {
                  final t = (v ?? '').trim();
                  if (t.isEmpty) return null;
                  if (!RegExp(r'^\d{1,6}$').hasMatch(t)) return 'Up to 6 digits';
                  return null;
                }),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.only(bottom: 12),
                  child: DropdownButtonFormField<String?>(
                    value: _planType,
                    decoration: const InputDecoration(labelText: 'Plan type'),
                    items: const [
                      DropdownMenuItem<String?>(value: null, child: Text('Not set')),
                      DropdownMenuItem<String?>(value: 'monthly', child: Text('Monthly')),
                      DropdownMenuItem<String?>(value: 'yearly', child: Text('Yearly')),
                    ],
                    onChanged: (v) => setState(() => _planType = v),
                  ),
                ),
              ),
            ]),
            _field(_pon, 'PON ID (like 2-10 or 2-10/3-15)', validator: (v) {
              final t = (v ?? '').replaceAll(' ', '');
              if (t.isEmpty) return null;
              return _ponRe.hasMatch(t) ? null : 'Use the format 2-10 or 2-10/3-15';
            }),
            _field(_mobile, 'Mobile', keyboard: TextInputType.phone),
            _field(_email, 'Email', keyboard: TextInputType.emailAddress, validator: (v) {
              final t = (v ?? '').trim();
              if (t.isEmpty) return null;
              return _emailRe.hasMatch(t) ? null : 'This email does not look right';
            }),
            _field(_address, 'Address', lines: 3),
            _field(_mac, 'MAC address'),
            Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: DropdownButtonFormField<String?>(
                value: _owner,
                decoration: const InputDecoration(labelText: 'Modem owned by'),
                items: [
                  for (final o in ownerItems) DropdownMenuItem<String?>(value: o, child: Text(o ?? 'Not set')),
                ],
                onChanged: (v) => setState(() => _owner = v),
              ),
            ),
            Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: DropdownButtonFormField<String>(
                value: _status,
                decoration: const InputDecoration(labelText: 'Status *'),
                items: const [
                  DropdownMenuItem(value: 'Active', child: Text('Active')),
                  DropdownMenuItem(value: 'DeActive', child: Text('DeActive')),
                ],
                onChanged: (v) => setState(() => _status = v),
                validator: (v) => v == null ? 'Choose Active or DeActive' : null,
              ),
            ),
            if (_error != null)
              Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: Text(_error!, style: TextStyle(color: Colors.red.shade700)),
              ),
            FilledButton(
              onPressed: _busy ? null : _save,
              child: _busy
                  ? const SizedBox(height: 20, width: 20, child: CircularProgressIndicator(strokeWidth: 2))
                  : Text(_editing ? 'Save changes' : 'Add customer'),
            ),
            const SizedBox(height: 24),
            const Text(
              'The location is not typed here. Staff capture it with the phone\'s GPS when they mark the installation.',
              style: TextStyle(color: Colors.grey, fontSize: 12),
            ),
          ],
        ),
      ),
    );
  }

  Widget _field(TextEditingController controller, String label,
      {String? Function(String?)? validator, TextInputType? keyboard, int lines = 1}) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: TextFormField(
        controller: controller,
        keyboardType: keyboard,
        minLines: lines,
        maxLines: lines,
        validator: validator,
        decoration: InputDecoration(labelText: label),
      ),
    );
  }
}
