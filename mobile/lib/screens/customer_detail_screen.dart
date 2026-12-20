import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../api.dart';
import '../fields.dart';
import '../models.dart';
import '../session.dart';
import '../theme.dart';
import '../widgets/common.dart';
import 'customer_form_screen.dart';
import 'location_capture_screen.dart';

class CustomerDetailScreen extends StatefulWidget {
  const CustomerDetailScreen({super.key, required this.customerId});
  final int customerId;

  @override
  State<CustomerDetailScreen> createState() => _CustomerDetailScreenState();
}

class _CustomerDetailScreenState extends State<CustomerDetailScreen> {
  Customer? _c;
  String? _error;
  bool _loading = true;
  String? _shownPassword; // only set after the eye icon is tapped
  bool _revealing = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
      _shownPassword = null;
    });
    try {
      final c = await Api.instance.customer(widget.customerId);
      if (mounted) setState(() => _c = c);
    } on ApiException catch (e) {
      if (mounted) setState(() => _error = e.message);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _togglePassword() async {
    if (_shownPassword != null) {
      setState(() => _shownPassword = null);
      return;
    }
    setState(() => _revealing = true);
    try {
      final c = await Api.instance.customer(widget.customerId, revealPassword: true);
      if (mounted) setState(() => _shownPassword = c.password ?? '');
    } on ApiException catch (e) {
      if (mounted) showMessage(context, e.message, error: true);
    } finally {
      if (mounted) setState(() => _revealing = false);
    }
  }

  Future<void> _call(String number) async {
    final ok = await launchUrl(Uri(scheme: 'tel', path: number));
    if (!ok && mounted) showMessage(context, 'Could not open the phone dialer.', error: true);
  }

  Future<void> _openMap(Customer c) async {
    final uri = Uri.parse('https://www.google.com/maps/search/?api=1&query=${c.latitude},${c.longitude}');
    final ok = await launchUrl(uri, mode: LaunchMode.externalApplication);
    if (!ok && mounted) showMessage(context, 'Could not open Maps.', error: true);
  }

  Future<void> _edit(Customer c) async {
    final saved = await Navigator.of(context)
        .push<bool>(MaterialPageRoute(builder: (_) => CustomerFormScreen(existing: c)));
    if (saved == true) _load();
  }

  Future<void> _markInstalled(Customer c) async {
    final done = await Navigator.of(context).push<bool>(MaterialPageRoute(
        builder: (_) => LocationCaptureScreen(customer: c, mode: CaptureMode.installation)));
    if (done == true) _load();
  }

  Future<void> _captureLocation(Customer c) async {
    final done = await Navigator.of(context).push<bool>(MaterialPageRoute(
        builder: (_) => LocationCaptureScreen(customer: c, mode: CaptureMode.locationOnly)));
    if (done == true) _load();
  }

  Future<void> _delete(Customer c) async {
    final yes = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Delete customer?'),
        content: Text('${c.name} will be removed permanently. This cannot be undone.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: Colors.red.shade700),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    if (yes != true) return;
    try {
      await Api.instance.deleteCustomer(c.id);
      if (mounted) Navigator.of(context).pop(true);
    } on ApiException catch (e) {
      if (mounted) showMessage(context, e.message, error: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = _c;
    final session = Session.instance;
    return Scaffold(
      appBar: AppBar(
        title: Text(c?.name ?? 'Customer'),
        actions: [
          if (c != null && session.canDelete)
            IconButton(icon: const Icon(Icons.delete_outline), onPressed: () => _delete(c)),
        ],
      ),
      body: _body(c, session),
    );
  }

  Widget _body(Customer? c, Session session) {
    if (_loading && c == null) return const Center(child: CircularProgressIndicator());
    if (_error != null && c == null) return ErrorBox(message: _error!, onRetry: _load);
    if (c == null) return const SizedBox.shrink();

    final service = session.serviceById[c.serviceId];
    final mobile = (c.mobile ?? '').trim();

    return RefreshIndicator(
      onRefresh: _load,
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.all(16),
        children: [
          Wrap(spacing: 8, runSpacing: 6, crossAxisAlignment: WrapCrossAlignment.center, children: [
            StatusPill(c.status),
            if (service != null)
              Pill(service.name, background: Colors.grey.shade200, foreground: Colors.grey.shade800),
            if ((c.nickname ?? '').trim().isNotEmpty)
              Pill(c.nickname!.trim(), background: pcsLightBlue, foreground: const Color(0xFF0C447C)),
            if (c.locationMissing) const NoLocationPill(),
          ]),
          const SizedBox(height: 12),
          Row(children: [
            if (mobile.isNotEmpty)
              Expanded(
                child: FilledButton.icon(
                  onPressed: () => _call(mobile),
                  icon: const Icon(Icons.call),
                  label: const Text('Call'),
                ),
              ),
            if (mobile.isNotEmpty && session.canWrite) const SizedBox(width: 8),
            if (session.canWrite)
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: () => _edit(c),
                  icon: const Icon(Icons.edit),
                  label: const Text('Edit'),
                ),
              ),
          ]),
          if (!c.installationStatus && session.canWrite) ...[
            const SizedBox(height: 8),
            FilledButton.icon(
              style: FilledButton.styleFrom(backgroundColor: Colors.orange.shade800),
              onPressed: () => _markInstalled(c),
              icon: const Icon(Icons.check_circle_outline),
              label: const Text('Mark installed'),
            ),
          ],
          if (c.locationMissing && session.canWrite) ...[
            const SizedBox(height: 8),
            FilledButton.icon(
              style: FilledButton.styleFrom(backgroundColor: Colors.amber.shade800),
              onPressed: () => _captureLocation(c),
              icon: const Icon(Icons.my_location),
              label: const Text('Capture location (stand at the customer\'s place)'),
            ),
          ],
          const SizedBox(height: 12),
          Card(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
              child: Column(children: [
                _row('Name', c.name),
                _row('Nickname', c.nickname ?? ''),
                _row('User ID', c.ispUserId),
                _passwordRow(c, session),
                _row('Plan', planText(c)),
                _row('PON ID', c.ponId ?? ''),
                _row('Mobile', c.mobile ?? ''),
                _row('Email', c.email ?? ''),
                _row('Address', c.address ?? ''),
                _row('MAC address', c.mac ?? ''),
                _row('Modem owned by', c.deviceOwnedBy ?? ''),
                _row('Installed on', c.installDate ?? ''),
                _row('Installation', c.installationStatus ? 'Installed' : 'Pending'),
                for (final e in c.custom.entries) _row(e.key, e.value.toString()),
                _locationRow(c),
              ]),
            ),
          ),
          if (c.warnings.isNotEmpty && session.role != 'viewer') ...[
            const SizedBox(height: 12),
            Card(
              color: Colors.amber.shade50,
              child: Padding(
                padding: const EdgeInsets.all(12),
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  const Text('Please check (found when the sheet was imported)',
                      style: TextStyle(fontWeight: FontWeight.w700)),
                  const SizedBox(height: 4),
                  for (final w in c.warnings) Text('• $w'),
                ]),
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _row(String label, String value, {Widget? trailing}) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        SizedBox(width: 110, child: Text(label, style: const TextStyle(color: Colors.grey))),
        Expanded(
          child: SelectableText(value.isEmpty ? '—' : value, style: const TextStyle(fontWeight: FontWeight.w500)),
        ),
        if (trailing != null) trailing,
      ]),
    );
  }

  Widget _passwordRow(Customer c, Session session) {
    if (!c.hasPassword) return _row('Password', '');
    if (!session.canRevealPassword) return _row('Password', '••••••••');
    final shown = _shownPassword;
    return _row(
      'Password',
      shown ?? '••••••••',
      trailing: _revealing
          ? const SizedBox(width: 24, height: 24, child: CircularProgressIndicator(strokeWidth: 2))
          : IconButton(
              visualDensity: VisualDensity.compact,
              tooltip: shown == null ? 'Show password' : 'Hide password',
              icon: Icon(shown == null ? Icons.visibility : Icons.visibility_off),
              onPressed: _togglePassword,
            ),
    );
  }

  Widget _locationRow(Customer c) {
    if (!c.hasLocation) {
      return _row('Location', c.installationStatus ? 'Not captured yet' : '');
    }
    return _row(
      'Location',
      '${c.latitude!.toStringAsFixed(6)}, ${c.longitude!.toStringAsFixed(6)}',
      trailing: TextButton(onPressed: () => _openMap(c), child: const Text('Open in Maps')),
    );
  }
}
