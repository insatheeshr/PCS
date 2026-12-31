import 'package:flutter/material.dart' hide Text;

import '../api.dart';
import '../theme.dart';
import '../widgets/common.dart';
import 'excel_screen.dart';
import 'renewal_sync_screen.dart';
import 'services_admin_screen.dart';
import 'staff_screen.dart';
import '../i18n.dart';

/// Admin home: links to the screens only the admin can use.
class AdminTab extends StatelessWidget {
  const AdminTab({super.key});

  @override
  Widget build(BuildContext context) {
    return ListView(padding: EdgeInsets.zero, children: [
      const PcsHeader(title: 'Admin', subtitle: 'Manage your team and services', bottomPadding: 24),
      Padding(
        padding: const EdgeInsets.fromLTRB(16, 18, 16, 24),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          _AdminTile(
            icon: Icons.groups_outlined,
            title: 'Staff and access',
            subtitle: 'Add staff, choose their role and services, reset passwords',
            onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const StaffScreen())),
          ),
          _AdminTile(
            icon: Icons.wifi_tethering,
            title: 'Services',
            subtitle: 'Add a new provider, change colours, choose what shows on cards',
            onTap: () =>
                Navigator.of(context).push(MaterialPageRoute(builder: (_) => const ServicesAdminScreen())),
          ),
          _AdminTile(
            icon: Icons.table_view_outlined,
            title: 'Import and export Excel',
            subtitle: 'Load customers from an Excel sheet, or download them',
            onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const ExcelScreen())),
          ),
          _AdminTile(
            icon: Icons.event_repeat,
            title: 'Renewal sync',
            subtitle: 'Update expiry dates from the provider customer list (Airtel CSV)',
            onTap: () =>
                Navigator.of(context).push(MaterialPageRoute(builder: (_) => const RenewalSyncScreen())),
          ),
          const SizedBox(height: 18),
          Center(
            child: Text(
              'Server: ${Api.instance.serverUrl}',
              style: const TextStyle(color: pcsMuted, fontSize: 12),
            ),
          ),
        ]),
      ),
    ]);
  }
}

class _AdminTile extends StatelessWidget {
  const _AdminTile({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.onTap,
    this.muted = false,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final VoidCallback onTap;
  final bool muted;

  @override
  Widget build(BuildContext context) {
    final color = muted ? pcsMuted : pcsBlue;
    return Card(
      margin: const EdgeInsets.symmetric(vertical: 6),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Row(children: [
            Container(
              width: 50,
              height: 50,
              decoration: BoxDecoration(color: color.withAlpha(30), borderRadius: BorderRadius.circular(16)),
              child: Icon(icon, color: color, size: 26),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(title,
                    style: TextStyle(
                        fontSize: 16, fontWeight: FontWeight.w800, color: muted ? pcsMuted : pcsDeepBlue)),
                const SizedBox(height: 2),
                Text(subtitle, style: const TextStyle(fontSize: 13, color: pcsMuted)),
              ]),
            ),
            const Icon(Icons.chevron_right, color: pcsMuted),
          ]),
        ),
      ),
    );
  }
}
