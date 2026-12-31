import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart' hide Text;

import '../api.dart';
import '../session.dart';
import '../theme.dart';
import '../i18n.dart';

class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final _server = TextEditingController(text: Api.instance.serverUrl);
  final _user = TextEditingController();
  final _pass = TextEditingController();
  final _passFocus = FocusNode();
  bool _hide = true;
  bool _busy = false;
  bool _showServer = Api.instance.serverUrl.isEmpty; // open it only when no server is saved yet
  String? _error;
  String? _info;

  @override
  void dispose() {
    _server.dispose();
    _user.dispose();
    _pass.dispose();
    _passFocus.dispose();
    super.dispose();
  }

  Future<void> _test() async {
    setState(() {
      _busy = true;
      _error = null;
      _info = null;
    });
    try {
      await Api.instance.setServer(_server.text);
      _server.text = Api.instance.serverUrl;
      await Api.instance.health();
      if (mounted) setState(() => _info = 'Connected to the server.');
    } on ApiException catch (e) {
      if (mounted) setState(() => _error = e.message);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _signIn() async {
    if (_server.text.trim().isEmpty) {
      setState(() {
        _showServer = true;
        _error = 'Enter the server address first.';
      });
      return;
    }
    if (_user.text.trim().isEmpty || _pass.text.isEmpty) {
      setState(() => _error = 'Enter your username and password.');
      return;
    }
    FocusScope.of(context).unfocus();
    setState(() {
      _busy = true;
      _error = null;
      _info = null;
    });
    try {
      await Api.instance.setServer(_server.text);
      await Api.instance.login(_user.text.trim(), _pass.text);
      await Session.instance.load(); // the app then moves to the next screen by itself
    } on ApiException catch (e) {
      if (mounted) setState(() => _error = e.message);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final top = MediaQuery.of(context).padding.top;
    return Scaffold(
      backgroundColor: pcsBackground,
      body: SingleChildScrollView(
        keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
        child: Column(children: [
          _Header(topPadding: top),
          Transform.translate(
            offset: const Offset(0, -36),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20),
              child: Container(
                padding: const EdgeInsets.fromLTRB(22, 26, 22, 22),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(28),
                  boxShadow: const [
                    BoxShadow(color: Color(0x1A0B3C73), blurRadius: 30, offset: Offset(0, 12)),
                  ],
                ),
                child: _form(context),
              ),
            ),
          ),
          Transform.translate(
            offset: const Offset(0, -16),
            child: const Padding(
              padding: EdgeInsets.fromLTRB(32, 0, 32, 24),
              child: Text(
                'Forgot your password? Ask your admin to reset it.',
                textAlign: TextAlign.center,
                style: TextStyle(color: Color(0xFF6B7C93), fontSize: 13),
              ),
            ),
          ),
        ]),
      ),
    );
  }

  Widget _form(BuildContext context) {
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      const Text('Sign in',
          style: TextStyle(fontSize: 24, fontWeight: FontWeight.w800, color: pcsDeepBlue)),
      const SizedBox(height: 4),
      const Text('Use the account your admin gave you.',
          style: TextStyle(color: Color(0xFF6B7C93))),
      const SizedBox(height: 22),
      TextField(
        controller: _user,
        autocorrect: false,
        enableSuggestions: false,
        textInputAction: TextInputAction.next,
        onSubmitted: (_) => _passFocus.requestFocus(),
        decoration: InputDecoration(
          labelText: tr('Username'),
          prefixIcon: Icon(Icons.person_outline),
        ),
      ),
      const SizedBox(height: 14),
      TextField(
        controller: _pass,
        focusNode: _passFocus,
        obscureText: _hide,
        textInputAction: TextInputAction.done,
        onSubmitted: (_) => _signIn(),
        decoration: InputDecoration(
          labelText: tr('Password'),
          prefixIcon: const Icon(Icons.lock_outline),
          suffixIcon: IconButton(
            icon: Icon(_hide ? Icons.visibility_outlined : Icons.visibility_off_outlined),
            onPressed: () => setState(() => _hide = !_hide),
          ),
        ),
      ),
      if (_error != null) _message(_error!, Icons.error_outline, Colors.red.shade700, Colors.red.shade50),
      if (_info != null) _message(_info!, Icons.check_circle_outline, Colors.green.shade800, Colors.green.shade50),
      const SizedBox(height: 20),
      FilledButton(
        onPressed: _busy ? null : _signIn,
        child: _busy
            ? const SizedBox(
                height: 22, width: 22, child: CircularProgressIndicator(strokeWidth: 2.4, color: Colors.white))
            : const Text('Sign in'),
      ),
      const SizedBox(height: 6),
      // The web app always uses the server it was opened from, so no server settings there.
      if (!kIsWeb) Align(
        alignment: Alignment.center,
        child: TextButton.icon(
          onPressed: () => setState(() => _showServer = !_showServer),
          icon: Icon(_showServer ? Icons.expand_less : Icons.settings_ethernet, size: 20),
          label: const Text('Server settings'),
        ),
      ),
      if (!kIsWeb) AnimatedSize(
        duration: const Duration(milliseconds: 200),
        alignment: Alignment.topCenter,
        child: _showServer
            ? Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                const SizedBox(height: 6),
                TextField(
                  controller: _server,
                  keyboardType: TextInputType.url,
                  autocorrect: false,
                  enableSuggestions: false,
                  decoration: InputDecoration(
                    labelText: tr('Server address'),
                    hintText: tr('http://192.168.1.20:8000'),
                    prefixIcon: Icon(Icons.dns_outlined),
                  ),
                ),
                const SizedBox(height: 10),
                OutlinedButton.icon(
                  onPressed: _busy ? null : _test,
                  icon: const Icon(Icons.wifi_tethering),
                  label: const Text('Test connection'),
                ),
              ])
            : const SizedBox(width: double.infinity),
      ),
      const SizedBox(height: 14),
      const Center(child: LanguageSwitch()),
    ]);
  }

  Widget _message(String text, IconData icon, Color fg, Color bg) {
    return Container(
      margin: const EdgeInsets.only(top: 14),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(12)),
      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Icon(icon, size: 20, color: fg),
        const SizedBox(width: 8),
        Expanded(child: Text(text, style: TextStyle(color: fg, height: 1.3))),
      ]),
    );
  }
}

