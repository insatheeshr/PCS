import 'package:flutter/material.dart' hide Text;

import '../api.dart';
import '../session.dart';
import '../theme.dart';
import '../widgets/common.dart';
import '../i18n.dart';

class ChangePasswordScreen extends StatefulWidget {
  const ChangePasswordScreen({super.key, this.forced = false});

  /// True on first login or after the admin resets the password.
  final bool forced;

  @override
  State<ChangePasswordScreen> createState() => _ChangePasswordScreenState();
}

class _ChangePasswordScreenState extends State<ChangePasswordScreen> {
  final _current = TextEditingController();
  final _new = TextEditingController();
  final _again = TextEditingController();
  bool _busy = false;
  bool _hide = true;
  String? _error;

  @override
  void dispose() {
    _current.dispose();
    _new.dispose();
    _again.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (_current.text.isEmpty) {
      setState(() => _error = 'Enter your current password.');
      return;
    }
    if (_new.text.length < 8) {
      setState(() => _error = 'The new password must be at least 8 characters.');
      return;
    }
    if (_new.text != _again.text) {
      setState(() => _error = 'The two new passwords do not match.');
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await Api.instance.changePassword(_current.text, _new.text);
      await Session.instance.reloadUser();
      if (!mounted) return;
      if (!widget.forced) {
        showMessage(context, 'Password changed.');
        Navigator.of(context).pop();
      }
    } on ApiException catch (e) {
      if (mounted) setState(() => _error = e.message);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Widget _passwordField(TextEditingController controller, String label, {bool last = false}) {
    return Padding(
      padding: EdgeInsets.only(bottom: last ? 0 : 14),
      child: TextField(
        controller: controller,
        obscureText: _hide,
        decoration: InputDecoration(
          labelText: tr(label),
          prefixIcon: const Icon(Icons.lock_outline),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: pcsAppBar(
        widget.forced ? 'Set a new password' : 'Change password',
        actions: [
          if (widget.forced)
            TextButton(
              onPressed: () => Session.instance.signOut(),
              child: const Text('Sign out', style: TextStyle(color: Colors.white)),
            ),
        ],
      ),
      body: ListView(padding: const EdgeInsets.all(20), children: [
        Center(
          child: Container(
            width: 84,
            height: 84,
            decoration: const BoxDecoration(shape: BoxShape.circle, color: pcsLightBlue),
            child: const Icon(Icons.lock_reset, size: 44, color: pcsBlue),
          ),
        ),
        const SizedBox(height: 14),
        if (widget.forced)
          const Padding(
            padding: EdgeInsets.only(bottom: 16),
            child: Text(
              'For safety, choose your own password before you continue.',
              textAlign: TextAlign.center,
              style: TextStyle(color: pcsMuted),
            ),
          ),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(children: [
              _passwordField(_current, 'Current password'),
              _passwordField(_new, 'New password (8+ characters)'),
              _passwordField(_again, 'Type the new password again', last: true),
              Align(
                alignment: Alignment.centerRight,
                child: TextButton.icon(
                  onPressed: () => setState(() => _hide = !_hide),
                  icon: Icon(_hide ? Icons.visibility_outlined : Icons.visibility_off_outlined, size: 20),
                  label: Text(_hide ? 'Show' : 'Hide'),
                ),
              ),
            ]),
          ),
        ),
        if (_error != null)
          Container(
            margin: const EdgeInsets.only(top: 14),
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
              ? const SizedBox(height: 22, width: 22, child: CircularProgressIndicator(strokeWidth: 2.4, color: Colors.white))
              : const Text('Save password'),
        ),
      ]),
    );
  }
}
