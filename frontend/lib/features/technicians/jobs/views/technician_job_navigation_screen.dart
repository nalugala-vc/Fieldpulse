import 'dart:async';
import 'dart:math' show asin, cos, sin, sqrt;

import 'package:fieldpulse/core/di/injection.dart';
import 'package:fieldpulse/core/jobs/data/jobs_repository.dart';
import 'package:fieldpulse/core/network/connectivity_service.dart';
import 'package:fieldpulse/core/offline/job_cache_repository.dart';
import 'package:fieldpulse/core/jobs/models/job_models.dart';
import 'package:fieldpulse/core/utils/theme/app_pallete.dart';
import 'package:fieldpulse/core/utils/theme/app_theme.dart';
import 'package:fieldpulse/core/utils/toast/app_toast.dart';
import 'package:fieldpulse/features/technicians/jobs/data/osrm_directions_service.dart';
import 'package:fieldpulse/features/technicians/jobs/views/technician_checklist_sheet.dart';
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
  final JobCacheRepository? _cache = getIt.isRegistered<JobCacheRepository>()
      ? getIt<JobCacheRepository>()
      : null;
  final ConnectivityService? _connectivity =
      getIt.isRegistered<ConnectivityService>()
          ? getIt<ConnectivityService>()
          : null;
  final _routing = OsrmDirectionsService();
  final _mapController = MapController();

  JobDetail? _detail;
  String? _loadError;

  LatLng? _destination;
  LatLng? _userLocation;
  OsrmRouteResult? _route;
  String? _routeNote;

  bool _loading = true;
  bool _startingJob = false;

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

    // Skip the 30-second TCP timeout when offline — go straight to cache.
    final isOnline =
        await (_connectivity?.hasConnection ?? Future.value(true));

    if (!isOnline) {
      await _bootstrapFromCache(networkError: null);
      return;
    }

    final jobRes = await _jobs.getJob(widget.jobId);
    if (!mounted) return;

    await jobRes.match(
      (f) => _bootstrapFromCache(networkError: f.message),
      (detail) async {
        if (!mounted) return;
        setState(() => _detail = detail);
        unawaited(_cache?.cacheJobDetail(detail));
        await _resolveDestination(detail);
        await _tryLocationAndRoute();
        if (!mounted) return;
        setState(() => _loading = false);
        _fitMap();
      },
    );
  }

  /// Serves the job from local cache when offline or after a network error.
  Future<void> _bootstrapFromCache({required String? networkError}) async {
    // 1. Full detail cache.
    final cached = await _cache?.getCachedJobDetail(widget.jobId);
    if (!mounted) return;
    if (cached != null) {
      setState(() => _detail = cached);
      await _resolveDestination(cached);
      await _tryLocationAndRoute();
      if (!mounted) return;
      setState(() => _loading = false);
      _fitMap();
      return;
    }
    // 2. Summary-only fallback.
    final summary = await _cache?.getCachedJobSummary(widget.jobId);
    if (!mounted) return;
    if (summary != null) {
      final fallback = JobDetail(summary: summary);
      setState(() => _detail = fallback);
      await _resolveDestination(fallback);
      await _tryLocationAndRoute();
      if (!mounted) return;
      setState(() => _loading = false);
      _fitMap();
      return;
    }
    setState(() {
      _loading = false;
      _loadError = networkError ??
          'You\'re offline and this job hasn\'t been cached yet. '
              'Connect to the internet and open the job once to enable offline access.';
    });
  }

  Future<void> _resolveDestination(JobDetail detail) async {
    final s = detail.summary;
    LatLng? dest;
    final address = s.address.trim();

    // 1. Try geocoding the address text first — Nominatim gives a coordinate
    //    that OSRM's road network is guaranteed to know about.
    if (address.isNotEmpty) {
      final geocoded = await geocodeJobAddress(address);
      if (geocoded != null) {
        debugPrint(
          'Navigation: geocoded "$address" → '
          '(${geocoded.latitude.toStringAsFixed(6)}, '
          '${geocoded.longitude.toStringAsFixed(6)})',
        );
        dest = geocoded;
      } else {
        debugPrint('Navigation: Nominatim returned null for "$address"');
      }
    }

    // 2. Fall back to stored lat/lon only when geocoding fails.
    if (dest == null && s.latitude != null && s.longitude != null) {
      final stored = normalizeJobCoordinates(s.latitude, s.longitude);
      if (stored != null) {
        debugPrint(
          'Navigation: using stored coordinates '
          '(${stored.latitude.toStringAsFixed(6)}, '
          '${stored.longitude.toStringAsFixed(6)})',
        );
        dest = stored;
      } else {
        debugPrint('Navigation: stored lat/lon are invalid after normalization');
      }
    }

    if (dest == null) {
      _routeNote = address.isEmpty
          ? 'This job has no address or coordinates yet.'
          : 'Could not locate this address. Tap "Open in Maps" to navigate.';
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
      debugPrint(
        'Navigation: user location '
        '(${user.latitude.toStringAsFixed(6)}, '
        '${user.longitude.toStringAsFixed(6)})',
      );
      debugPrint(
        'Navigation: destination '
        '(${dest.latitude.toStringAsFixed(6)}, '
        '${dest.longitude.toStringAsFixed(6)})',
      );

      // Skip routing when the two points are clearly on different continental
      // road networks (e.g. simulator faking a location in another continent).
      // 800 km covers intra-country routes; anything beyond that is cross-ocean.
      final distanceKm = _haversineKm(user, dest);
      debugPrint('Navigation: distance to job ≈ ${distanceKm.round()} km');

      if (distanceKm > 800) {
        if (!mounted) return;
        setState(() {
          _routeNote =
              'Your device location is far from this job site (${distanceKm.round()} km). '
              'Tap "Open in Maps" for full GPS navigation.';
        });
        return;
      }

      String? routeCode;
      final route = await _routing.fetchRoute(
        from: user,
        to: dest,
        onFailureCode: (c) => routeCode = c,
      );
      if (!mounted) return;
      setState(() {
        _route = route;
        if (route == null) {
          if (routeCode == 'NoRoute' || routeCode == 'NoSegment') {
            _routeNote ??=
                'No driving route found to this address. Tap "Open in Maps" for GPS navigation.';
          } else {
            _routeNote ??=
                'Could not load a driving route. Tap "Open in Maps" for GPS navigation.';
          }
        }
      });
    } else {
      setState(() {
        _routeNote ??=
            'Location off or denied — map shows the job site. Enable location for in-app steps, or tap "Open in Maps".';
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
    final address = _detail?.summary.address.trim() ?? '';
    Uri uri;
    if (dest != null) {
      // Geocoded coordinates are the most reliable — they point to the exact
      // pin regardless of how the Maps app localises or spells the address.
      uri = _mapsDirectionsUri(dest.latitude, dest.longitude);
    } else if (address.isNotEmpty) {
      uri = _mapsDirectionsUriByAddress(address);
    } else {
      return;
    }
    try {
      await launchUrl(uri, mode: LaunchMode.externalApplication);
    } catch (_) {}
  }

  Future<void> _dialCustomer(String raw) async {
    final digits = raw.replaceAll(RegExp(r'[^\d+]'), '').trim();
    if (digits.isEmpty) {
      if (!mounted) return;
      AppToast.warning(
        context,
        'Invalid number',
        description: 'This phone number could not be used to place a call.',
      );
      return;
    }
    // tel: URIs are most reliable as a single parsed string (esp. leading +).
    final uri = Uri.parse('tel:$digits');
    try {
      final ok = await canLaunchUrl(uri);
      if (!mounted) return;
      if (!ok) {
        AppToast.error(
          context,
          'This device does not allow opening the dialer from the app.',
          title: 'Cannot open Phone',
        );
        return;
      }
      await launchUrl(uri, mode: LaunchMode.externalApplication);
    } catch (e) {
      if (!mounted) return;
      AppToast.error(
        context,
        e.toString(),
        title: 'Could not start call',
      );
    }
  }

  Future<void> _startJob() async {
    if (_startingJob) return;
    final summary = _detail?.summary;
    if (summary == null) return;
    final hasStoredPin =
        summary.latitude != null && summary.longitude != null;
    final hasResolvedDest = _destination != null;
    if (!hasStoredPin && !hasResolvedDest) {
      AppToast.warning(
        context,
        'Missing job site',
        description:
            'This job has no address we could locate and no map coordinates. '
            'Ask your manager to set the job address or pin before you can '
            'start on site.',
      );
      return;
    }
    final pos = await _tryUserLocation();
    if (!mounted) return;
    if (pos == null) {
      AppToast.warning(
        context,
        'Location needed',
        description:
            'Location is required to start the job. Enable location services '
            'and stand within 100 m of the job site.',
      );
      return;
    }
    final dest = _destination;
    if (dest != null) {
      final userLl = LatLng(pos.latitude, pos.longitude);
      final dMeters = _haversineMeters(userLl, dest);
      if (dMeters > 100) {
        AppToast.warning(
          context,
          'Too far from job pin',
          description:
              'Your location is about ${dMeters.round()} m from the pin on the map. '
              'Move within 100 m of the job site and try again.',
        );
        return;
      }
    }
    setState(() => _startingJob = true);

    // Check connectivity — queue the start locally when offline.
    final isOnline = await (_connectivity?.hasConnection ?? Future.value(true));
    if (!mounted) return;

    if (!isOnline) {
      // Save the GPS-verified start intent for replay when connectivity returns.
      await _cache?.queueJobStart(
        jobId: widget.jobId,
        latitude: pos.latitude,
        longitude: pos.longitude,
        siteLatitude: dest?.latitude,
        siteLongitude: dest?.longitude,
      );
      // Optimistically flip the local status so the checklist button appears.
      await _cache?.updateCachedJobStatus(widget.jobId, 'in_progress');
      if (!mounted) return;
      // Update the in-memory detail so the UI reflects the change immediately.
      if (_detail != null) {
        final updated = JobSummary(
          id: _detail!.summary.id,
          customerName: _detail!.summary.customerName,
          customerPhone: _detail!.summary.customerPhone,
          address: _detail!.summary.address,
          description: _detail!.summary.description,
          notes: _detail!.summary.notes,
          status: 'in_progress',
          scheduledStart: _detail!.summary.scheduledStart,
          scheduledEnd: _detail!.summary.scheduledEnd,
          assignedTechnicianId: _detail!.summary.assignedTechnicianId,
          assignedTechnicianName: _detail!.summary.assignedTechnicianName,
          checklistSchemaId: _detail!.summary.checklistSchemaId,
          latitude: _detail!.summary.latitude,
          longitude: _detail!.summary.longitude,
        );
        setState(() {
          _startingJob = false;
          _detail = JobDetail(
            summary: updated,
            checklistSchema: _detail!.checklistSchema,
            checklistResponse: _detail!.checklistResponse,
          );
        });
      } else {
        setState(() => _startingJob = false);
      }
      AppToast.success(
        context,
        'Job started (offline)',
        description:
            'Saved locally — will sync with your manager when you\'re back online.',
      );
      return;
    }

    final res = await _jobs.startJob(
      widget.jobId,
      latitude: pos.latitude,
      longitude: pos.longitude,
      siteLatitude: dest?.latitude,
      siteLongitude: dest?.longitude,
    );
    if (!mounted) return;
    setState(() => _startingJob = false);
    res.fold(
      (f) {
        if (!mounted) return;
        AppToast.error(context, f.message);
      },
      (d) {
        if (!mounted) return;
        setState(() => _detail = d);
        unawaited(_cache?.cacheJobDetail(d));
        AppToast.success(
          context,
          'Job started',
          description: 'Your manager sees this as In progress.',
        );
      },
    );
  }

  Future<void> _openChecklistToCompleteJob() async {
    final d = _detail;
    if (d == null) return;
    if (d.checklistSchema == null) {
      if (!mounted) return;
      AppToast.warning(
        context,
        'No checklist',
        description:
            'This job has no checklist to fill in. Contact your manager if '
            'that is unexpected.',
      );
      return;
    }
    final ok = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => SizedBox(
        height: MediaQuery.sizeOf(ctx).height * 0.92,
        child: TechnicianChecklistSheet(jobDetail: d),
      ),
    );
    if (ok == true && mounted) await _bootstrap();
  }

  void _showStepsPopup(BuildContext context) {
    final steps = _route?.steps ?? const <TurnByTurnStep>[];
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: AppPallete.scaffoldBg,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) {
        final h = MediaQuery.sizeOf(ctx).height * 0.78;
        return SizedBox(
          height: h,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(8, 8, 4, 4),
                child: Row(
                  children: [
                    Expanded(
                      child: Padding(
                        padding: const EdgeInsets.only(left: 12),
                        child: Text(
                          'Step-by-step',
                          style: GoogleFonts.plusJakartaSans(
                            fontSize: 18,
                            fontWeight: FontWeight.w700,
                            color: AppPallete.cypress,
                          ),
                        ),
                      ),
                    ),
                    IconButton(
                      tooltip: 'Close',
                      icon: const Icon(Icons.close_rounded),
                      color: AppPallete.cypress,
                      onPressed: () => Navigator.of(ctx).pop(),
                    ),
                  ],
                ),
              ),
              Divider(
                height: 1,
                color: AppPallete.fieldpulseGrey.withValues(alpha: 0.6),
              ),
              Expanded(
                child: steps.isEmpty
                    ? SingleChildScrollView(
                        padding: const EdgeInsets.fromLTRB(24, 20, 24, 32),
                        child: Text(
                          _loading
                              ? 'Loading directions…'
                              : _userLocation == null
                                  ? 'Turn on location to load turn-by-step here, or use Open in Maps for voice navigation.'
                                  : 'No step list available yet. Use Open in Maps for full turn-by-turn.',
                          style: GoogleFonts.plusJakartaSans(
                            fontSize: 14,
                            height: 1.45,
                            color: AppPallete.greyColor,
                          ),
                        ),
                      )
                    : ListView.separated(
                        padding: const EdgeInsets.fromLTRB(20, 16, 20, 28),
                        itemCount: steps.length,
                        separatorBuilder: (_, __) => const SizedBox(height: 14),
                        itemBuilder: (c, index) {
                          final step = steps[index];
                          return Row(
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
                                  crossAxisAlignment: CrossAxisAlignment.start,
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
                                        _formatDistance(step.distanceMeters),
                                        style: GoogleFonts.plusJakartaSans(
                                          fontSize: 12,
                                          color: AppPallete.greyColor,
                                        ),
                                      ),
                                    ],
                                  ],
                                ),
                              ),
                            ],
                          );
                        },
                      ),
              ),
            ],
          ),
        );
      },
    );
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
          Positioned(
            top: 0,
            left: 0,
            right: 0,
            child: SafeArea(
              bottom: false,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(8, 0, 8, 0),
                child: Row(
                  children: [
                    Material(
                      color: Colors.white,
                      shape: const CircleBorder(),
                      elevation: 2,
                      child: IconButton(
                        padding: EdgeInsets.zero,
                        constraints: const BoxConstraints(
                          minWidth: 44,
                          minHeight: 44,
                        ),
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
                            vertical: 8,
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
          ),
          if (detail != null)
            DraggableScrollableSheet(
              initialChildSize: 0.36,
              minChildSize: 0.22,
              maxChildSize: 0.92,
              builder: (context, scrollController) {
                final j = detail.summary;
                final fmt = DateFormat.yMMMEd().add_jm();
                final cr = detail.checklistResponse;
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
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            const SizedBox(height: 10),
                            Center(
                              child: Container(
                                width: 40,
                                height: 4,
                                decoration: BoxDecoration(
                                  color: AppPallete.fieldpulseGrey,
                                  borderRadius: BorderRadius.circular(4),
                                ),
                              ),
                            ),
                            const SizedBox(height: 16),
                            Padding(
                              padding:
                                  const EdgeInsets.symmetric(horizontal: 20),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Row(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Expanded(
                                        child: Text(
                                          j.customerName,
                                          style: GoogleFonts.plusJakartaSans(
                                            fontSize: 20,
                                            fontWeight: FontWeight.w700,
                                            color: AppPallete.cypress,
                                          ),
                                        ),
                                      ),
                                      IconButton(
                                        tooltip: 'View steps',
                                        padding: EdgeInsets.zero,
                                        constraints: const BoxConstraints(
                                          minWidth: 40,
                                          minHeight: 40,
                                        ),
                                        icon: const Icon(
                                          Icons.format_list_numbered_rounded,
                                          color: AppPallete.cypress,
                                        ),
                                        onPressed: () =>
                                            _showStepsPopup(context),
                                      ),
                                    ],
                                  ),
                                  const SizedBox(height: 8),
                                  _sheetSectionTitle('Status'),
                                  Text(
                                    _statusLabel(j.status),
                                    style: GoogleFonts.plusJakartaSans(
                                      fontSize: 16,
                                      fontWeight: FontWeight.w600,
                                      color: j.status == 'cancelled'
                                          ? AppPallete.error
                                          : AppPallete.cypress,
                                    ),
                                  ),
                                  const SizedBox(height: 16),
                                  _sheetSectionTitle('Schedule'),
                                  Text(
                                    '${fmt.format(j.scheduledStart.toLocal())} → ${fmt.format(j.scheduledEnd.toLocal())}',
                                    style: GoogleFonts.plusJakartaSans(
                                      fontSize: 15,
                                      height: 1.4,
                                    ),
                                  ),
                                  const SizedBox(height: 16),
                                  _sheetSectionTitle('Address'),
                                  Text(
                                    j.address.isEmpty ? '—' : j.address,
                                    style: GoogleFonts.plusJakartaSans(
                                      fontSize: 15,
                                      height: 1.4,
                                    ),
                                  ),
                                  if (j.customerPhone.isNotEmpty) ...[
                                    const SizedBox(height: 16),
                                    _sheetSectionTitle('Phone'),
                                    Row(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.center,
                                      children: [
                                        Expanded(
                                          child: Text(
                                            j.customerPhone,
                                            style:
                                                GoogleFonts.plusJakartaSans(
                                              fontSize: 15,
                                              height: 1.4,
                                            ),
                                          ),
                                        ),
                                        const SizedBox(width: 8),
                                        OutlinedButton.icon(
                                          onPressed: () =>
                                              _dialCustomer(j.customerPhone),
                                          icon: const Icon(
                                            Icons.phone_rounded,
                                            size: 18,
                                          ),
                                          label: Text(
                                            'Call',
                                            style: GoogleFonts
                                                .plusJakartaSans(
                                              fontWeight: FontWeight.w600,
                                            ),
                                          ),
                                          style: OutlinedButton.styleFrom(
                                            foregroundColor:
                                                AppPallete.cypress,
                                            side: const BorderSide(
                                              color: AppPallete.cypress,
                                            ),
                                          ),
                                        ),
                                      ],
                                    ),
                                  ],
                                  const SizedBox(height: 16),
                                  _sheetSectionTitle('Description'),
                                  Text(
                                    j.description.isEmpty ? '—' : j.description,
                                    style: GoogleFonts.plusJakartaSans(
                                      fontSize: 15,
                                      height: 1.4,
                                    ),
                                  ),
                                  const SizedBox(height: 16),
                                  _sheetSectionTitle('Notes'),
                                  Text(
                                    j.notes.isEmpty ? '—' : j.notes,
                                    style: GoogleFonts.plusJakartaSans(
                                      fontSize: 15,
                                      height: 1.4,
                                    ),
                                  ),
                                  if (j.assignedTechnicianName != null &&
                                      j.assignedTechnicianName!.isNotEmpty) ...[
                                    const SizedBox(height: 16),
                                    _sheetSectionTitle('Assigned to'),
                                    Text(
                                      j.assignedTechnicianName!,
                                      style: GoogleFonts.plusJakartaSans(
                                        fontSize: 15,
                                        height: 1.4,
                                      ),
                                    ),
                                  ],
                                  if (detail.checklistSchema != null) ...[
                                    const SizedBox(height: 16),
                                    _sheetSectionTitle('Checklist schema'),
                                    Text(
                                      '${detail.checklistSchema!.jobType} v${detail.checklistSchema!.version}',
                                      style: GoogleFonts.plusJakartaSans(
                                        fontSize: 15,
                                        height: 1.4,
                                      ),
                                    ),
                                  ],
                                  if (cr != null) ...[
                                    const SizedBox(height: 16),
                                    _sheetSectionTitle('Submitted checklist'),
                                    Text(
                                      'Status: ${cr.status}'
                                      '${cr.submittedAt != null ? ' · ${fmt.format(cr.submittedAt!.toLocal())}' : ''}',
                                      style: GoogleFonts.plusJakartaSans(
                                        fontSize: 13,
                                        color: AppPallete.greyColor,
                                      ),
                                    ),
                                    const SizedBox(height: 10),
                                    Card(
                                      elevation: 0,
                                      color: AppPallete.cloudwhite,
                                      surfaceTintColor: Colors.transparent,
                                      shape: RoundedRectangleBorder(
                                        borderRadius: BorderRadius.circular(12),
                                        side: const BorderSide(
                                          color: AppPallete.fieldpulseGrey,
                                        ),
                                      ),
                                      child: Padding(
                                        padding: const EdgeInsets.all(12),
                                        child: Column(
                                          crossAxisAlignment:
                                              CrossAxisAlignment.stretch,
                                          children: [
                                            if (cr.fieldValues.isEmpty)
                                              Text(
                                                'No field values recorded.',
                                                style: GoogleFonts
                                                    .plusJakartaSans(
                                                  color: AppPallete.greyColor,
                                                ),
                                              )
                                            else
                                              ...cr.fieldValues.entries.map(
                                                (e) => Padding(
                                                  padding: const EdgeInsets.only(
                                                    bottom: 10,
                                                  ),
                                                  child: Column(
                                                    crossAxisAlignment:
                                                        CrossAxisAlignment
                                                            .start,
                                                    children: [
                                                      Text(
                                                        e.key,
                                                        style: GoogleFonts
                                                            .plusJakartaSans(
                                                          fontSize: 11,
                                                          fontWeight:
                                                              FontWeight.w700,
                                                          color: AppPallete
                                                              .greyColor,
                                                        ),
                                                      ),
                                                      const SizedBox(height: 4),
                                                      SelectableText(
                                                        e.value?.toString() ??
                                                            '—',
                                                        style: GoogleFonts
                                                            .plusJakartaSans(
                                                          fontSize: 15,
                                                        ),
                                                      ),
                                                    ],
                                                  ),
                                                ),
                                              ),
                                          ],
                                        ),
                                      ),
                                    ),
                                    if (cr.mediaUploads.isNotEmpty) ...[
                                      const SizedBox(height: 12),
                                      _sheetSectionTitle('Photos & signatures'),
                                      ...cr.mediaUploads.map(_navigationMediaTile),
                                    ],
                                  ],
                                  if (j.status == 'pending' ||
                                      j.status == 'in_progress') ...[
                                    const SizedBox(height: 20),
                                    Row(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Expanded(
                                          child: OutlinedButton(
                                            onPressed: (dest != null ||
                                                    j.address
                                                        .trim()
                                                        .isNotEmpty)
                                                ? _openInSystemMaps
                                                : null,
                                            style: OutlinedButton.styleFrom(
                                              padding:
                                                  const EdgeInsets.symmetric(
                                                vertical: 14,
                                              ),
                                              foregroundColor:
                                                  AppPallete.cypress,
                                              side: const BorderSide(
                                                color: AppPallete.cypress,
                                              ),
                                              shape: RoundedRectangleBorder(
                                                borderRadius:
                                                    BorderRadius.circular(12),
                                              ),
                                            ),
                                            child: Text(
                                              'Open in Maps',
                                              textAlign: TextAlign.center,
                                              style: GoogleFonts
                                                  .plusJakartaSans(
                                                fontWeight: FontWeight.w600,
                                                fontSize: 13,
                                              ),
                                            ),
                                          ),
                                        ),
                                        const SizedBox(width: 12),
                                        Expanded(
                                          child: j.status == 'pending'
                                              ? ElevatedButton(
                                                  style: AppTheme
                                                      .primaryCtaElevated,
                                                  onPressed: _startingJob
                                                      ? null
                                                      : _startJob,
                                                  child: _startingJob
                                                      ? const SizedBox(
                                                          height: 22,
                                                          width: 22,
                                                          child:
                                                              CircularProgressIndicator(
                                                            strokeWidth: 2,
                                                            color:
                                                                Colors.white,
                                                          ),
                                                        )
                                                      : Text(
                                                          'Start job',
                                                          textAlign:
                                                              TextAlign.center,
                                                          style: GoogleFonts
                                                              .plusJakartaSans(
                                                            fontWeight:
                                                                FontWeight
                                                                    .w700,
                                                            fontSize: 13,
                                                          ),
                                                        ),
                                                )
                                              : ElevatedButton(
                                                  style: AppTheme
                                                      .primaryCtaElevated,
                                                  onPressed: () =>
                                                      _openChecklistToCompleteJob(),
                                                  child: Text(
                                                    'Complete job',
                                                    textAlign: TextAlign.center,
                                                    style: GoogleFonts
                                                        .plusJakartaSans(
                                                      fontWeight:
                                                          FontWeight.w700,
                                                      fontSize: 13,
                                                    ),
                                                  ),
                                                ),
                                        ),
                                      ],
                                    ),
                                    if (j.status == 'pending') ...[
                                      const SizedBox(height: 8),
                                      Text(
                                        'Location must be on and you must '
                                        'be within 100 m of the job site '
                                        'pin.',
                                        style: GoogleFonts.plusJakartaSans(
                                          fontSize: 12,
                                          height: 1.35,
                                          color: AppPallete.greyColor,
                                        ),
                                      ),
                                    ],
                                    if (j.status == 'in_progress') ...[
                                      const SizedBox(height: 8),
                                      Text(
                                        'Job in progress — your manager is '
                                        'notified. Finish the checklist to '
                                        'complete.',
                                        style: GoogleFonts.plusJakartaSans(
                                          fontSize: 12,
                                          height: 1.35,
                                          color: AppPallete.greyColor,
                                        ),
                                      ),
                                    ],
                                  ],
                                  const SizedBox(height: 16),
                                  _sheetSectionTitle('Directions'),
                                  if (_route != null &&
                                      _route!.distanceMeters != null &&
                                      _route!.durationSeconds != null)
                                    Text(
                                      '${_formatDistance(_route!.distanceMeters!)} · ${_formatDuration(_route!.durationSeconds!)}',
                                      style: GoogleFonts.plusJakartaSans(
                                        fontSize: 13,
                                        color: AppPallete.greyColor,
                                      ),
                                    ),
                                  if (_routeNote != null) ...[
                                    const SizedBox(height: 8),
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
                            if (j.status != 'pending' &&
                                j.status != 'in_progress') ...[
                              const SizedBox(height: 16),
                              Padding(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 20,
                                ),
                                child: SizedBox(
                                  width: double.infinity,
                                  child: ElevatedButton(
                                    style: AppTheme.primaryCtaElevated,
                                    onPressed: (dest != null ||
                                            j.address.trim().isNotEmpty)
                                        ? _openInSystemMaps
                                        : null,
                                    child: Text(
                                      'Open in Maps',
                                      style: GoogleFonts.plusJakartaSans(
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                            ],
                            const SizedBox(height: 28),
                          ],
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

  static double _haversineMeters(LatLng a, LatLng b) =>
      _haversineKm(a, b) * 1000.0;

  /// Haversine distance in kilometres — fast enough for a once-per-load check.
  static double _haversineKm(LatLng a, LatLng b) {
    const r = 6371.0;
    final dLat = _deg2rad(b.latitude - a.latitude);
    final dLon = _deg2rad(b.longitude - a.longitude);
    final sinLat = sin(dLat / 2);
    final sinLon = sin(dLon / 2);
    final h = sinLat * sinLat +
        cos(_deg2rad(a.latitude)) * cos(_deg2rad(b.latitude)) * sinLon * sinLon;
    return 2 * r * asin(sqrt(h));
  }

  static double _deg2rad(double d) => d * 3.141592653589793 / 180;

  Widget _sheetSectionTitle(String t) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: Text(
        t,
        style: GoogleFonts.plusJakartaSans(
          fontSize: 12,
          fontWeight: FontWeight.w700,
          color: AppPallete.greyColor,
          letterSpacing: 0.5,
        ),
      ),
    );
  }

  static String _statusLabel(String status) {
    switch (status) {
      case 'in_progress':
        return 'In progress';
      case 'completed':
        return 'Completed';
      case 'cancelled':
        return 'Cancelled';
      default:
        return 'Pending';
    }
  }

  Widget _navigationMediaTile(ChecklistMediaRef m) {
    final label =
        m.isSignature ? 'Signature · ${m.fieldKey}' : 'Photo · ${m.fieldKey}';
    return Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: GoogleFonts.plusJakartaSans(
              fontSize: 12,
              fontWeight: FontWeight.w600,
              color: AppPallete.greyColor,
            ),
          ),
          const SizedBox(height: 8),
          if (m.displayUrl.isNotEmpty)
            ClipRRect(
              borderRadius: BorderRadius.circular(12),
              child: AspectRatio(
                aspectRatio: 16 / 10,
                child: Image.network(
                  m.displayUrl,
                  fit: BoxFit.cover,
                  errorBuilder: (_, __, ___) => Container(
                    color: AppPallete.fieldpulseGrey,
                    alignment: Alignment.center,
                    child: Text(
                      'Could not load image',
                      style: GoogleFonts.plusJakartaSans(
                        fontSize: 13,
                        color: AppPallete.greyColor,
                      ),
                    ),
                  ),
                  loadingBuilder: (context, child, progress) {
                    if (progress == null) return child;
                    return Container(
                      color: AppPallete.fieldpulseGrey.withValues(alpha: 0.3),
                      alignment: Alignment.center,
                      child: const CircularProgressIndicator(
                        color: AppPallete.cypress,
                        strokeWidth: 2,
                      ),
                    );
                  },
                ),
              ),
            )
          else
            Text(
              'File not yet available (no URL).',
              style: GoogleFonts.plusJakartaSans(
                fontSize: 13,
                color: AppPallete.greyColor,
              ),
            ),
        ],
      ),
    );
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

/// Navigate using the raw address string — more reliable than coordinates
/// when the job's stored lat/lon is test data or in the wrong region.
Uri _mapsDirectionsUriByAddress(String address) {
  final encoded = Uri.encodeComponent(address);
  if (kIsWeb) {
    return Uri.parse(
      'https://www.google.com/maps/dir/?api=1&destination=$encoded&travelmode=driving',
    );
  }
  switch (defaultTargetPlatform) {
    case TargetPlatform.iOS:
      return Uri.parse('http://maps.apple.com/?daddr=$encoded&dirflg=d');
    default:
      return Uri.parse(
        'https://www.google.com/maps/dir/?api=1&destination=$encoded&travelmode=driving',
      );
  }
}
