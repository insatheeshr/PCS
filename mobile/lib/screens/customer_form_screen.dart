import 'package:flutter/material.dart' hide Text;

import '../api.dart';
import '../models.dart';
import '../session.dart';
import '../theme.dart';
import '../widgets/common.dart';
import '../widgets/renewal_actions.dart' show formatDate;
import '../i18n.dart';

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
  String? _activation; // YYYY-MM-DD
  String? _expiry; // YYYY-MM-DD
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
    _activation = c?.activationDate;
    _expiry = c?.expiryDate;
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
      'plan_type': _planType,
      'pon_id': _nullIfEmpty(_pon.text.replaceAll(' ', '')),
      'mobile': _nullIfEmpty(_mobile.text),
      'email': _nullIfEmpty(_email.text),
      'address': _nullIfEmpty(_address.text),
      'mac': _nullIfEmpty(_mac.text),
      'device_owned_by': _owner,
      'status': _status,
      if (_password.text.isNotEmpty) 'password': _password.text,
      if (_isPrepaid) 'activation_date': _activation,
      if (_isPrepaid) 'expiry_date': _expiry,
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
      appBar: pcsAppBar(_editing ? 'Edit customer' : 'Add customer'),
      body: Form(
        key: _formKey,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
          children: [
            if (!_editing)
              _section('Service', [
                DropdownButtonFormField<int>(
                  initialValue: _serviceId,
                  decoration: InputDecoration(labelText: tr('Service *'), prefixIcon: Icon(Icons.wifi)),
                  items: [for (final s in services) DropdownMenuItem(value: s.id, child: Text(s.name))],
                  onChanged: (v) => setState(() => _serviceId = v),
                  validator: (v) => v == null ? tr('Choose the service') : null,
                ),
              ]),
            _section('Customer', [
              _field(_name, 'Name *', icon: Icons.person_outline,
                  capitalize: TextCapitalization.words,
                  validator: (v) => (v ?? '').trim().isEmpty ? tr('Enter the name') : null),
              _field(_nick, 'Nickname', icon: Icons.tag),
              _field(_mobile, 'Mobile', icon: Icons.phone_outlined, keyboard: TextInputType.phone),
              _field(_email, 'Email', icon: Icons.mail_outline, keyboard: TextInputType.emailAddress,
                  validator: (v) {
                final t = (v ?? '').trim();
                if (t.isEmpty) return null;
                return _emailRe.hasMatch(t) ? null : tr('This email does not look right');
              }),
              _field(_address, 'Address', icon: Icons.location_on_outlined, lines: 3),
            ]),
            _section('Connection', [
              _field(_uid, 'User ID *', icon: Icons.badge_outlined,
                  validator: (v) => (v ?? '').trim().isEmpty ? tr('Enter the user ID') : null),
              Padding(
                padding: const EdgeInsets.only(bottom: 14),
                child: TextFormField(
                  controller: _password,
                  obscureText: _hidePassword,
                  autocorrect: false,
                  decoration: InputDecoration(
                    labelText: tr(_editing ? 'Password (leave empty to keep the old one)' : 'Password'),
                    prefixIcon: const Icon(Icons.key_outlined),
                    suffixIcon: IconButton(
                      icon: Icon(_hidePassword ? Icons.visibility_outlined : Icons.visibility_off_outlined),
                      onPressed: () => setState(() => _hidePassword = !_hidePassword),
                    ),
                  ),
                ),
              ),
              Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Expanded(
                  child: _field(_plan, 'Plan', icon: Icons.speed_outlined, keyboard: TextInputType.number,
                      validator: (v) {
                    final t = (v ?? '').trim();
                    if (t.isEmpty) return null;
                    if (!RegExp(r'^\d{1,6}$').hasMatch(t)) return 'Up to 6 digits';
                    return null;
                  }),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.only(bottom: 14),
                    child: DropdownButtonFormField<String?>(
                      initialValue: _planType,
                      isExpanded: true,
                      decoration: InputDecoration(labelText: tr('Plan type')),
                      items: const [
                        DropdownMenuItem<String?>(value: null, child: Text('Not set')),
                        DropdownMenuItem<String?>(value: 'monthly', child: Text('Monthly')),
                        DropdownMenuItem<String?>(value: 'quarterly', child: Text('Quarterly')),
                        DropdownMenuItem<String?>(value: 'halfyearly', child: Text('Half-yearly')),
                        DropdownMenuItem<String?>(value: 'yearly', child: Text('Yearly')),
                      ],
                      onChanged: (v) => setState(() => _planType = v),
                    ),
                  ),
                ),
              ]),
              _field(_pon, 'PON ID (like 2-10 or 2-10/3-15)', icon: Icons.router_outlined, validator: (v) {
                final t = (v ?? '').replaceAll(' ', '');
                if (t.isEmpty) return null;
                return _ponRe.hasMatch(t) ? null : tr('Use the format 2-10 or 2-10/3-15');
              }),
              _field(_mac, 'MAC address', icon: Icons.memory_outlined),
              Padding(
                padding: const EdgeInsets.only(bottom: 4),
                child: DropdownButtonFormField<String?>(
                  initialValue: _owner,
                  isExpanded: true,
                  decoration: InputDecoration(
                      labelText: tr('Modem owned by'), prefixIcon: Icon(Icons.devices_other_outlined)),
                  items: [
                    for (final o in ownerItems) DropdownMenuItem<String?>(value: o, child: Text(o ?? 'Not set')),
                  ],
                  onChanged: (v) => setState(() => _owner = v),
                ),
              ),
            ]),
            if (_isPrepaid)
              _section('Renewal', [
                _dateTile('Activated on', _activation, (v) => setState(() => _activation = v)),
                _dateTile('Expires on', _expiry, (v) => setState(() => _expiry = v)),
                const Text(
                  'Usually filled by Renewal sync from the provider list. Change it here only to correct it.',
                  style: TextStyle(color: pcsMuted, fontSize: 12),
                ),
              ]),
            _section('Status', [
              DropdownButtonFormField<String>(
                initialValue: _status,
                decoration: InputDecoration(labelText: tr('Status *'), prefixIcon: Icon(Icons.toggle_on_outlined)),
                items: const [
                  DropdownMenuItem(value: 'Active', child: Text('Active')),
                  DropdownMenuItem(value: 'DeActive', child: Text('DeActive')),
                ],
                onChanged: (v) => setState(() => _status = v),
                validator: (v) => v == null ? tr('Choose Active or DeActive') : null,
              ),
            ]),
            if (_error != null)
              Container(
                margin: const EdgeInsets.only(top: 4, bottom: 8),
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(color: Colors.red.shade50, borderRadius: BorderRadius.circular(12)),
                child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Icon(Icons.error_outline, size: 20, color: Colors.red.shade700),
                  const SizedBox(width: 8),
                  Expanded(child: Text(_error!, style: TextStyle(color: Colors.red.shade700))),
                ]),
              ),
            const SizedBox(height: 8),
            FilledButton(
              onPressed: _busy ? null : _save,
              child: _busy
                  ? const SizedBox(
                      height: 22, width: 22, child: CircularProgressIndicator(strokeWidth: 2.4, color: Colors.white))
                  : Text(_editing ? 'Save changes' : 'Add customer'),
            ),
            const SizedBox(height: 16),
            const Text(
              'The location is not typed here. Staff capture it with the phone\'s GPS when they mark the installation.',
              textAlign: TextAlign.center,
              style: TextStyle(color: pcsMuted, fontSize: 12),
            ),
          ],
        ),
      ),
    );
  }

  bool get _isPrepaid => Session.instance.serviceById[_serviceId]?.isPrepaid ?? false;

  Widget _dateTile(String label, String? value, ValueChanged<String?> onChanged) {
    return ListTile(
      contentPadding: EdgeInsets.zero,
      leading: const Icon(Icons.event_outlined, color: pcsBlue),
      title: Text(label),
      subtitle: Text(value == null ? tr('Not set') : formatDate(value)),
      trailing: value == null
          ? null
          : IconButton(icon: const Icon(Icons.clear), tooltip: tr('Clear'), onPressed: () => onChanged(null)),
      onTap: () async {
        final now = DateTime.now();
        final picked = await showDatePicker(
          context: context,
          initialDate: DateTime.tryParse(value ?? '') ?? now,
          firstDate: DateTime(2015),
          lastDate: DateTime(now.year + 3),
        );
        if (picked != null) {
          onChanged('${picked.year}-${picked.month.toString().padLeft(2, '0')}-${picked.day.toString().padLeft(2, '0')}');
        }
      },
    );
  }

  Widget _section(String title, List<Widget> children) {
    return Card(
      margin: const EdgeInsets.only(top: 12),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 14, 16, 12),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(title, style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w800, color: pcsDeepBlue)),
          const SizedBox(height: 12),
          ...children,
        ]),
      ),
    );
  }

  Widget _field(TextEditingController controller, String label,
      {String? Function(String?)? validator,
      TextInputType? keyboard,
      int lines = 1,
      IconData? icon,
      TextCapitalization capitalize = TextCapitalization.none}) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: TextFormField(
        controller: controller,
        keyboardType: keyboard,
        textCapitalization: capitalize,
        minLines: lines,
        maxLines: lines,
        validator: validator,
        decoration: InputDecoration(labelText: tr(label), prefixIcon: icon == null ? null : Icon(icon)),
      ),
    );
  }
}
