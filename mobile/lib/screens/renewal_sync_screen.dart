import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart' hide Text;

import '../api.dart';
import '../models.dart';
import '../session.dart';
import '../theme.dart';
import '../widgets/common.dart';
import '../i18n.dart';

/// Admin: update activation and expiry dates from the provider's customer list (Airtel CSV).
class RenewalSyncScreen extends StatefulWidget {
  const RenewalSyncScreen({super.key});

  @override
  State<RenewalSyncScreen> createState() => _RenewalSyncScreenState();
}

class _RenewalSyncScreenState extends State<RenewalSyncScreen> {
  Service? _service;
  List<int>? _bytes;
  String? _fileName;
  bool _busy = false;
  Map<String, dynamic>? _result;
  String? _error;

  List<Service> get _services => Session.instance.services.where((s) => s.isPrepaid).toList();

  @override
  void initState() {
    super.initState();
    if (_services.isNotEmpty) _service = _services.first;
  }

  Future<void> _pick() async {
    final r = await FilePicker.platform.pickFiles(
      type: FileType.custom,
      allowedExtensions: const ['csv', 'xlsx'],
      withData: true,
    );
    if (r == null || r.files.isEmpty) return;
    final f = r.files.first;
    if (f.bytes == null) {
      if (mounted) showMessage(context, 'Could not read that file. Try again.', error: true);
      return;
    }
    setState(() {
      _bytes = f.bytes;
      _fileName = f.name;
      _result = null;
      _error = null;
    });
    await _run(apply: false);
  }

  Future<void> _run({required bool apply}) async {
    final svc = _service;
    final bytes = _bytes;
    if (svc == null || bytes == null) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final r = await Api.instance.renewalSync(svc.id, bytes, _fileName ?? 'list.csv', apply: apply);
      if (!mounted) return;
      setState(() => _result = r);
      if (apply) {
        showMessage(context, tr('Dates updated for ${r['updated']} customers.'));
      }
    } on ApiException catch (e) {
      if (mounted) setState(() => _error = e.message);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Widget _card(List<Widget> children) => Container(
        margin: const EdgeInsets.only(bottom: 14),
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: const Color(0xFFE1E8F2)),
        ),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: children),
      );

  Widget _listTile(String title, List items, String Function(Map) line, Color color) {
    if (items.isEmpty) return const SizedBox.shrink();
    return Theme(
      data: Theme.of(context).copyWith(dividerColor: Colors.transparent),
      child: ExpansionTile(
        tilePadding: EdgeInsets.zero,
        title: Text('$title (${items.length})', style: TextStyle(fontWeight: FontWeight.w700, color: color)),
        children: [
          for (final it in items.take(200))
            Align(
              alignment: Alignment.centerLeft,
              child: Padding(
                padding: const EdgeInsets.only(bottom: 6),
                child: Text(line(it as Map), style: const TextStyle(fontSize: 12.5, color: pcsMuted)),
              ),
            ),
        ],
      ),
    );
  }

  Widget _resultView() {
    final r = _result!;
    final applied = r['applied'] == true;
    final updated = (r['updated'] as num?)?.toInt() ?? 0;
    List l(String k) => (r[k] as List?) ?? const [];
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      const SizedBox(height: 12),
      Text(applied ? tr('Saved') : tr('Check before saving'),
          style: TextStyle(fontWeight: FontWeight.w800, color: applied ? const Color(0xFF1B7F3B) : pcsDeepBlue)),
      const SizedBox(height: 8),
      Wrap(spacing: 8, runSpacing: 8, children: [
        Pill(tr('${r['rows_in_file']} rows'), background: pcsLightBlue, foreground: pcsBlue),
        Pill(tr('${r['matched']} matched'), background: pcsLightBlue, foreground: pcsBlue),
        Pill(tr('$updated with new dates'),
            background: const Color(0xFFE3F5E8), foreground: const Color(0xFF1B7F3B)),
        if ((r['reactivated'] as num? ?? 0) > 0)
          Pill(tr('${r['reactivated']} set back to Active'),
              background: const Color(0xFFE3F5E8), foreground: const Color(0xFF1B7F3B)),
      ]),
      const SizedBox(height: 6),
      _listTile(tr('In the file but not in the app'), l('not_in_app'),
          (m) => '${m['user']}  ${m['name'] ?? ''}', const Color(0xFF8A5A00)),
      _listTile(tr('Active in the app but missing from the file'), l('missing_from_file'),
          (m) => '${m['user']}  ${m['name'] ?? ''}  ${m['mobile'] ?? ''}', const Color(0xFFB3261E)),
      _listTile(tr('Rows with problems'), l('problems'),
          (m) => 'Row ${m['row']}  ${m['user']}: ${m['message']}', const Color(0xFFB3261E)),
      _listTile(tr('Changes'), l('updated_list'), (m) {
        final ch = (m['changes'] as Map).entries.map((e) => '${e.key}: ${(e.value as List)[1]}').join(', ');
        return '${m['user']}  $ch';
      }, pcsDeepBlue),
      if (!applied) ...[
        const SizedBox(height: 12),
        FilledButton.icon(
          onPressed: _busy || (r['matched'] as num? ?? 0) == 0 ? null : () => _run(apply: true),
          icon: const Icon(Icons.save_outlined),
          label: Text(tr('Save $updated changes')),
        ),
        const SizedBox(height: 6),
        const Text(
          'Nobody is switched off. Customers missing from the file are only listed so staff can check them.',
          style: TextStyle(fontSize: 12, color: pcsMuted),
        ),
      ],
    ]);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: pcsAppBar(tr('Renewal sync')),
      body: _services.isEmpty
          ? const EmptyState(
              icon: Icons.event_repeat,
              title: 'No prepaid services',
              subtitle: 'Mark a service as Prepaid in Admin > Services first.')
          : ListView(padding: const EdgeInsets.fromLTRB(16, 16, 16, 32), children: [
              _card([
                const Text('Service', style: TextStyle(fontWeight: FontWeight.w700)),
                const SizedBox(height: 8),
                DropdownButtonFormField<int>(
                  initialValue: _service?.id,
                  items: [for (final s in _services) DropdownMenuItem(value: s.id, child: Text(s.name))],
                  onChanged: _busy
                      ? null
                      : (id) => setState(() {
                            _service = _services.firstWhere((s) => s.id == id);
                            _result = null;
                            if (_bytes != null) _run(apply: false);
                          }),
                ),
              ]),
              _card([
                const Text('Customer list from the provider',
                    style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800)),
                const SizedBox(height: 4),
                const Text(
                  'Download the user details list (CSV or Excel) from the provider website, then choose it here. '
                  'Customers are matched on their User ID. You will see the changes before anything is saved.',
                  style: TextStyle(color: pcsMuted, fontSize: 13),
                ),
                const SizedBox(height: 12),
                OutlinedButton.icon(
                  onPressed: _busy ? null : _pick,
                  icon: const Icon(Icons.attach_file),
                  label: Text(_fileName ?? tr('Choose file')),
                ),
                if (_busy) const Padding(padding: EdgeInsets.only(top: 10), child: LinearProgressIndicator()),
                if (_error != null)
                  Padding(
                    padding: const EdgeInsets.only(top: 10),
                    child: Text(_error!, style: const TextStyle(color: Color(0xFFB3261E))),
                  ),
                if (_result != null) _resultView(),
              ]),
            ]),
    );
  }
}
