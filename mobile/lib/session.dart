import 'package:flutter/material.dart';

import 'api.dart';
import 'models.dart';

final GlobalKey<NavigatorState> navigatorKey = GlobalKey<NavigatorState>();

/// Who is signed in, and the list of services they can see.
class Session extends ChangeNotifier {
  Session._();
  static final Session instance = Session._();

  User? user;
  List<Service> services = [];

  bool get isLoggedIn => user != null;
  String get role => user?.role ?? '';

  /// Viewers are read-only.
  bool get canWrite => user != null && role != 'viewer';
  bool get isAdmin => role == 'admin';
  bool get canDelete => role == 'admin' || role == 'manager';
  bool get canRevealPassword => role == 'admin' || role == 'manager' || role == 'staff';

  Map<int, Service> get serviceById => {for (final s in services) s.id: s};

  Future<void> load() async {
    final u = await Api.instance.me();
    final s = await Api.instance.services();
    user = u;
    services = s;
    notifyListeners();
  }

  Future<void> reloadServices() async {
    services = await Api.instance.services();
    notifyListeners();
  }

  Future<void> reloadUser() async {
    user = await Api.instance.me();
    notifyListeners();
  }

  Future<void> signOut() async {
    await Api.instance.clearToken();
    user = null;
    services = [];
    navigatorKey.currentState?.popUntil((route) => route.isFirst);
    notifyListeners();
  }
}
