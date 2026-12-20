import 'package:flutter/material.dart';

import '../api.dart';
import '../session.dart';
import '../widgets/common.dart';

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

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(widget.forced ? 'Set a new password' : 'Change password'),
        actions: [
          if (widget.forced)
            TextButton(
              onPressed: () => Session.instance.signOut(),
              child: const Text('Sign out', style: TextStyle(color: Colors.white)),
            ),
        ],
      ),
      body: ListView(padding: const EdgeInsets.all(20), children: [
        if (widget.forced)
          const Padding(
            padding: EdgeInsets.only(bottom: 16),
            child: Text('For safety, choose your own password before you continue.'),
          ),
        TextField(
          controller: _current,
          obscureText: true,
          decoration: const InputDecoration(labelText: 'Current password'),
        ),
        const SizedBox(height: 12),
        TextField(
          controller: _new,
          obscureText: true,
          decoration: const InputDecoration(labelText: 'New password (8+ characters)'),
        ),
        const SizedBox(height: 12),
        TextField(
          controller: _again,
          obscureText: true,
          decoration: const InputDecoration(labelText: 'Type the new password again'),
        ),
        const SizedBox(height: 16),
        if (_error != null)
          Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: Text(_error!, style: TextStyle(color: Colors.red.shade700)),
          ),
        FilledButton(
          onPressed: _busy ? null : _save,
          child: _busy
              ? const SizedBox(height: 20, width: 20, child: CircularProgressIndicator(strokeWidth: 2))
              : const Text('Save password'),
        ),
      ]),
    );
  }
}
