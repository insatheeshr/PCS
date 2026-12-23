import 'package:flutter/material.dart' hide Text;

import '../api.dart';
import '../models.dart';
import '../session.dart';
import '../theme.dart';
import '../widgets/common.dart';
import 'service_form_screen.dart';
import '../i18n.dart';

class ServicesAdminScreen extends StatefulWidget {
  const ServicesAdminScreen({super.key});

  @override
  State<ServicesAdminScreen> createState() => _ServicesAdminScreenState();
}

class _ServicesAdminScreenState extends State<ServicesAdminScreen> {
  String? _error;

  @override
  void initState() {
    super.initState();
    _refresh();
  }

  Future<void> _refresh() async {
    try {
      await Session.instance.reloadServices();
      if (mounted) setState(() => _error = null);
    } on ApiException catch (e) {
      if (mounted) setState(() => _error = e.message);
    }
  }

  Future<void> _open([Service? service]) async {
    final changed = await Navigator.of(context)
        .push<bool>(MaterialPageRoute(builder: (_) => ServiceFormScreen(existing: service)));
    if (changed == true) _refresh();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: pcsAppBar('Services'),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _open(),
        icon: const Icon(Icons.add),
        label: const Text('Add service'),
      ),
      body: ListenableBuilder(
        listenable: Session.instance,
        builder: (context, _) {
          final services = Session.instance.services;
          if (_error != null && services.isEmpty) {
            return ErrorBox(message: _error!, onRetry: _refresh);
          }
          return RefreshIndicator(
            onRefresh: _refresh,
            child: ListView(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 96),
              children: [
                if (services.isEmpty)
                  const EmptyState(
                    icon: Icons.wifi_tethering,
                    title: 'No services yet',
                    subtitle: 'Tap Add service to create the first one.',
                  ),
                for (final s in services) _ServiceRow(service: s, onTap: () => _open(s)),
              ],
            ),
          );
        },
      ),
    );
  }
}

class _ServiceRow extends StatelessWidget {
  const _ServiceRow({required this.service, required this.onTap});
  final Service service;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final color = service.color;
    return Card(
      margin: const EdgeInsets.symmetric(vertical: 5),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Row(children: [
            Container(
              width: 46,
              height: 46,
              alignment: Alignment.center,
              decoration: BoxDecoration(color: color.withAlpha(32), borderRadius: BorderRadius.circular(14)),
              child: Text(
                service.name.isEmpty ? '?' : service.name.substring(0, 1).toUpperCase(),
                style: TextStyle(fontSize: 20, fontWeight: FontWeight.w800, color: color),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(service.name,
                    style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800, color: pcsDeepBlue)),
                Text(
                  service.extraFields.isEmpty
                      ? 'Standard fields'
                      : '${service.extraFields.length} extra field${service.extraFields.length == 1 ? '' : 's'}',
                  style: const TextStyle(fontSize: 12.5, color: pcsMuted),
                ),
              ]),
            ),
            if (!service.isActive)
              Pill('Switched off', background: Colors.grey.shade200, foreground: Colors.grey.shade800),
            const Icon(Icons.chevron_right, color: pcsMuted),
          ]),
        ),
      ),
    );
  }
}
