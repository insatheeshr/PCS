import 'package:flutter/material.dart' hide Text;
import 'package:url_launcher/url_launcher.dart';

import '../api.dart';
import '../models.dart';
import '../session.dart';
import '../theme.dart';
import 'common.dart';
import '../i18n.dart';

/// Shared helpers for renewals of prepaid services: dates, colours, call, text message, renew, note.

const _months = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];

String formatDate(String? iso) {
  if (iso == null || iso.isEmpty) return '';
  final d = DateTime.tryParse(iso);
  if (d == null) return iso;
  return '${d.day.toString().padLeft(2, '0')} ${_months[d.month - 1]} ${d.year}';
}

String daysLeftText(int? days) {
  if (days == null) return tr('No expiry date');
  if (days < 0) return days == -1 ? tr('Expired yesterday') : tr('Expired ${-days} days ago');
  if (days == 0) return tr('Expires today');
  if (days == 1) return tr('Expires tomorrow');
  return tr('In $days days');
}

Color daysLeftColor(int? days) {
  if (days == null) return pcsMuted;
  if (days < 0) return const Color(0xFFB3261E);
  if (days <= 1) return const Color(0xFFD9480F);
  return const Color(0xFF8A5A00);
}

Service? serviceOf(Customer c) => Session.instance.serviceById[c.serviceId];

Future<void> callCustomer(BuildContext context, Customer c) async {
  final number = c.mobile;
  if (number == null || number.isEmpty) {
    showMessage(context, 'This customer has no mobile number.', error: true);
    return;
  }
  try {
    final ok = await launchUrl(Uri(scheme: 'tel', path: number));
    if (!ok && context.mounted) showMessage(context, 'Could not open the phone dialer.', error: true);
  } catch (_) {
    if (context.mounted) showMessage(context, 'Could not open the phone dialer.', error: true);
  }
}

String renewalMessage(Customer c) {
  final service = serviceOf(c)?.name ?? '';
  final date = formatDate(c.expiryDate);
  final expired = (c.daysLeft ?? 0) < 0;
  final when = date.isEmpty ? 'soon' : 'on $date';
  final verb = expired ? 'expired' : 'will expire';
  return 'Dear ${c.name}, your $service internet plan $verb $when. '
      'Please renew it to keep using the internet without interruption. Thank you, PCS';
}

Future<void> textCustomer(BuildContext context, Customer c) async {
  final number = c.mobile;
  if (number == null || number.isEmpty) {
    showMessage(context, 'This customer has no mobile number.', error: true);
    return;
  }
  final uri = Uri.parse('sms:$number?body=${Uri.encodeComponent(renewalMessage(c))}');
  try {
    final ok = await launchUrl(uri);
    if (!ok && context.mounted) showMessage(context, 'Could not open the messages app.', error: true);
  } catch (_) {
    if (context.mounted) showMessage(context, 'Could not open the messages app.', error: true);
  }
}

Future<void> openRenewalSite(BuildContext context, Customer c) async {
  final url = serviceOf(c)?.renewalUrl;
  if (url == null || url.isEmpty) {
    showMessage(context, 'No renewal website is set for this service. The admin can add it in Admin > Services.',
        error: true);
    return;
  }
  try {
    final ok = await launchUrl(Uri.parse(url), mode: LaunchMode.externalApplication);
    if (!ok && context.mounted) showMessage(context, 'Could not open the browser.', error: true);
  } catch (_) {
    if (context.mounted) showMessage(context, 'Could not open the browser.', error: true);
  }
}

/// Ask for a short note about the renewal call. Returns the updated customer, or null.
Future<Customer?> addRenewalNote(BuildContext context, Customer c) async {
  final ctrl = TextEditingController(text: '');
  final note = await showDialog<String>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: const Text('Renewal note'),
      content: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
        Wrap(spacing: 6, runSpacing: 6, children: [
          for (final quick in const ['No answer', 'Will renew', 'Call back later', 'Not interested'])
            ActionChip(label: Text(quick), onPressed: () => ctrl.text = tr(quick)),
        ]),
        const SizedBox(height: 10),
        TextField(
          controller: ctrl,
          maxLength: 500,
          maxLines: 3,
          minLines: 2,
          decoration: InputDecoration(hintText: tr('For example: will pay on 2 Jan')),
        ),
      ]),
      actions: [
        TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
        FilledButton(
          style: FilledButton.styleFrom(minimumSize: const Size(0, 44)),
          onPressed: () => Navigator.pop(ctx, ctrl.text.trim()),
          child: const Text('Save'),
        ),
      ],
    ),
  );
  if (note == null || note.isEmpty) return null;
  try {
    final updated = await Api.instance.addRenewalNote(c.id, note);
    if (context.mounted) showMessage(context, 'Note saved.');
    return updated;
  } on ApiException catch (e) {
    if (context.mounted) showMessage(context, e.message, error: true);
    return null;
  }
}

/// Switch the customer off after asking. Returns true when done.
Future<bool> deactivateCustomer(BuildContext context, Customer c) async {
  final ok = await showDialog<bool>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: const Text('Deactivate customer?'),
      content: Text(tr('${c.name} will be marked DeActive and removed from the renewal lists.')),
      actions: [
        TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
        FilledButton(
          style: FilledButton.styleFrom(backgroundColor: const Color(0xFFB3261E), minimumSize: const Size(0, 44)),
          onPressed: () => Navigator.pop(ctx, true),
          child: const Text('Deactivate'),
        ),
      ],
    ),
  );
  if (ok != true) return false;
  try {
    await Api.instance.updateCustomer(c.id, {'status': 'DeActive'});
    if (context.mounted) showMessage(context, 'Customer deactivated.');
    return true;
  } on ApiException catch (e) {
    if (context.mounted) showMessage(context, e.message, error: true);
    return false;
  }
}
