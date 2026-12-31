import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';

import 'api.dart';
import 'i18n.dart' show I18n;
import 'screens/change_password_screen.dart';
import 'screens/home_screen.dart';
import 'screens/login_screen.dart';
import 'session.dart';
import 'theme.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await I18n.instance.load();
  runApp(const PcsApp());
}

class PcsApp extends StatelessWidget {
  const PcsApp({super.key});

  @override
  Widget build(BuildContext context) {
    // A new key when the language changes makes the whole app redraw in that language.
    return ListenableBuilder(
      listenable: I18n.instance,
      builder: (context, _) => MaterialApp(
        key: ValueKey(I18n.instance.code),
        title: 'PCS Customer Manager',
        debugShowCheckedModeBanner: false,
        theme: buildTheme(),
        navigatorKey: navigatorKey,
        // In a wide browser window keep the phone-style layout readable in the middle.
        builder: kIsWeb
            ? (context, child) => ColoredBox(
                  color: const Color(0xFFE4EAF3),
                  child: Center(
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 760),
                      child: child,
                    ),
                  ),
                )
            : null,
        home: const _Root(),
      ),
    );
  }
}

/// Decides which screen to show: sign in, forced password change, or home.
class _Root extends StatefulWidget {
  const _Root();

  @override
  State<_Root> createState() => _RootState();
}

class _RootState extends State<_Root> {
  bool _booting = true;

  @override
  void initState() {
    super.initState();
    _boot();
  }

  Future<void> _boot() async {
    await Api.instance.init();
    Api.instance.onUnauthorized = () {
      if (Session.instance.isLoggedIn) Session.instance.signOut();
    };
    if (Api.instance.token != null) {
      try {
        await Session.instance.load();
      } catch (_) {
        // Server unreachable or login expired: show the sign-in screen.
      }
    }
    if (mounted) setState(() => _booting = false);
  }

  @override
  Widget build(BuildContext context) {
    if (_booting) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }
    return ListenableBuilder(
      listenable: Session.instance,
      builder: (context, _) {
        final s = Session.instance;
        if (!s.isLoggedIn) return const LoginScreen();
        if (s.user!.mustChangePassword) return const ChangePasswordScreen(forced: true);
        return const HomeScreen();
      },
    );
  }
}
