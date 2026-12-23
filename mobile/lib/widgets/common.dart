import 'package:flutter/material.dart' hide Text;

import '../theme.dart';
import '../i18n.dart';

void showMessage(BuildContext context, String text, {bool error = false}) {
  ScaffoldMessenger.of(context).hideCurrentSnackBar();
  ScaffoldMessenger.of(context).showSnackBar(SnackBar(
    content: Text(text),
    backgroundColor: error ? Colors.red.shade700 : null,
    duration: Duration(seconds: error ? 6 : 3),
  ));
}

/// Blue gradient app bar used on every pushed screen.
PreferredSizeWidget pcsAppBar(String title, {List<Widget>? actions, PreferredSizeWidget? bottom}) {
  return AppBar(
    title: Text(title),
    actions: actions,
    bottom: bottom,
    flexibleSpace: Container(decoration: const BoxDecoration(gradient: pcsGradient)),
  );
}

/// Big gradient top section used on the main tabs.
class PcsHeader extends StatelessWidget {
  const PcsHeader({
    super.key,
    required this.title,
    this.subtitle,
    this.trailing,
    this.child,
    this.bottomPadding = 22,
  });

  final String title;
  final String? subtitle;
  final Widget? trailing;
  final Widget? child;
  final double bottomPadding;

  @override
  Widget build(BuildContext context) {
    final top = MediaQuery.of(context).padding.top;
    return Container(
      width: double.infinity,
      padding: EdgeInsets.fromLTRB(20, top + 16, 20, bottomPadding),
      decoration: const BoxDecoration(
        gradient: pcsGradient,
        borderRadius: BorderRadius.only(
          bottomLeft: Radius.circular(30),
          bottomRight: Radius.circular(30),
        ),
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              if (subtitle != null)
                Text(subtitle!, style: TextStyle(color: Colors.white.withAlpha(215), fontSize: 14)),
              Text(
                title,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(color: Colors.white, fontSize: 26, fontWeight: FontWeight.w800),
              ),
            ]),
          ),
          if (trailing != null) trailing!,
        ]),
        if (child != null) ...[const SizedBox(height: 16), child!],
      ]),
    );
  }
}

String initialsOf(String name) {
  final parts = name.trim().split(RegExp(r'\s+')).where((p) => p.isNotEmpty).toList();
  if (parts.isEmpty) return '?';
  if (parts.length == 1) return parts[0].substring(0, 1).toUpperCase();
  return (parts[0].substring(0, 1) + parts[1].substring(0, 1)).toUpperCase();
}

class InitialsAvatar extends StatelessWidget {
  const InitialsAvatar({
    super.key,
    required this.name,
    this.color = pcsBlue,
    this.size = 44,
    this.onDark = false,
  });

  final String name;
  final Color color;
  final double size;
  final bool onDark;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: onDark ? Colors.white : color.withAlpha(36),
      ),
      child: Text(
        initialsOf(name),
        style: TextStyle(
          fontSize: size * 0.38,
          fontWeight: FontWeight.w800,
          color: onDark ? pcsBlue : color,
        ),
      ),
    );
  }
}

class SectionTitle extends StatelessWidget {
  const SectionTitle(this.text, {super.key});
  final String text;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(4, 18, 4, 8),
      child: Text(text,
          style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800, color: pcsDeepBlue)),
    );
  }
}

/// One "label ... value" line inside a details card.
class InfoRow extends StatelessWidget {
  const InfoRow(this.label, this.value, {super.key, this.trailing});
  final String label;
  final String value;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 7),
      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        SizedBox(width: 108, child: Text(label, style: const TextStyle(color: pcsMuted))),
        Expanded(
          child: SelectableText(
            value.isEmpty ? '—' : value,
            style: const TextStyle(fontWeight: FontWeight.w600),
          ),
        ),
        if (trailing != null) trailing!,
      ]),
    );
  }
}

class EmptyState extends StatelessWidget {
  const EmptyState({super.key, required this.icon, required this.title, this.subtitle});
  final IconData icon;
  final String title;
  final String? subtitle;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Container(
            width: 72,
            height: 72,
            decoration: const BoxDecoration(shape: BoxShape.circle, color: pcsLightBlue),
            child: Icon(icon, size: 34, color: pcsBlue),
          ),
          const SizedBox(height: 14),
          Text(title,
              textAlign: TextAlign.center,
              style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700, color: pcsDeepBlue)),
          if (subtitle != null) ...[
            const SizedBox(height: 4),
            Text(subtitle!, textAlign: TextAlign.center, style: const TextStyle(color: pcsMuted)),
          ],
        ]),
      ),
    );
  }
}

class ErrorBox extends StatelessWidget {
  const ErrorBox({super.key, required this.message, required this.onRetry});
  final String message;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 72,
              height: 72,
              decoration: BoxDecoration(shape: BoxShape.circle, color: Colors.red.shade50),
              child: Icon(Icons.cloud_off_outlined, size: 34, color: Colors.red.shade400),
            ),
            const SizedBox(height: 14),
            Text(message, textAlign: TextAlign.center),
            const SizedBox(height: 16),
            FilledButton.icon(
              style: FilledButton.styleFrom(minimumSize: const Size(160, 48)),
              onPressed: onRetry,
              icon: const Icon(Icons.refresh),
              label: const Text('Try again'),
            ),
          ],
        ),
      ),
    );
  }
}

class Pill extends StatelessWidget {
  const Pill(this.text, {super.key, required this.background, required this.foreground});
  final String text;
  final Color background;
  final Color foreground;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 3),
      decoration: BoxDecoration(color: background, borderRadius: BorderRadius.circular(20)),
      child: Text(text, style: TextStyle(fontSize: 12, color: foreground, fontWeight: FontWeight.w700)),
    );
  }
}

class StatusPill extends StatelessWidget {
  const StatusPill(this.status, {super.key});
  final String? status;

  @override
  Widget build(BuildContext context) {
    switch (status) {
      case 'Active':
        return Pill('Active', background: Colors.green.shade50, foreground: Colors.green.shade800);
      case 'DeActive':
        return Pill('DeActive', background: Colors.red.shade50, foreground: Colors.red.shade800);
      default:
        return Pill('No status', background: Colors.grey.shade200, foreground: Colors.grey.shade800);
    }
  }
}

class NoLocationPill extends StatelessWidget {
  const NoLocationPill({super.key});

  @override
  Widget build(BuildContext context) =>
      Pill('No location', background: Colors.amber.shade100, foreground: Colors.amber.shade900);
}
