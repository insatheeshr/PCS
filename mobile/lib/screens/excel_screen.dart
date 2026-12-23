import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart' hide Text;
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';

import '../api.dart';
import '../models.dart';
import '../session.dart';
import '../theme.dart';
import '../widgets/common.dart';
import '../i18n.dart';

/// Admin only: load customers from an Excel sheet, or download them as Excel.
class ExcelScreen extends StatefulWidget {
  const ExcelScreen({super.key});

  @override
  State<ExcelScreen> createState() => _ExcelScreenState();
}

class _ExcelScreenState extends State<ExcelScreen> {
  Service? _service;
  List<int>? _bytes;
  String? _fileName;
  bool _swapDates = false;
  bool _includePasswords = false;
  bool _busy = false;
  Map<String, dynamic>? _preview;
  String? _error;

  List<Service> get _services => Session.instance.services;

  @override
  void initState() {
    super.initState();
    if (_services.isNotEmpty) _service = _services.first;
  }

  void _resetPreview() {
    _preview = null;
    _error = null;
  }

  Future<void> _pickFile() async {
    final result = await FilePicker.platform.pickFiles(
      type: FileType.custom,
      allowedExtensions: const ['xlsx'],
      withData: true,
    );
    if (result == null || result.files.isEmpty) return;
    final f = result.files.first;
    if (f.bytes == null) {
      if (mounted) showMessage(context, 'Could not read that file. Try again.');
      return;
    }
    setState(() {
      _bytes = f.bytes;
      _fileName = f.name;
      _resetPreview();
    });
    await _check();
  }

