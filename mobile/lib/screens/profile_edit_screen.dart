import 'package:flutter/material.dart' hide Text;

import '../api.dart';
import '../session.dart';
import '../widgets/common.dart';
import '../i18n.dart';

class ProfileEditScreen extends StatefulWidget {
  const ProfileEditScreen({super.key});

  @override
  State<ProfileEditScreen> createState() => _ProfileEditScreenState();
}

class _ProfileEditScreenState extends State<ProfileEditScreen> {
  late final TextEditingController _name;
  late final TextEditingController _mobile;
  late final TextEditingController _email;
  bool _busy = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    final u = Session.instance.user!;
    _name = TextEditingController(text: u.fullName);
    _mobile = TextEditingController(text: u.mobile ?? '');
    _email = TextEditingController(text: u.email ?? '');
  }

  @override
  void dispose() {
    _name.dispose();
    _mobile.dispose();
    _email.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (_name.text.trim().isEmpty) {
      setState(() => _error = 'Please enter your name.');
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    String? orNull(String t) => t.trim().isEmpty ? null : t.trim();
    try {
      await Api.instance.updateMe({
        'full_name': _name.text.trim(),
        'mobile': orNull(_mobile.text),
        'email': orNull(_email.text),
      });
      await Session.instance.reloadUser();
      if (!mounted) return;
      showMessage(context, 'Profile saved.');
      Navigator.of(context).pop();
    } on ApiException catch (e) {
      if (mounted) setState(() => _error = e.message);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: pcsAppBar('Edit my profile'),
      body: ListView(padding: const EdgeInsets.all(16), children: [
        Center(
          child: Padding(
            padding: const EdgeInsets.only(bottom: 20, top: 4),
            child: InitialsAvatar(name: _name.text, size: 80),
          ),
        ),
        TextField(
          controller: _name,
          textCapitalization: TextCapitalization.words,
          onChanged: (_) => setState(() {}),
          decoration: InputDecoration(labelText: tr('Full name'), prefixIcon: Icon(Icons.person_outline)),
        ),
        const SizedBox(height: 14),
        TextField(
          controller: _mobile,
          keyboardType: TextInputType.phone,
          decoration: InputDecoration(labelText: tr('Mobile'), prefixIcon: Icon(Icons.phone_outlined)),
        ),
        const SizedBox(height: 14),
        TextField(
          controller: _email,
          keyboardType: TextInputType.emailAddress,
          decoration: InputDecoration(labelText: tr('Email'), prefixIcon: Icon(Icons.mail_outline)),
        ),
        if (_error != null)
          Padding(
            padding: const EdgeInsets.only(top: 14),
            child: Text(_error!, style: TextStyle(color: Colors.red.shade700)),
          ),
        const SizedBox(height: 20),
        FilledButton(
          onPressed: _busy ? null : _save,
          child: _busy
              ? const SizedBox(height: 22, width: 22, child: CircularProgressIndicator(strokeWidth: 2.4, color: Colors.white))
              : const Text('Save'),
        ),
        const SizedBox(height: 12),
        const Text(
          'Your role and the services you can see are set by the admin.',
          textAlign: TextAlign.center,
          style: TextStyle(color: Colors.grey, fontSize: 12),
        ),
      ]),
    );
  }
}
