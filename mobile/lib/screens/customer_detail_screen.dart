import 'package:flutter/material.dart' hide Text;
import 'package:flutter/services.dart';
import 'package:url_launcher/url_launcher.dart';

import '../api.dart';
import '../fields.dart';
import '../models.dart';
import '../session.dart';
import '../theme.dart';
import '../widgets/common.dart';
import '../widgets/renewal_actions.dart';
import 'customer_form_screen.dart';
import 'location_capture_screen.dart';
import '../i18n.dart';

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
            style: FilledButton.styleFrom(
              backgroundColor: Colors.red.shade700,
              minimumSize: const Size(100, 44),
            ),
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
    if (c == null) {
      return Scaffold(
        appBar: pcsAppBar('Customer'),
        body: _loading
            ? const Center(child: CircularProgressIndicator())
            : ErrorBox(message: _error ?? 'Could not load this customer.', onRetry: _load),
      );
    }
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light,
      child: Scaffold(
        body: RefreshIndicator(
          onRefresh: _load,
          child: ListView(
            padding: EdgeInsets.zero,
            physics: const AlwaysScrollableScrollPhysics(),
            children: [
              _header(c, session),
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 16, 16, 28),
                child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: _sections(c, session)),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _header(Customer c, Session session) {
    final service = session.serviceById[c.serviceId];
    final mobile = (c.mobile ?? '').trim();
    final nick = (c.nickname ?? '').trim();
    final top = MediaQuery.of(context).padding.top;

    return Container(
      width: double.infinity,
      padding: EdgeInsets.fromLTRB(8, top + 4, 8, 22),
      decoration: const BoxDecoration(
        gradient: pcsGradient,
        borderRadius: BorderRadius.only(bottomLeft: Radius.circular(32), bottomRight: Radius.circular(32)),
      ),
      child: Column(children: [
        Row(children: [
          IconButton(
            icon: const Icon(Icons.arrow_back, color: Colors.white),
            onPressed: () => Navigator.of(context).pop(),
          ),
          const Spacer(),
          if (session.canDelete)
            IconButton(
              icon: const Icon(Icons.delete_outline, color: Colors.white),
              onPressed: () => _delete(c),
            ),
        ]),
        InitialsAvatar(name: c.name, onDark: true, size: 78),
        const SizedBox(height: 10),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: Text(
            c.name,
            textAlign: TextAlign.center,
            style: const TextStyle(color: Colors.white, fontSize: 23, fontWeight: FontWeight.w800),
          ),
        ),
        if (nick.isNotEmpty)
          Text(nick, style: TextStyle(color: Colors.white.withAlpha(215), fontSize: 14)),
        const SizedBox(height: 10),
        Wrap(alignment: WrapAlignment.center, spacing: 8, runSpacing: 6, children: [
          StatusPill(c.status),
          if (service != null)
            Pill(service.name, background: Colors.white.withAlpha(230), foreground: pcsDeepBlue),
          if (!c.installationStatus)
            Pill('Pending install', background: Colors.orange.shade50, foreground: Colors.orange.shade900),
          if (c.locationMissing) const NoLocationPill(),
        ]),
        const SizedBox(height: 18),
        Row(mainAxisAlignment: MainAxisAlignment.center, children: [
          if (mobile.isNotEmpty) _HeaderAction(icon: Icons.call, label: tr('Call'), onTap: () => _call(mobile)),
          if (c.hasLocation) _HeaderAction(icon: Icons.map_outlined, label: tr('Map'), onTap: () => _openMap(c)),
          if (session.canWrite) _HeaderAction(icon: Icons.edit_outlined, label: tr('Edit'), onTap: () => _edit(c)),
        ]),
      ]),
    );
  }

  Widget _renewalCard(Customer c, Session session) {
    final color = daysLeftColor(c.daysLeft);
    final synced = c.expirySyncedAt;
    return _InfoCard('Renewal', [
      InfoRow('Activated on', formatDate(c.activationDate)),
      InfoRow('Expires on', formatDate(c.expiryDate),
          trailing: c.expiryDate == null
              ? null
              : Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                  decoration: BoxDecoration(color: color.withAlpha(26), borderRadius: BorderRadius.circular(20)),
                  child: Text(daysLeftText(c.daysLeft),
                      style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700, color: color)),
                )),
      if (synced != null) InfoRow('Last synced', formatDate(synced.substring(0, 10))),
      if (c.renewalNote != null && c.renewalNote!.isNotEmpty)
        InfoRow('Note', [
          c.renewalNote!,
          if (c.renewalNoteBy != null) c.renewalNoteBy!,
          if (c.renewalNoteAt != null) formatDate(c.renewalNoteAt!.substring(0, 10)),
        ].join('  ·  ')),
      const SizedBox(height: 4),
      Wrap(spacing: 8, runSpacing: 4, children: [
        OutlinedButton.icon(
          onPressed: () => openRenewalSite(context, c),
          icon: const Icon(Icons.autorenew, size: 18),
          label: const Text('Renew'),
          style: OutlinedButton.styleFrom(minimumSize: const Size(0, 40)),
        ),
        OutlinedButton.icon(
          onPressed: () => textCustomer(context, c),
          icon: const Icon(Icons.sms_outlined, size: 18),
          label: const Text('Message'),
          style: OutlinedButton.styleFrom(minimumSize: const Size(0, 40)),
        ),
        if (session.canWrite)
          OutlinedButton.icon(
            onPressed: () async {
              final u = await addRenewalNote(context, c);
              if (u != null && mounted) setState(() => _c = u);
            },
            icon: const Icon(Icons.sticky_note_2_outlined, size: 18),
            label: const Text('Add note'),
            style: OutlinedButton.styleFrom(minimumSize: const Size(0, 40)),
          ),
      ]),
      const SizedBox(height: 6),
    ]);
  }

  List<Widget> _sections(Customer c, Session session) {
    return [
      if (!c.installationStatus && session.canWrite)
        _TaskCard(
          color: Colors.orange,
          icon: Icons.construction_outlined,
          title: 'Installation pending',
          text: tr('Mark it as installed when the device is set up at the customer\'s place.'),
          button: 'Mark installed',
          onPressed: () => _markInstalled(c),
        ),
      if (c.locationMissing && session.canWrite)
        _TaskCard(
          color: Colors.amber,
          icon: Icons.my_location,
          title: 'Location not captured',
          text: tr('Stand at the customer\'s place and capture the location with your phone\'s GPS.'),
          button: 'Capture location',
          onPressed: () => _captureLocation(c),
        ),
      if (serviceOf(c)?.isPrepaid ?? false) _renewalCard(c, session),
      _InfoCard('Connection', [
        InfoRow('User ID', c.ispUserId),
        _passwordRow(c, session),
        InfoRow('Plan', planText(c)),
        InfoRow('PON ID', c.ponId ?? ''),
        InfoRow('MAC address', c.mac ?? ''),
        InfoRow('Modem owned by', c.deviceOwnedBy ?? ''),
      ]),
      _InfoCard('Contact', [
        InfoRow('Mobile', c.mobile ?? ''),
        InfoRow('Email', c.email ?? ''),
        InfoRow('Address', c.address ?? ''),
      ]),
      _InfoCard('Installation', [
        InfoRow('Status', c.installationStatus ? 'Installed' : 'Pending'),
        InfoRow('Installed on', c.installDate ?? ''),
        _locationRow(c),
      ]),
      if (c.custom.isNotEmpty)
        _InfoCard('More details', [for (final e in c.custom.entries) InfoRow(e.key, e.value.toString())]),
      if (c.warnings.isNotEmpty && session.role != 'viewer')
        Card(
          color: Colors.amber.shade50,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
            side: BorderSide(color: Colors.amber.shade200),
          ),
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(children: [
                Icon(Icons.warning_amber_rounded, color: Colors.amber.shade900),
                const SizedBox(width: 8),
                const Expanded(
                  child: Text('Please check (found when the sheet was imported)',
                      style: TextStyle(fontWeight: FontWeight.w800)),
                ),
              ]),
              const SizedBox(height: 6),
              for (final w in c.warnings) Text('•  $w'),
            ]),
          ),
        ),
    ];
  }

  Widget _passwordRow(Customer c, Session session) {
    if (!c.hasPassword) return const InfoRow('Password', '');
    if (!session.canRevealPassword) return const InfoRow('Password', '••••••••');
    final shown = _shownPassword;
    return InfoRow(
      'Password',
      shown ?? '••••••••',
      trailing: _revealing
          ? const SizedBox(width: 24, height: 24, child: CircularProgressIndicator(strokeWidth: 2))
          : IconButton(
              visualDensity: VisualDensity.compact,
              tooltip: tr(shown == null ? 'Show password' : 'Hide password'),
              icon: Icon(shown == null ? Icons.visibility_outlined : Icons.visibility_off_outlined, color: pcsBlue),
              onPressed: _togglePassword,
            ),
    );
  }

  Widget _locationRow(Customer c) {
    if (!c.hasLocation) {
      return InfoRow('Location', c.installationStatus ? 'Not captured yet' : '');
    }
    return InfoRow(
      'Location',
      '${c.latitude!.toStringAsFixed(6)}, ${c.longitude!.toStringAsFixed(6)}',
      trailing: TextButton(onPressed: () => _openMap(c), child: const Text('Open')),
    );
  }
}