  Future<void> _check() async {
    final svc = _service;
    final bytes = _bytes;
    if (svc == null || bytes == null) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final p = await Api.instance.importPreview(svc.id, bytes, _fileName ?? 'import.xlsx', swapDates: _swapDates);
      if (mounted) setState(() => _preview = p);
    } on ApiException catch (e) {
      if (mounted) setState(() => _error = e.message);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _commit() async {
    final svc = _service;
    final bytes = _bytes;
    final p = _preview;
    if (svc == null || bytes == null || p == null) return;
    final summary = p['summary'] as Map;
    final rows = (p['rows'] as List).cast<Map>();
    final toSave = rows.where((r) => r['importable'] == true).length;
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Import customers?'),
        content: Text('$toSave customers will be added to ${svc.name}. '
            '${summary['skipped'] ?? 0} rows with problems and any customer that already exists will be skipped.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
          FilledButton(
              style: FilledButton.styleFrom(minimumSize: const Size(0, 44)),
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text('Import')),
        ],
      ),
    );
    if (ok != true) return;
    setState(() => _busy = true);
    try {
      final r = await Api.instance.importCommit(svc.id, bytes, _fileName ?? 'import.xlsx', swapDates: _swapDates);
      if (!mounted) return;
      setState(() {
        _bytes = null;
        _fileName = null;
        _resetPreview();
      });
      await showDialog<void>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: const Text('Import finished'),
          content: Text('Added: ${r['created']}\n'
              'Skipped (already in the app): ${r['skipped_existing']}\n'
              'Skipped (problems in the sheet): ${r['skipped_invalid']}'),
          actions: [FilledButton(onPressed: () => Navigator.pop(ctx), child: const Text('OK'))],
        ),
      );
    } on ApiException catch (e) {
      if (mounted) showMessage(context, e.message);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _export() async {
    final svc = _service;
    if (svc == null) return;
    setState(() => _busy = true);
    try {
      final data = await Api.instance.exportService(svc.id, includePasswords: _includePasswords);
      final dir = await getTemporaryDirectory();
      final safe = svc.name.replaceAll(RegExp(r'[^A-Za-z0-9_-]'), '_');
      final d = DateTime.now();
      final stamp = '${d.year}${d.month.toString().padLeft(2, '0')}${d.day.toString().padLeft(2, '0')}';
      final file = File('${dir.path}/PCS_${safe}_$stamp.xlsx');
      await file.writeAsBytes(data, flush: true);
      await Share.shareXFiles([XFile(file.path)], text: '${svc.name} customers');
    } on ApiException catch (e) {
      if (mounted) showMessage(context, e.message);
    } catch (_) {
      if (mounted) showMessage(context, 'Could not save or share the file.');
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

  Widget _previewView() {
    final p = _preview!;
    final s = p['summary'] as Map;
    final rows = (p['rows'] as List).cast<Map>();
    final problems = rows.where((r) => (r['issues'] as List).isNotEmpty || r['already_exists'] == true).toList();
    final importable = rows.where((r) => r['importable'] == true).length;
    final existing = s['already_exist'] ?? 0;
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      const SizedBox(height: 12),
      Wrap(spacing: 8, runSpacing: 8, children: [
        Pill('${s['total_rows']} rows', background: pcsLightBlue, foreground: pcsBlue),
        Pill('$importable ready to import', background: const Color(0xFFE3F5E8), foreground: const Color(0xFF1B7F3B)),
        if ((s['skipped'] ?? 0) != 0)
          Pill('${s['skipped']} with problems', background: const Color(0xFFFDE8E8), foreground: const Color(0xFFB3261E)),
        if (existing != 0) Pill('$existing already in app', background: const Color(0xFFFFF1D6), foreground: const Color(0xFF8A5A00)),
      ]),
      if (problems.isNotEmpty) ...[
        const SizedBox(height: 12),
        const Text('Rows to look at', style: TextStyle(fontWeight: FontWeight.w700)),
        const SizedBox(height: 6),
        for (final r in problems.take(25))
          Padding(
            padding: const EdgeInsets.only(bottom: 6),
            child: Text(
              'Row ${r['row']}  ${r['name'] ?? ''}: '
              '${r['already_exists'] == true ? 'already exists' : (r['issues'] as List).map((i) => (i as Map)['message']).join('; ')}',
              style: const TextStyle(fontSize: 12.5, color: pcsMuted),
            ),
          ),
        if (problems.length > 25)
          Text('…and ${problems.length - 25} more', style: const TextStyle(fontSize: 12.5, color: pcsMuted)),
      ],
      const SizedBox(height: 14),
      FilledButton.icon(
        onPressed: _busy || importable == 0 ? null : _commit,
        icon: const Icon(Icons.cloud_upload_outlined),
        label: Text('Import $importable customers'),
      ),
    ]);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: pcsAppBar('Excel import and export'),
      body: _services.isEmpty
          ? const EmptyState(icon: Icons.wifi_tethering, title: 'No services yet', subtitle: 'Add a service first.')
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
                            _resetPreview();
                            if (_bytes != null) _check();
                          }),
                ),
              ]),
              _card([
                const Text('Import from Excel', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800)),
                const SizedBox(height: 4),
                const Text('Choose an .xlsx file. You will see a check first, and nothing is saved until you confirm.',
                    style: TextStyle(color: pcsMuted, fontSize: 13)),
                const SizedBox(height: 12),
                OutlinedButton.icon(
                  onPressed: _busy ? null : _pickFile,
                  icon: const Icon(Icons.attach_file),
                  label: Text(_fileName ?? 'Choose Excel file'),
                ),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Dates are month first (MM/DD)'),
                  subtitle: const Text('Turn on only if dates like 03/04 show up wrong'),
                  value: _swapDates,
                  onChanged: _busy
                      ? null
                      : (v) {
                          setState(() => _swapDates = v);
                          if (_bytes != null) _check();
                        },
                ),
                if (_busy) const Padding(padding: EdgeInsets.only(top: 8), child: LinearProgressIndicator()),
                if (_error != null)
                  Padding(
                      padding: const EdgeInsets.only(top: 10),
                      child: Text(_error!, style: const TextStyle(color: Color(0xFFB3261E)))),
                if (_preview != null) _previewView(),
              ]),
              _card([
                const Text('Export to Excel', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800)),
                const SizedBox(height: 4),
                const Text('Download every customer of this service as an Excel file.',
                    style: TextStyle(color: pcsMuted, fontSize: 13)),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Include internet passwords'),
                  subtitle: const Text('Anyone who gets the file can read them. This is recorded in the audit log.'),
                  value: _includePasswords,
                  onChanged: _busy ? null : (v) => setState(() => _includePasswords = v),
                ),
                const SizedBox(height: 6),
                FilledButton.icon(
                  onPressed: _busy ? null : _export,
                  icon: const Icon(Icons.download_outlined),
                  label: const Text('Download Excel'),
                ),
              ]),
            ]),
    );
  }
}
