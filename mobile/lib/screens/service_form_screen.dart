import 'package:flutter/material.dart' hide Text;

import '../api.dart';
import '../fields.dart';
import '../models.dart';
import '../theme.dart';
import '../widgets/common.dart';
import '../i18n.dart';

/// Add a service (a new internet provider) or edit one.
class ServiceFormScreen extends StatefulWidget {
  const ServiceFormScreen({super.key, this.existing});
  final Service? existing;

  @override
  State<ServiceFormScreen> createState() => _ServiceFormScreenState();
}

class _ServiceFormScreenState extends State<ServiceFormScreen> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _name;
  late final TextEditingController _renewalUrl;
  String _billing = 'postpaid';
  final _extraCtl = TextEditingController();

  late String _color;
  bool _active = true;
  final List<String> _extras = [];
  final List<String> _card = [];
  bool _busy = false;
  String? _error;

  static const _swatches = [
    '#185FA5',
    '#D85A30',
    '#1D9E75',
    '#7C3AED',
    '#DB2777',
    '#0891B2',
    '#CA8A04',
    '#475569',
  ];

  // Name, nickname and status are always shown on a card, so they are not offered here.
  static const _cardChoices = [
    'isp_user_id',
    'mobile',
    'plan',
    'pon_id',
    'email',
    'address',
    'mac',
    'device_owned_by',
    'install_date',
    'installation_status',
    'expiry_date',
    'activation_date',
  ];
  static const _defaultCard = ['name', 'nickname', 'mobile', 'plan'];

  bool get _editing => widget.existing != null;

  @override
  void initState() {
    super.initState();
    final s = widget.existing;
    _name = TextEditingController(text: s?.name ?? '');
    _renewalUrl = TextEditingController(text: s?.renewalUrl ?? '');
    _billing = s?.billingType ?? 'postpaid';
    _color = (s?.colorHex ?? _swatches.first).toUpperCase();
    _active = s?.isActive ?? true;
    _extras.addAll(s?.extraFields ?? const []);
    _card.addAll(s?.cardFields ?? _defaultCard);
  }

  @override
  void dispose() {
    _name.dispose();
    _renewalUrl.dispose();
    _extraCtl.dispose();
    super.dispose();
  }

  void _addExtra() {
    final t = _extraCtl.text.trim();
    if (t.isEmpty) return;
    if (!_extras.any((e) => e.toLowerCase() == t.toLowerCase())) {
      setState(() => _extras.add(t));
    }
    _extraCtl.clear();
  }

  bool _same(List<String> a, List<String> b) {
    if (a.length != b.length) return false;
    for (var i = 0; i < a.length; i++) {
      if (a[i] != b[i]) return false;
    }
    return true;
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;
    _addExtra(); // in case a name was typed but "Add" was not tapped
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final name = _name.text.trim();
      late final int id;
      if (_editing) {
        id = widget.existing!.id;
        await Api.instance.updateService(id, {
          'name': name,
          'color': _color,
          'is_active': _active,
          'extra_fields': _extras,
          'billing_type': _billing,
          'renewal_url': _renewalUrl.text.trim(),
        });
      } else {
        final created = await Api.instance.createService({
          'name': name,
          'color': _color,
          'extra_fields': _extras,
          'billing_type': _billing,
          'renewal_url': _renewalUrl.text.trim(),
        });
        id = created.id;
      }
      final before = widget.existing?.cardFields ?? _defaultCard;
      if (!_same(before, _card)) {
        await Api.instance.setCardFields(id, _card);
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
    final choices = [..._cardChoices, ..._extras];
    return Scaffold(
      appBar: pcsAppBar(_editing ? 'Edit service' : 'Add service'),
      body: Form(
        key: _formKey,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
          children: [
            _section(_editing ? 'Service' : 'New service', [
              TextFormField(
                controller: _name,
                textCapitalization: TextCapitalization.words,
                decoration: InputDecoration(labelText: tr('Name *'), prefixIcon: Icon(Icons.wifi)),
                validator: (v) => (v ?? '').trim().isEmpty ? tr('Enter the service name') : null,
              ),
              const SizedBox(height: 16),
              const Text('Colour', style: TextStyle(fontWeight: FontWeight.w700, color: pcsDeepBlue)),
              const SizedBox(height: 10),
              Wrap(spacing: 12, runSpacing: 12, children: [
                for (final hex in _swatches)
                  GestureDetector(
                    onTap: () => setState(() => _color = hex),
                    child: Container(
                      width: 40,
                      height: 40,
                      decoration: BoxDecoration(
                        color: colorFromHex(hex),
                        shape: BoxShape.circle,
                        border: Border.all(
                          color: _color == hex ? pcsDeepBlue : Colors.transparent,
                          width: 3,
                        ),
                      ),
                      child: _color == hex ? const Icon(Icons.check, color: Colors.white, size: 20) : null,
                    ),
                  ),
              ]),
              if (_editing)
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Service is on'),
                  subtitle: const Text('Switch off to hide it from staff. Customers are kept.'),
                  value: _active,
                  onChanged: (v) => setState(() => _active = v),
                ),
            ]),
            _section('Billing', [
              const Text(
                'Prepaid customers each have their own expiry date and appear in the Renewals lists. '
                'Postpaid customers pay a monthly bill.',
                style: TextStyle(color: pcsMuted, fontSize: 12.5),
              ),
              const SizedBox(height: 10),
              SegmentedButton<String>(
                segments: [
                  ButtonSegment(value: 'prepaid', label: Text(tr('Prepaid')), icon: const Icon(Icons.event_repeat)),
                  ButtonSegment(value: 'postpaid', label: Text(tr('Postpaid')), icon: const Icon(Icons.receipt_long)),
                ],
                selected: {_billing},
                onSelectionChanged: (v) => setState(() => _billing = v.first),
              ),
              if (_billing == 'prepaid') ...[
                const SizedBox(height: 14),
                TextFormField(
                  controller: _renewalUrl,
                  keyboardType: TextInputType.url,
                  decoration: InputDecoration(
                    labelText: tr('Renewal website'),
                    hintText: 'https://',
                    prefixIcon: const Icon(Icons.link),
                    helperText: tr('Opened by the Renew button'),
                  ),
                  validator: (v) {
                    final t = (v ?? '').trim();
                    if (t.isEmpty) return null;
                    return t.startsWith('http://') || t.startsWith('https://')
                        ? null
                        : tr('Must start with http:// or https://');
                  },
                ),
              ],
            ]),
            _section('Extra fields', [
              const Text(
                'Every customer has the standard fields. Add more here only if this provider needs extras, for example "Router model".',
                style: TextStyle(color: pcsMuted, fontSize: 12.5),
              ),
              const SizedBox(height: 10),
              if (_extras.isNotEmpty)
                Wrap(spacing: 8, runSpacing: 6, children: [
                  for (final e in _extras)
                    InputChip(
                      label: Text(e),
                      onDeleted: () => setState(() {
                        _extras.remove(e);
                        _card.remove(e);
                      }),
                    ),
                ]),
              const SizedBox(height: 10),
              Row(children: [
                Expanded(
                  child: TextField(
                    controller: _extraCtl,
                    textInputAction: TextInputAction.done,
                    onSubmitted: (_) => _addExtra(),
                    decoration: InputDecoration(labelText: tr('New field name')),
                  ),
                ),
                const SizedBox(width: 8),
                IconButton.filled(onPressed: _addExtra, icon: const Icon(Icons.add)),
              ]),
            ]),
            _section('Shown on customer cards', [
              const Text(
                'Name, nickname and status always show. Tick what else staff should see on each card.',
                style: TextStyle(color: pcsMuted, fontSize: 12.5),
              ),
              for (final key in choices)
                CheckboxListTile(
                  contentPadding: EdgeInsets.zero,
                  dense: true,
                  controlAffinity: ListTileControlAffinity.leading,
                  title: Text(labelFor(key)),
                  value: _card.contains(key),
                  onChanged: (v) => setState(() {
                    if (v == true) {
                      if (!_card.contains(key)) _card.add(key);
                    } else {
                      _card.remove(key);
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
                  : Text(_editing ? 'Save changes' : 'Add service'),
            ),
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