/// Blue gradient top with soft circles and the PCS logo mark.
class _Header extends StatelessWidget {
  const _Header({required this.topPadding});
  final double topPadding;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: EdgeInsets.fromLTRB(24, topPadding + 44, 24, 76),
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [pcsDeepBlue, pcsBlue, pcsSkyBlue],
        ),
        borderRadius: BorderRadius.only(
          bottomLeft: Radius.circular(40),
          bottomRight: Radius.circular(40),
        ),
      ),
      child: Stack(clipBehavior: Clip.none, children: [
        Positioned(right: -70, top: -90, child: _circle(180, 22)),
        Positioned(left: -60, bottom: -70, child: _circle(120, 18)),
        Column(children: [
          Container(
            width: 76,
            height: 76,
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(24),
              boxShadow: const [BoxShadow(color: Color(0x33000000), blurRadius: 18, offset: Offset(0, 8))],
            ),
            child: const Icon(Icons.wifi_rounded, size: 42, color: pcsBlue),
          ),
          const SizedBox(height: 18),
          const Text('PCS',
              style: TextStyle(
                  color: Colors.white, fontSize: 32, fontWeight: FontWeight.w800, letterSpacing: 2)),
          const SizedBox(height: 4),
          Text('Customer Manager',
              style: TextStyle(color: Colors.white.withAlpha(220), fontSize: 15, letterSpacing: 0.5)),
        ]),
      ]),
    );
  }

  Widget _circle(double size, int alpha) => Container(
        width: size,
        height: size,
        decoration: BoxDecoration(shape: BoxShape.circle, color: Colors.white.withAlpha(alpha)),
      );
}
