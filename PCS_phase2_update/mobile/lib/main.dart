import 'package:flutter/material.dart';

import 'api.dart';
import 'screens/change_password_screen.dart';
import 'screens/home_screen.dart';
import 'screens/login_screen.dart';
import 'session.dart';
import 'theme.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const PcsApp());
}

class PcsApp extends StatelessWidget {
  const PcsApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'PCS Customer Manager',
      debugShowCheckedModeBanner: false,
      theme: buildTheme(),
      navigatorKey: navigatorKey,
      home: const _Root(),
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
