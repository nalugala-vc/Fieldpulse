import 'package:fieldpulse/core/di/injection.dart';
import 'package:fieldpulse/core/jobs/data/jobs_repository.dart';
import 'package:fieldpulse/core/jobs/models/job_models.dart';
import 'package:fieldpulse/core/routes/app_routes.dart' show AppRoutePaths;
import 'package:fieldpulse/core/utils/theme/app_pallete.dart';
import 'package:fieldpulse/core/utils/theme/app_theme.dart';
import 'package:fieldpulse/features/technicians/jobs/data/osrm_directions_service.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:geolocator/geolocator.dart';
import 'package:go_router/go_router.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:intl/intl.dart';
import 'package:latlong2/latlong.dart';
import 'package:url_launcher/url_launcher.dart';

/// Full-screen map with a draggable sheet: job summary + turn-by-turn + open in Maps.
class TechnicianJobNavigationScreen extends StatefulWidget {
  const TechnicianJobNavigationScreen({super.key, required this.jobId});

  final int jobId;

  @override
  State<TechnicianJobNavigationScreen> createState() =>
      _TechnicianJobNavigationScreenState();
}

class _TechnicianJobNavigationScreenState
    extends State<TechnicianJobNavigationScreen> {
  final _jobs = getIt<JobsRepository>();
  final _routing = OsrmDirectionsService();
  final _mapController = MapController();

  JobDetail? _detail;
  String? _loadError;

  LatLng? _destination;
  LatLng? _userLocation;
  OsrmRouteResult? _route;
  String? _routeNote;

  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _bootstrap();
  }

  @override
  void dispose() {
    _mapController.dispose();
    super.dispose();
  }

  Future<void> _bootstrap() async {
    setState(() {
      _loading = true;
      _loadError = null;
      _routeNote = null;
    });

    final jobRes = await _jobs.getJob(widget.jobId);
    if (!mounted) return;

    await jobRes.match(
      (f) async {
        if (!mounted) return;
        setState(() {
          _loading = false;
          _loadError = f.message;
        });
      },
      (detail) async {
        if (!mounted) return;
        setState(() => _detail = detail);
        await _resolveDestination(detail);
        await _tryLocationAndRoute();
        if (!mounted) return;
        setState(() => _loading = false);
        _fitMap();
      },
    );
  }

  Future<void> _resolveDestination(JobDetail detail) async {
    final s = detail.summary;
    LatLng? dest;
    if (s.latitude != null && s.longitude != null) {
      dest = LatLng(s.latitude!, s.longitude!);
    } else if (s.address.trim().isNotEmpty) {
      dest = await geocodeJobAddress(s.address);
      if (dest == null) {
        _routeNote =
            'Could not find coordinates for this address. Try opening Maps below.';
      }
    } else {
      _routeNote = 'This job has no address coordinates yet.';
    }
    if (!mounted) return;
    setState(() => _destination = dest);
  }

  Future<void> _tryLocationAndRoute() async {
    final dest = _destination;
    if (dest == null) return;

    final user = await _tryUserLocation();
    if (!mounted) return;
    setState(() => _userLocation = user);

    if (user != null) {
      final route = await _routing.fetchRoute(from: user, to: dest);
      if (!mounted) return;
      setState(() {
        _route = route;
        if (route == null) {
          _routeNote ??=
              'Could not load a driving route. You can still open turn-by-turn in Maps.';
        }
      });
    } else {
      setState(() {
        _routeNote ??=
            'Location off or denied — map shows the job site. Enable location for in-app steps, or open Maps.';
      });
    }
  }

  Future<LatLng?> _tryUserLocation() async {
    var perm = await Geolocator.checkPermission();
    if (perm == LocationPermission.denied) {
      perm = await Geolocator.requestPermission();
    }
    if (perm == LocationPermission.denied ||
        perm == LocationPermission.deniedForever) {
      return null;
    }
    try {
      final p = await Geolocator.getCurrentPosition();
      return LatLng(p.latitude, p.longitude);
    } catch (_) {
      return null;
    }
  }

  void _fitMap() {
    final dest = _destination;
    if (dest == null) return;
    final coords = <LatLng>[dest];
    if (_userLocation != null) coords.add(_userLocation!);
    if (_route != null && _route!.points.isNotEmpty) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        try {
          _mapController.fitCamera(
            CameraFit.coordinates(
              coordinates: _route!.points,
              padding: const EdgeInsets.only(
                left: 20,
                right: 20,
                top: 100,
                bottom: 220,
              ),
              maxZoom: 17,
            ),
          );
        } catch (_) {}
      });
      return;
    }
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      try {
        _mapController.fitCamera(
          CameraFit.coordinates(
            coordinates: coords,
            padding: const EdgeInsets.only(
              left: 20,
              right: 20,
              top: 100,
              bottom: 220,
            ),
            maxZoom: 16,
          ),
        );
      } catch (_) {}
    });
  }

  Future<void> _openInSystemMaps() async {
    final dest = _destination;
    if (dest == null) return;
    final lat = dest.latitude;
    final lng = dest.longitude;
    final uri = _mapsDirectionsUri(lat, lng);
    try {
      await launchUrl(uri, mode: LaunchMode.externalApplication);
    } catch (_) {}
  }

  Future<void> _openJobDetail() async {
    if (!mounted) return;
    context.push(AppRoutePaths.technicianJob(widget.jobId));
  }

  @override
  Widget build(BuildContext context) {
    if (_loadError != null) {
      return Scaffold(
        backgroundColor: AppPallete.scaffoldBg,
        appBar: AppBar(
          leading: IconButton(
            icon: const Icon(Icons.close, color: AppPallete.cypress),
            onPressed: () => context.pop(),
          ),
          title: Text(
            'Directions',
            style: GoogleFonts.plusJakartaSans(
              fontWeight: FontWeight.w600,
              color: AppPallete.cypress,
            ),
          ),
        ),
        body: Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Text(
              _loadError!,
              textAlign: TextAlign.center,
              style: GoogleFonts.plusJakartaSans(color: AppPallete.error),
            ),
          ),
        ),
      );
    }

    final detail = _detail;
    final dest = _destination;

    return Scaffold(
      backgroundColor: Colors.black,
      body: Stack(
        fit: StackFit.expand,
        children: [
          if (dest != null)
            FlutterMap(
              mapController: _mapController,
              options: MapOptions(
                initialCenter: dest,
                initialZoom: 14,
                minZoom: 3,
                maxZoom: 19,
                interactionOptions: const InteractionOptions(
                  flags: InteractiveFlag.all,
                ),
              ),
              children: [
                TileLayer(
                  urlTemplate: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
                  userAgentPackageName: 'com.fieldwire.fieldwire',
                ),
                if (_route != null && _route!.points.length >= 2)
                  PolylineLayer(
                    polylines: [
                      Polyline(
                        points: _route!.points,
                        strokeWidth: 5,
                        color: AppPallete.cypress.withValues(alpha: 0.88),
                      ),
                    ],
                  ),
                MarkerLayer(
                  markers: [
                    Marker(
                      point: dest,
                      width: 40,
                      height: 40,
                      alignment: Alignment.bottomCenter,
                      child: Icon(
                        Icons.place_rounded,
                        size: 40,
                        color: Colors.red.shade700,
                        shadows: const [
                          Shadow(
                            blurRadius: 4,
                            color: Colors.black38,
                            offset: Offset(0, 2),
                          ),
                        ],
                      ),
                    ),
                    if (_userLocation != null)
                      Marker(
                        point: _userLocation!,
                        width: 32,
                        height: 32,
                        child: Container(
                          decoration: BoxDecoration(
                            color: AppPallete.softjade,
                            shape: BoxShape.circle,
                            border: Border.all(
                              color: AppPallete.cypress,
                              width: 2,
                            ),
                          ),
                          alignment: Alignment.center,
                          child: const Icon(
                            Icons.navigation_rounded,
                            size: 14,
                            color: AppPallete.cypress,
                          ),
                        ),
                      ),
                  ],
                ),
                SimpleAttributionWidget(
                  alignment: Alignment.bottomRight,
                  backgroundColor: Colors.white70,
                  source: Text(
                    '© OpenStreetMap',
                    style: GoogleFonts.plusJakartaSans(
                      fontSize: 10,
                      color: AppPallete.cypress,
                    ),
                  ),
                ),
              ],
            )
          else
            const ColoredBox(color: Color(0xFFE8E8E8)),
          if (_loading)
            const ColoredBox(
              color: Color(0x66000000),
              child: Center(
                child: CircularProgressIndicator(color: AppPallete.cypress),
              ),
            ),
          SafeArea(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(8, 4, 8, 0),
              child: Row(
                children: [
                  Material(
                    color: Colors.white,
                    shape: const CircleBorder(),
                    elevation: 2,
                    child: IconButton(
                      icon: const Icon(Icons.arrow_back_rounded),
                      color: AppPallete.cypress,
                      onPressed: () => context.pop(),
                    ),
                  ),
                  const Spacer(),
                  Material(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(24),
                    elevation: 2,
                    child: InkWell(
                      onTap: _bootstrap,
                      borderRadius: BorderRadius.circular(24),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 14,
                          vertical: 10,
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const Icon(Icons.my_location_rounded,
                                size: 20, color: AppPallete.cypress),
                            const SizedBox(width: 6),
                            Text(
                              'Refresh',
                              style: GoogleFonts.plusJakartaSans(
                                fontWeight: FontWeight.w600,
                                color: AppPallete.cypress,
                                fontSize: 14,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
          if (detail != null && dest != null)
            DraggableScrollableSheet(
              initialChildSize: 0.32,
              minChildSize: 0.22,
              maxChildSize: 0.78,
              builder: (context, scrollController) {
                return Material(
                  color: AppPallete.scaffoldBg,
                  borderRadius: const BorderRadius.vertical(
                    top: Radius.circular(20),
                  ),
                  elevation: 12,
                  clipBehavior: Clip.antiAlias,
                  child: CustomScrollView(
                    controller: scrollController,
                    slivers: [
                      SliverToBoxAdapter(
                        child: Column(
                          children: [
                            const SizedBox(height: 10),
                            Container(
                              width: 40,
                              height: 4,
                              decoration: BoxDecoration(
                                color: AppPallete.fieldpulseGrey,
                                borderRadius: BorderRadius.circular(4),
                              ),
                            ),
                            const SizedBox(height: 16),
                            Padding(
                              padding:
                                  const EdgeInsets.symmetric(horizontal: 20),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    detail.summary.customerName,
                                    style: GoogleFonts.plusJakartaSans(
                                      fontSize: 20,
                                      fontWeight: FontWeight.w700,
                                      color: AppPallete.cypress,
                                    ),
                                  ),
                                  if (detail.summary.address.isNotEmpty) ...[
                                    const SizedBox(height: 6),
                                    Text(
                                      detail.summary.address,
                                      style: GoogleFonts.plusJakartaSans(
                                        fontSize: 14,
                                        height: 1.35,
                                        color: AppPallete.greyColor,
                                      ),
                                    ),
                                  ],
                                  const SizedBox(height: 8),
                                  Text(
                                    _scheduleLine(detail.summary),
                                    style: GoogleFonts.plusJakartaSans(
                                      fontSize: 13,
                                      fontWeight: FontWeight.w600,
                                      color: AppPallete.black,
                                    ),
                                  ),
                                  if (_route != null &&
                                      _route!.distanceMeters != null &&
                                      _route!.durationSeconds != null) ...[
                                    const SizedBox(height: 6),
                                    Text(
                                      '${_formatDistance(_route!.distanceMeters!)} · ${_formatDuration(_route!.durationSeconds!)}',
                                      style: GoogleFonts.plusJakartaSans(
                                        fontSize: 13,
                                        color: AppPallete.greyColor,
                                      ),
                                    ),
                                  ],
                                  if (_routeNote != null) ...[
                                    const SizedBox(height: 10),
                                    Text(
                                      _routeNote!,
                                      style: GoogleFonts.plusJakartaSans(
                                        fontSize: 12,
                                        height: 1.35,
                                        color: AppPallete.greyColor,
                                      ),
                                    ),
                                  ],
                                ],
                              ),
                            ),
                            const SizedBox(height: 16),
                            Padding(
                              padding:
                                  const EdgeInsets.symmetric(horizontal: 20),
                              child: Row(
                                children: [
                                  Expanded(
                                    child: OutlinedButton(
                                      onPressed: _openJobDetail,
                                      child: Text(
                                        'Job details',
                                        style: GoogleFonts.plusJakartaSans(
                                          fontWeight: FontWeight.w600,
                                        ),
                                      ),
                                    ),
                                  ),
                                  const SizedBox(width: 12),
                                  Expanded(
                                    child: ElevatedButton(
                                      style: AppTheme.primaryCtaElevated,
                                      onPressed: _openInSystemMaps,
                                      child: Text(
                                        'Open in Maps',
                                        style: GoogleFonts.plusJakartaSans(
                                          fontWeight: FontWeight.w600,
                                        ),
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(height: 20),
                            if (_route != null && _route!.steps.isNotEmpty)
                              Padding(
                                padding:
                                    const EdgeInsets.fromLTRB(20, 0, 20, 8),
                                child: Align(
                                  alignment: Alignment.centerLeft,
                                  child: Text(
                                    'Steps',
                                    style: GoogleFonts.plusJakartaSans(
                                      fontSize: 13,
                                      fontWeight: FontWeight.w700,
                                      color: AppPallete.greyColor,
                                      letterSpacing: 0.5,
                                    ),
                                  ),
                                ),
                              ),
                          ],
                        ),
                      ),
                      if (_route != null && _route!.steps.isNotEmpty)
                        SliverList(
                          delegate: SliverChildBuilderDelegate(
                            (context, index) {
                              final step = _route!.steps[index];
                              return Padding(
                                padding: EdgeInsets.fromLTRB(
                                  20,
                                  0,
                                  20,
                                  index == _route!.steps.length - 1 ? 24 : 12,
                                ),
                                child: Row(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    SizedBox(
                                      width: 28,
                                      child: Text(
                                        '${index + 1}.',
                                        style: GoogleFonts.plusJakartaSans(
                                          fontSize: 14,
                                          fontWeight: FontWeight.w700,
                                          color: AppPallete.cypress,
                                        ),
                                      ),
                                    ),
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          Text(
                                            step.instruction,
                                            style: GoogleFonts.plusJakartaSans(
                                              fontSize: 15,
                                              height: 1.35,
                                              fontWeight: FontWeight.w500,
                                            ),
                                          ),
                                          if (step.distanceMeters > 2) ...[
                                            const SizedBox(height: 4),
                                            Text(
                                              _formatDistance(
                                                step.distanceMeters,
                                              ),
                                              style:
                                                  GoogleFonts.plusJakartaSans(
                                                fontSize: 12,
                                                color: AppPallete.greyColor,
                                              ),
                                            ),
                                          ],
                                        ],
                                      ),
                                    ),
                                  ],
                                ),
                              );
                            },
                            childCount: _route!.steps.length,
                          ),
                        )
                      else if (!_loading)
                        SliverToBoxAdapter(
                          child: Padding(
                            padding: const EdgeInsets.fromLTRB(20, 0, 20, 32),
                            child: Text(
                              _userLocation == null
                                  ? 'Turn on location to see step-by-step directions here, or use Open in Maps for voice navigation.'
                                  : 'No step list available. Use Open in Maps for full turn-by-turn.',
                              style: GoogleFonts.plusJakartaSans(
                                fontSize: 13,
                                height: 1.4,
                                color: AppPallete.greyColor,
                              ),
                            ),
                          ),
                        ),
                    ],
                  ),
                );
              },
            ),
        ],
      ),
    );
  }

  static String _scheduleLine(JobSummary s) {
    final fmt = DateFormat.yMMMd().add_jm();
    return '${fmt.format(s.scheduledStart.toLocal())} – ${fmt.format(s.scheduledEnd.toLocal())}';
  }

  static String _formatDistance(double m) {
    if (m >= 1000) return '${(m / 1000).toStringAsFixed(1)} km';
    return '${m.round()} m';
  }

  static String _formatDuration(double seconds) {
    final m = (seconds / 60).round();
    if (m < 60) return '$m min';
    final h = m ~/ 60;
    final mm = m % 60;
    return '${h}h ${mm}min';
  }
}

Uri _mapsDirectionsUri(double lat, double lng) {
  if (kIsWeb) {
    return Uri.parse(
      'https://www.google.com/maps/dir/?api=1&destination=$lat,$lng&travelmode=driving',
    );
  }
  switch (defaultTargetPlatform) {
    case TargetPlatform.iOS:
      return Uri.parse('http://maps.apple.com/?daddr=$lat,$lng&dirflg=d');
    default:
      return Uri.parse(
        'https://www.google.com/maps/dir/?api=1&destination=$lat,$lng&travelmode=driving',
      );
  }
}
