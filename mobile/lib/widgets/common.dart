import 'package:flutter/material.dart';

void showMessage(BuildContext context, String text, {bool error = false}) {
  ScaffoldMessenger.of(context).hideCurrentSnackBar();
  ScaffoldMessenger.of(context).showSnackBar(SnackBar(
    content: Text(text),
    backgroundColor: error ? Colors.red.shade700 : null,
    duration: Duration(seconds: error ? 6 : 3),
  ));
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
            const Icon(Icons.cloud_off, size: 48, color: Colors.grey),
            const SizedBox(height: 12),
            Text(message, textAlign: TextAlign.center),
            const SizedBox(height: 16),
            FilledButton.icon(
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
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
      decoration: BoxDecoration(color: background, borderRadius: BorderRadius.circular(10)),
      child: Text(text, style: TextStyle(fontSize: 12, color: foreground, fontWeight: FontWeight.w600)),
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
