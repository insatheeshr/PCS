import 'package:flutter/material.dart';
import 'package:geolocator/geolocator.dart';

import '../api.dart';
import '../models.dart';
import '../widgets/common.dart';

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

  @override
  Widget build(BuildContext context) {
    final p = _position;
    return Scaffold(
      appBar: AppBar(title: Text(_install ? 'Complete installation' : 'Capture location')),
      body: ListView(padding: const EdgeInsets.all(16), children: [
        Card(
          child: ListTile(
            title: Text(widget.customer.name, style: const TextStyle(fontWeight: FontWeight.w700)),
            subtitle: Text(widget.customer.address ?? ''),
          ),
        ),
        const SizedBox(height: 8),
        Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(color: Colors.amber.shade50, borderRadius: BorderRadius.circular(8)),
          child: const Text(
            'Stand at the customer\'s place before you tap the button. '
            'The location is read from the phone\'s GPS and cannot be typed.',
          ),
        ),
        const SizedBox(height: 16),
        if (_install) ...[
          TextField(
            controller: _pon,
            decoration: const InputDecoration(labelText: 'PON ID (optional, like 2-10)'),
          ),
          const SizedBox(height: 16),
        ],
        FilledButton.icon(
          onPressed: (_reading || _saving) ? null : _readGps,
          icon: _reading
              ? const SizedBox(
                  height: 18, width: 18, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
              : const Icon(Icons.my_location),
          label: Text(_reading ? 'Reading GPS…' : (p == null ? 'Get my location' : 'Read again')),
        ),
        if (_gpsError != null)
          Padding(
            padding: const EdgeInsets.only(top: 12),
            child: Text(_gpsError!, style: TextStyle(color: Colors.red.shade700)),
          ),
        if (p != null) ...[
          const SizedBox(height: 16),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text('Latitude: ${p.latitude.toStringAsFixed(6)}'),
                Text('Longitude: ${p.longitude.toStringAsFixed(6)}'),
                Text('Accuracy: about ${p.accuracy.round()} m  (smaller is better)'),
                if (p.isMocked)
                  Text('A fake location app seems to be on. Turn it off.',
                      style: TextStyle(color: Colors.red.shade700)),
              ]),
            ),
          ),
          const SizedBox(height: 12),
          FilledButton.icon(
            onPressed: _saving ? null : _save,
            icon: _saving
                ? const SizedBox(
                    height: 18, width: 18, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                : const Icon(Icons.check),
            label: Text(_install ? 'Confirm installation' : 'Save location'),
          ),
        ],
        if (_saveError != null)
          Padding(
            padding: const EdgeInsets.only(top: 12),
            child: Text(_saveError!, style: TextStyle(color: Colors.red.shade700)),
          ),
      ]),
    );
  }
}
