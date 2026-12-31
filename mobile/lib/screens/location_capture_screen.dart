import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart' hide Text;
import 'package:geolocator/geolocator.dart';

import '../api.dart';
import '../models.dart';
import '../theme.dart';
import '../widgets/common.dart';
import '../i18n.dart';

enum CaptureMode { installation, locationOnly }

/// Reads the phone's GPS and saves it. Used both to complete an installation and,
/// for already-installed customers, to add the missing location.
class LocationCaptureScreen extends StatefulWidget {
  const LocationCaptureScreen({super.key, required this.customer, required this.mode});
  final Customer customer;
  final CaptureMode mode;

  @override
  State<LocationCaptureScreen> createState() => _LocationCaptureScreenState();
}

class _LocationCaptureScreenState extends State<LocationCaptureScreen> {
  final _pon = TextEditingController();
  Position? _position;
  bool _reading = false;
  bool _saving = false;
  String? _gpsError;
  String? _saveError;

  bool get _install => widget.mode == CaptureMode.installation;

  @override
  void initState() {
    super.initState();
    _pon.text = widget.customer.ponId ?? '';
  }

  @override
  void dispose() {
    _pon.dispose();
    super.dispose();
  }

  Future<void> _readGps() async {
    setState(() {
      _reading = true;
      _gpsError = null;
      _saveError = null;
      _position = null;
    });
    try {
      if (kIsWeb) {
        throw 'GPS capture works only in the phone app. Open this customer in the PCS app on your phone.';
      }
      if (!await Geolocator.isLocationServiceEnabled()) {
        throw 'Location is switched off. Turn on Location (GPS) in the phone settings and try again.';
      }
      var permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied) {
        permission = await Geolocator.requestPermission();
      }
      if (permission == LocationPermission.denied) {
        throw 'Location permission was not given. Allow it and try again.';
      }
      if (permission == LocationPermission.deniedForever) {
        throw 'Location permission is blocked. Open the phone Settings > Apps > PCS > Permissions and allow Location.';
      }
      final p = await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(
          accuracy: LocationAccuracy.best,
          timeLimit: Duration(seconds: 40),
        ),
      );
      if (mounted) setState(() => _position = p);
    } catch (e) {
      if (mounted) {
        setState(() => _gpsError = e is String
            ? e
            : 'Could not get a GPS reading. Go outside or near a window, wait a few seconds and try again.');
      }
    } finally {
      if (mounted) setState(() => _reading = false);
    }
  }

  Future<void> _save() async {
    final p = _position;
    if (p == null) return;
    setState(() {
      _saving = true;
      _saveError = null;
    });
    final reading = LocationReading(
      latitude: p.latitude,
      longitude: p.longitude,
      accuracyM: p.accuracy,
      isMock: p.isMocked,
      capturedAt: p.timestamp,
    );
    try {
      if (_install) {
        await Api.instance.completeInstallation(widget.customer.id, reading, ponId: _pon.text.trim());
      } else {
        await Api.instance.captureLocation(widget.customer.id, reading);
      }
      if (!mounted) return;
      showMessage(context, _install ? 'Installation saved.' : 'Location saved.');
      Navigator.of(context).pop(true);
    } on ApiException catch (e) {
      if (mounted) setState(() => _saveError = e.message);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Widget _error(String text) {
    return Container(
      margin: const EdgeInsets.only(top: 14),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(color: Colors.red.shade50, borderRadius: BorderRadius.circular(12)),
      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Icon(Icons.error_outline, size: 20, color: Colors.red.shade700),
        const SizedBox(width: 8),
        Expanded(child: Text(text, style: TextStyle(color: Colors.red.shade700))),
      ]),
    );
  }

  @override
  Widget build(BuildContext context) {
    final p = _position;
    final c = widget.customer;
    return Scaffold(
      appBar: pcsAppBar(_install ? 'Complete installation' : 'Capture location'),
      body: ListView(padding: const EdgeInsets.all(16), children: [
        Card(
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Row(children: [
              InitialsAvatar(name: c.name, size: 46),
              const SizedBox(width: 12),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(c.name,
                      style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800, color: pcsDeepBlue)),
                  if ((c.address ?? '').trim().isNotEmpty)
                    Text(c.address!.trim(), maxLines: 2, overflow: TextOverflow.ellipsis,
                        style: const TextStyle(color: pcsMuted, fontSize: 13)),
                ]),
              ),
            ]),
          ),
        ),
        const SizedBox(height: 12),
        Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(color: pcsLightBlue, borderRadius: BorderRadius.circular(16)),
          child: const Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Icon(Icons.info_outline, color: pcsBlue),
            SizedBox(width: 10),
            Expanded(
              child: Text(
                'Stand at the customer\'s place before you tap the button. '
                'The location is read from the phone\'s GPS and cannot be typed.',
                style: TextStyle(color: pcsDeepBlue, height: 1.3),
              ),
            ),
          ]),
        ),
        const SizedBox(height: 24),
        Center(
          child: Container(
            width: 120,
            height: 120,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: p == null ? pcsLightBlue : Colors.green.shade50,
            ),
            child: Icon(
              p == null ? Icons.my_location : Icons.check_circle_outline,
              size: 56,
              color: p == null ? pcsBlue : Colors.green.shade700,
            ),
          ),
        ),
        const SizedBox(height: 24),
        if (_install) ...[
          TextField(
            controller: _pon,
            decoration: InputDecoration(
              labelText: tr('PON ID (optional, like 2-10)'),
              prefixIcon: Icon(Icons.router_outlined),
            ),
          ),
          const SizedBox(height: 16),
        ],
        FilledButton.icon(
          onPressed: (_reading || _saving) ? null : _readGps,
          icon: _reading
              ? const SizedBox(
                  height: 20, width: 20, child: CircularProgressIndicator(strokeWidth: 2.4, color: Colors.white))
              : const Icon(Icons.gps_fixed),
          label: Text(_reading ? 'Reading GPS…' : (p == null ? 'Get my location' : 'Read again')),
        ),
        if (_gpsError != null) _error(_gpsError!),
        if (p != null) ...[
          const SizedBox(height: 16),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                const Text('Your reading',
                    style: TextStyle(fontSize: 15, fontWeight: FontWeight.w800, color: pcsDeepBlue)),
                const SizedBox(height: 8),
                InfoRow('Latitude', p.latitude.toStringAsFixed(6)),
                InfoRow('Longitude', p.longitude.toStringAsFixed(6)),
                InfoRow('Accuracy', 'about ${p.accuracy.round()} m'),
                const SizedBox(height: 6),
                _signalChip(p.accuracy),
                if (p.isMocked)
                  Padding(
                    padding: const EdgeInsets.only(top: 8),
                    child: Text('A fake location app seems to be on. Turn it off.',
                        style: TextStyle(color: Colors.red.shade700)),
                  ),
              ]),
            ),
          ),
          const SizedBox(height: 12),
          FilledButton.icon(
            style: FilledButton.styleFrom(backgroundColor: Colors.green.shade700),
            onPressed: _saving ? null : _save,
            icon: _saving
                ? const SizedBox(
                    height: 20, width: 20, child: CircularProgressIndicator(strokeWidth: 2.4, color: Colors.white))
                : const Icon(Icons.check),
            label: Text(_install ? 'Confirm installation' : 'Save location'),
          ),
        ],
        if (_saveError != null) _error(_saveError!),
      ]),
    );
  }

  Widget _signalChip(double accuracy) {
    if (accuracy <= 20) {
      return Pill('Excellent signal', background: Colors.green.shade50, foreground: Colors.green.shade800);
    }
    if (accuracy <= 50) {
      return const Pill('Good signal', background: pcsLightBlue, foreground: pcsDeepBlue);
    }
    return Pill('Weak signal. It may be refused, read again outside.',
        background: Colors.orange.shade50, foreground: Colors.orange.shade900);
  }
}