class _HeaderAction extends StatelessWidget {
  const _HeaderAction({required this.icon, required this.label, required this.onTap});
  final IconData icon;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 14),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(16),
        child: Padding(
          padding: const EdgeInsets.all(4),
          child: Column(children: [
            Container(
              width: 52,
              height: 52,
              decoration: BoxDecoration(color: Colors.white.withAlpha(45), shape: BoxShape.circle),
              child: Icon(icon, color: Colors.white),
            ),
            const SizedBox(height: 6),
            Text(label, style: const TextStyle(color: Colors.white, fontSize: 12.5, fontWeight: FontWeight.w600)),
          ]),
        ),
      ),
    );
  }
}

class _InfoCard extends StatelessWidget {
  const _InfoCard(this.title, this.rows);
  final String title;
  final List<Widget> rows;

  @override
  Widget build(BuildContext context) {
    return Card(
      margin: const EdgeInsets.symmetric(vertical: 6),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 14, 16, 8),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(title, style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w800, color: pcsDeepBlue)),
          const SizedBox(height: 6),
          ...rows,
        ]),
      ),
    );
  }
}

class _TaskCard extends StatelessWidget {
  const _TaskCard({
    required this.color,
    required this.icon,
    required this.title,
    required this.text,
    required this.button,
    required this.onPressed,
  });

  final MaterialColor color;
  final IconData icon;
  final String title;
  final String text;
  final String button;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    return Card(
      color: color.shade50,
      margin: const EdgeInsets.symmetric(vertical: 6),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(color: color.shade200),
      ),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Row(children: [
            Icon(icon, color: color.shade800),
            const SizedBox(width: 10),
            Expanded(
              child: Text(title,
                  style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800, color: color.shade900)),
            ),
          ]),
          const SizedBox(height: 6),
          Text(text, style: TextStyle(color: color.shade900)),
          const SizedBox(height: 12),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: color.shade800),
            onPressed: onPressed,
            child: Text(button),
          ),
        ]),
      ),
    );
  }
}
