import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:geolocator/geolocator.dart';
import 'package:latlong2/latlong.dart';

import '../../models/issue_report_draft.dart';
import '../../theme/app_palette.dart';
import '../../widgets/report_step_indicator.dart';
import '../../widgets/theme_toggle_button.dart';
import 'report_review_screen.dart';

class ReportLocationScreen extends StatefulWidget {
  final IssueReportDraft draft;
  const ReportLocationScreen({super.key, required this.draft});

  @override
  State<ReportLocationScreen> createState() => _ReportLocationScreenState();
}

class _ReportLocationScreenState extends State<ReportLocationScreen> {
  static const LatLng _sahiwalCenter = LatLng(30.6682, 73.1114);

  late final TextEditingController address;
  late final MapController _mapController;
  LatLng? _selectedLocation;
  bool _isLocating = false;

  @override
  void initState() {
    super.initState();
    address = TextEditingController(text: widget.draft.address);
    _mapController = MapController();
    if (widget.draft.latitude != null && widget.draft.longitude != null) {
      _selectedLocation = LatLng(
        widget.draft.latitude!,
        widget.draft.longitude!,
      );
    }
  }

  @override
  void dispose() {
    address.dispose();
    _mapController.dispose();
    super.dispose();
  }

  void _selectLocation(LatLng point) {
    setState(() {
      _selectedLocation = point;
      widget.draft.latitude = point.latitude;
      widget.draft.longitude = point.longitude;
    });
  }

  Future<void> _useCurrentLocation() async {
    if (_isLocating) return;
    setState(() => _isLocating = true);

    try {
      final serviceEnabled = await Geolocator.isLocationServiceEnabled();
      if (!serviceEnabled) {
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              'Location services are disabled. Please enable GPS and try again.',
            ),
          ),
        );
        return;
      }

      var permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied) {
        permission = await Geolocator.requestPermission();
        if (permission == LocationPermission.denied) {
          if (!mounted) return;
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text(
                'Location permission was denied. You can still tap the map to select a location.',
              ),
            ),
          );
          return;
        }
      }

      if (permission == LocationPermission.deniedForever) {
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: const Text(
              'Location permission is permanently denied. Enable it in app settings.',
            ),
            action: SnackBarAction(
              label: 'Settings',
              onPressed: Geolocator.openAppSettings,
            ),
          ),
        );
        return;
      }

      final position = await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(
          accuracy: LocationAccuracy.high,
        ),
      );
      if (!mounted) return;

      final point = LatLng(position.latitude, position.longitude);
      _selectLocation(point);
      _mapController.move(point, 16.0);

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Current location selected on the map.')),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Unable to get current location: $e')),
      );
    } finally {
      if (mounted) {
        setState(() => _isLocating = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.palette;
    return Scaffold(
      appBar: AppBar(
        title: const Text('Issue Location'),
        actions: const [ThemeToggleButton()],
        bottom: const ReportStepIndicator(currentStep: 4),
      ),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(20),
          children: [
            const _Step('STEP 4 OF 5', 'Where is the issue?'),
            const SizedBox(height: 8),
            Text(
              'A correct location helps the relevant department find the problem.',
              style: TextStyle(color: colors.textSecondary, fontSize: 14),
            ),
            const SizedBox(height: 20),
            Container(
              height: 240,
              decoration: BoxDecoration(
                color: colors.surfaceAlt,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: colors.borderStrong),
              ),
              clipBehavior: Clip.antiAlias,
              child: FlutterMap(
                mapController: _mapController,
                options: MapOptions(
                  initialCenter: _selectedLocation ?? _sahiwalCenter,
                  initialZoom: _selectedLocation != null ? 16.0 : 13.0,
                  onTap: (_, point) => _selectLocation(point),
                ),
                children: [
                  TileLayer(
                    urlTemplate:
                        'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
                    userAgentPackageName: 'com.example.civic_pulse',
                  ),
                  if (_selectedLocation != null)
                    MarkerLayer(
                      markers: [
                        Marker(
                          point: _selectedLocation!,
                          width: 45,
                          height: 45,
                          alignment: Alignment.topCenter,
                          child: Icon(
                            Icons.location_on,
                            size: 42,
                            color: colors.primary,
                          ),
                        ),
                      ],
                    ),
                  Align(
                    alignment: Alignment.bottomRight,
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 4,
                      ),
                      decoration: BoxDecoration(
                        color: colors.surface.withValues(alpha: 0.85),
                        borderRadius: const BorderRadius.only(
                          topLeft: Radius.circular(8),
                        ),
                      ),
                      child: Text(
                        '© OpenStreetMap contributors',
                        style: TextStyle(
                          fontSize: 10,
                          color: colors.textSecondary,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
            if (_selectedLocation != null) ...[
              const SizedBox(height: 8),
              Text(
                'Selected: ${_selectedLocation!.latitude.toStringAsFixed(5)}, '
                '${_selectedLocation!.longitude.toStringAsFixed(5)}',
                style: TextStyle(fontSize: 12.5, color: colors.textSecondary),
              ),
            ],
            const SizedBox(height: 14),
            OutlinedButton.icon(
              onPressed: _isLocating ? null : _useCurrentLocation,
              icon: _isLocating
                  ? const SizedBox(
                      width: 16,
                      height: 16,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Icon(Icons.my_location),
              label: Text(
                _isLocating ? 'Getting location...' : 'Use current location',
              ),
            ),
            const SizedBox(height: 20),
            Text(
              'Address or nearby landmark *',
              style: TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w700,
                color: colors.textPrimary,
              ),
            ),
            const SizedBox(height: 8),
            TextField(
              controller: address,
              onChanged: (v) => widget.draft.address = v,
              minLines: 2,
              maxLines: 3,
              decoration: const InputDecoration(
                hintText: 'Enter street, area, or nearby landmark',
              ),
            ),
            const SizedBox(height: 24),
            SizedBox(
              height: 54,
              child: ElevatedButton(
                onPressed: () {
                  if (address.text.trim().length < 4) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(
                        content: Text('Please enter the issue location.'),
                      ),
                    );
                    return;
                  }
                  widget.draft.address = address.text.trim();
                  Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (_) => ReportReviewScreen(draft: widget.draft),
                    ),
                  );
                },
                child: const Text('Review Report'),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _Step extends StatelessWidget {
  final String step, title;
  const _Step(this.step, this.title);

  @override
  Widget build(BuildContext c) {
    final colors = c.palette;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          step,
          style: TextStyle(
            color: colors.primary,
            fontSize: 12,
            fontWeight: FontWeight.w800,
            letterSpacing: 1,
          ),
        ),
        const SizedBox(height: 7),
        Text(
          title,
          style: TextStyle(
            fontSize: 24,
            fontWeight: FontWeight.w800,
            color: colors.textPrimary,
          ),
        ),
      ],
    );
  }
}
