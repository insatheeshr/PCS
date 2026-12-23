import 'package:flutter/material.dart' hide Text;

import '../session.dart';
import '../theme.dart';
import '../widgets/common.dart';
import 'change_password_screen.dart';
import 'profile_edit_screen.dart';
import '../i18n.dart';

class ProfileTab extends StatelessWidget {
  const ProfileTab({super.key});

  String _cap(String s) => s.isEmpty ? s : s[0].toUpperCase() + s.substring(1);

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: Session.instance,
      builder: (context, _) {
        final session = Session.instance;
        final user = session.user;
        if (user == null) return const SizedBox.shrink();
        final name = user.fullName.isEmpty ? user.username : user.fullName;
        final serviceNames = session.services.map((s) => s.name).join(', ');

        return ListView(padding: EdgeInsets.zero, children: [
          PcsHeader(
            title: name,
            subtitle: _cap(user.role),
            bottomPadding: 26,
            trailing: InitialsAvatar(name: name, onDark: true, size: 52),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 18, 16, 24),
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              Card(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(16, 10, 16, 10),
                  child: Column(children: [
                    InfoRow('Username', user.username),
                    InfoRow('Role', _cap(user.role)),
                    InfoRow('Mobile', user.mobile ?? ''),
                    InfoRow('Email', user.email ?? ''),
                    InfoRow('Services', serviceNames),
                  ]),
                ),
              ),
              const SizedBox(height: 14),
              Card(
                child: Column(children: [
                  ListTile(
                    leading: const Icon(Icons.edit_outlined, color: pcsBlue),
                    title: const Text('Edit my profile'),
                    trailing: const Icon(Icons.chevron_right),
                    onTap: () => Navigator.of(context)
                        .push(MaterialPageRoute(builder: (_) => const ProfileEditScreen())),
                  ),
                  const Divider(height: 1),
                  ListTile(
                    leading: const Icon(Icons.lock_outline, color: pcsBlue),
                    title: const Text('Change password'),
                    trailing: const Icon(Icons.chevron_right),
                    onTap: () => Navigator.of(context)
                        .push(MaterialPageRoute(builder: (_) => const ChangePasswordScreen())),
                  ),
                ]),
              ),
              const SizedBox(height: 14),
              const Card(
                child: Padding(
                  padding: EdgeInsets.fromLTRB(16, 12, 16, 12),
                  child: Row(children: [
                    Icon(Icons.translate, color: pcsBlue),
                    SizedBox(width: 12),
                    Expanded(child: Text('Language', style: TextStyle(fontWeight: FontWeight.w600))),
                    LanguageSwitch(),
                  ]),
                ),
              ),
              const SizedBox(height: 14),
              Card(
                child: ListTile(
                  leading: Icon(Icons.logout, color: Colors.red.shade600),
                  title: Text('Sign out', style: TextStyle(color: Colors.red.shade700, fontWeight: FontWeight.w700)),
                  onTap: () => Session.instance.signOut(),
                ),
              ),
            ]),
          ),
        ]);
      },
    );
  }
}
