import 'dart:async';
import 'dart:convert';

import 'package:fieldpulse/core/utils/theme/app_pallete.dart';
import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:http/http.dart' as http;
import 'package:latlong2/latlong.dart';

/// OpenStreetMap Nominatim search (no API key). Follow usage policy: identify app via User-Agent.
class AddressLocationPickerSheet extends StatefulWidget {
  const AddressLocationPickerSheet({
    super.key,
    this.initialQuery,
    this.initialLatitude,
    this.initialLongitude,
  });

  final String? initialQuery;
  final double? initialLatitude;
  final double? initialLongitude;

  static Future<AddressPickResult?> show(
    BuildContext context, {
    String? initialQuery,
    double? initialLatitude,
    double? initialLongitude,
  }) {
    return showModalBottomSheet<AddressPickResult>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: AppPallete.scaffoldBg,
      builder: (ctx) => AddressLocationPickerSheet(
        initialQuery: initialQuery,
        initialLatitude: initialLatitude,
        initialLongitude: initialLongitude,
      ),
    );
  }

  @override
  State<AddressLocationPickerSheet> createState() =>
      _AddressLocationPickerSheetState();
}

class AddressPickResult {
  const AddressPickResult({
    required this.displayName,
    required this.latitude,
    required this.longitude,
  });

  final String displayName;
  final double latitude;
  final double longitude;
}

class _NominatimHit {
  _NominatimHit({
    required this.displayName,
    required this.lat,
    required this.lon,
  });

  final String displayName;
  final double lat;
  final double lon;

  static _NominatimHit? fromJson(Map<String, dynamic> j) {
    final name = j['display_name']?.toString();
    final lat = double.tryParse(j['lat']?.toString() ?? '');
    final lon = double.tryParse(j['lon']?.toString() ?? '');
    if (name == null || name.isEmpty || lat == null || lon == null) {
      return null;
    }
    return _NominatimHit(displayName: name, lat: lat, lon: lon);
  }
}

class _AddressLocationPickerSheetState extends State<AddressLocationPickerSheet> {
  static const _nominatimHeaders = {
    'User-Agent': 'FieldPulse/1.0 (mobile)',
    'Accept-Language': 'en',
  };

  final _search = TextEditingController();
  final _focus = FocusNode();
  late final MapController _mapController;

  Timer? _debounce;
  Timer? _reverseDebounce;
  List<_NominatimHit> _results = [];
  bool _loading = false;
  String? _error;

  int _reverseSeq = 0;
  bool _mapReady = false;
  String _pinPreview = '';
  bool _reverseLoading = false;
  int? _selectedResultIndex;

  LatLng get _initialMapCenter {
    final la = widget.initialLatitude;
    final lo = widget.initialLongitude;
    if (la != null && lo != null) {
      return LatLng(la, lo);
    }
    return const LatLng(39.8283, -98.5795);
  }

  double get _initialZoom =>
      widget.initialLatitude != null && widget.initialLongitude != null
          ? 16
          : 4;

  @override
  void initState() {
    super.initState();
    _mapController = MapController();
    if (widget.initialQuery != null && widget.initialQuery!.trim().isNotEmpty) {
      _search.text = widget.initialQuery!.trim();
    }
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _focus.requestFocus();
      if (_search.text.trim().length >= 3) {
        _runSearch(_search.text);
      }
    });
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _reverseDebounce?.cancel();
    _search.dispose();
    _focus.dispose();
    _mapController.dispose();
    super.dispose();
  }

  void _onMapReady() {
    _mapReady = true;
    _reverseGeocode(_mapController.camera.center);
  }

  void _onPositionChanged(MapCamera camera, bool _) {
    if (!_mapReady) return;
    _reverseDebounce?.cancel();
    _reverseDebounce = Timer(const Duration(milliseconds: 550), () {
      if (!mounted) return;
      _reverseGeocode(camera.center);
    });
  }

  Future<void> _reverseGeocode(LatLng center) async {
    final seq = ++_reverseSeq;
    if (mounted) {
      setState(() => _reverseLoading = true);
    }
    try {
      final uri = Uri.https(
        'nominatim.openstreetmap.org',
        '/reverse',
        {
          'lat': '${center.latitude}',
          'lon': '${center.longitude}',
          'format': 'json',
        },
      );
      final res = await http
          .get(uri, headers: _nominatimHeaders)
          .timeout(const Duration(seconds: 20));
      if (!mounted || seq != _reverseSeq) return;
      if (res.statusCode != 200) {
        setState(() {
          _reverseLoading = false;
          _pinPreview = _coordsLabel(center);
        });
        return;
      }
      final j = jsonDecode(res.body);
      String? name;
      if (j is Map<String, dynamic>) {
        name = j['display_name']?.toString();
      }
      setState(() {
        _reverseLoading = false;
        _pinPreview =
            (name != null && name.isNotEmpty) ? name : _coordsLabel(center);
      });
    } catch (_) {
      if (!mounted || seq != _reverseSeq) return;
      setState(() {
        _reverseLoading = false;
        _pinPreview = _coordsLabel(center);
      });
    }
  }

  String _coordsLabel(LatLng c) =>
      '${c.latitude.toStringAsFixed(5)}, ${c.longitude.toStringAsFixed(5)}';

  void _confirmPin() {
    final c = _mapController.camera.center;
    final name = _pinPreview.trim().isNotEmpty
        ? _pinPreview.trim()
        : _coordsLabel(c);
    Navigator.pop(
      context,
      AddressPickResult(
        displayName: name,
        latitude: c.latitude,
        longitude: c.longitude,
      ),
    );
  }

  void _applySearchHit(_NominatimHit h, int index) {
    setState(() {
      _selectedResultIndex = index;
      _pinPreview = h.displayName;
    });
    _mapController.move(LatLng(h.lat, h.lon), 17);
  }

  void _popWithHit(_NominatimHit h) {
    Navigator.pop(
      context,
      AddressPickResult(
        displayName: h.displayName,
        latitude: h.lat,
        longitude: h.lon,
      ),
    );
  }

  Future<void> _runSearch(String q) async {
    final query = q.trim();
    if (query.length < 3) {
      setState(() {
        _results = [];
        _error = null;
        _loading = false;
      });
      return;
    }
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final uri = Uri.https(
        'nominatim.openstreetmap.org',
        '/search',
        {
          'q': query,
          'format': 'json',
          'limit': '10',
          'addressdetails': '1',
        },
      );
      final res = await http
          .get(uri, headers: _nominatimHeaders)
          .timeout(const Duration(seconds: 20));
      if (res.statusCode != 200) {
        setState(() {
          _loading = false;
          _error = 'Search failed (${res.statusCode})';
          _results = [];
        });
        return;
      }
      final list = jsonDecode(res.body) as List<dynamic>;
      final hits = <_NominatimHit>[];
      for (final row in list) {
        if (row is Map<String, dynamic>) {
          final h = _NominatimHit.fromJson(row);
          if (h != null) hits.add(h);
        }
      }
      setState(() {
        _loading = false;
        _results = hits;
        if (hits.isEmpty) _error = 'No places found.';
      });
    } catch (e) {
      setState(() {
        _loading = false;
        _error = e.toString();
        _results = [];
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final bottom = MediaQuery.viewInsetsOf(context).bottom;
    return Padding(
      padding: EdgeInsets.only(bottom: bottom),
      child: DraggableScrollableSheet(
        expand: false,
        initialChildSize: 0.85,
        minChildSize: 0.45,
        maxChildSize: 0.95,
        builder: (context, scrollController) {
          // Map sits outside the scroll view so drags go to flutter_map, not the sheet.
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 12, 8, 8),
                child: Row(
                  children: [
                    Expanded(
                      child: Text(
                        'Choose location',
                        style: GoogleFonts.plusJakartaSans(
                          fontSize: 18,
                          fontWeight: FontWeight.w700,
                          color: AppPallete.cypress,
                        ),
                      ),
                    ),
                    IconButton(
                      onPressed: () => Navigator.pop(context),
                      icon: const Icon(Icons.close, color: AppPallete.cypress),
                    ),
                  ],
                ),
              ),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: TextField(
                  controller: _search,
                  focusNode: _focus,
                  decoration: InputDecoration(
                    labelText: 'Search address or place',
                    hintText: 'Street, city, landmark…',
                    suffixIcon: _loading
                        ? const Padding(
                            padding: EdgeInsets.all(12),
                            child: SizedBox(
                              width: 22,
                              height: 22,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                color: AppPallete.cypress,
                              ),
                            ),
                          )
                        : IconButton(
                            icon: const Icon(Icons.search,
                                color: AppPallete.cypress),
                            onPressed: () => _runSearch(_search.text),
                          ),
                  ),
                  textInputAction: TextInputAction.search,
                  onSubmitted: _runSearch,
                  onChanged: (v) {
                    _debounce?.cancel();
                    _debounce = Timer(const Duration(milliseconds: 500), () {
                      if (!mounted) return;
                      _runSearch(v);
                    });
                  },
                ),
              ),
              if (_error != null)
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
                  child: Text(
                    _error!,
                    style: GoogleFonts.plusJakartaSans(
                      fontSize: 13,
                      color: AppPallete.greyColor,
                    ),
                  ),
                ),
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(
                      'Fine-tune on map',
                      style: GoogleFonts.plusJakartaSans(
                        fontSize: 15,
                        fontWeight: FontWeight.w700,
                        color: AppPallete.cypress,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'Pan and zoom so the pin sits on the exact spot. '
                      'The address below updates from the pin.',
                      style: GoogleFonts.plusJakartaSans(
                        fontSize: 12,
                        height: 1.35,
                        color: AppPallete.greyColor,
                      ),
                    ),
                    const SizedBox(height: 10),
                    ClipRRect(
                      borderRadius: BorderRadius.circular(12),
                      child: SizedBox(
                        height: 200,
                        child: Stack(
                          alignment: Alignment.center,
                          children: [
                            FlutterMap(
                              mapController: _mapController,
                              options: MapOptions(
                                initialCenter: _initialMapCenter,
                                initialZoom: _initialZoom,
                                minZoom: 2,
                                maxZoom: 19,
                                onMapReady: _onMapReady,
                                onPositionChanged: _onPositionChanged,
                                keepAlive: true,
                              ),
                              children: [
                                TileLayer(
                                  urlTemplate:
                                      'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
                                  userAgentPackageName: 'com.fieldwire.fieldwire',
                                ),
                                SimpleAttributionWidget(
                                  alignment: Alignment.bottomRight,
                                  backgroundColor: Colors.white70,
                                  source: Text(
                                    'OpenStreetMap',
                                    style: GoogleFonts.plusJakartaSans(
                                      fontSize: 10,
                                      color: AppPallete.cypress,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                            IgnorePointer(
                              child: Icon(
                                Icons.location_on,
                                size: 44,
                                color: Colors.red.shade700,
                                shadows: const [
                                  Shadow(
                                    blurRadius: 4,
                                    color: Colors.black26,
                                    offset: Offset(0, 2),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(height: 10),
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        if (_reverseLoading)
                          const Padding(
                            padding: EdgeInsets.only(right: 8, top: 2),
                            child: SizedBox(
                              width: 18,
                              height: 18,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                color: AppPallete.cypress,
                              ),
                            ),
                          ),
                        Expanded(
                          child: Text(
                            _pinPreview.isEmpty
                                ? 'Loading address…'
                                : _pinPreview,
                            style: GoogleFonts.plusJakartaSans(
                              fontSize: 13,
                              height: 1.35,
                              color: AppPallete.cypress,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    FilledButton(
                      onPressed: _confirmPin,
                      style: FilledButton.styleFrom(
                        backgroundColor: AppPallete.cypress,
                        foregroundColor: Colors.white,
                        padding: const EdgeInsets.symmetric(vertical: 14),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                      ),
                      child: Text(
                        'Use pin location',
                        style: GoogleFonts.plusJakartaSans(
                          fontWeight: FontWeight.w600,
                          fontSize: 15,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              if (_results.isNotEmpty)
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 8, 16, 4),
                  child: Text(
                    'Search results',
                    style: GoogleFonts.plusJakartaSans(
                      fontSize: 14,
                      fontWeight: FontWeight.w700,
                      color: AppPallete.cypress,
                    ),
                  ),
                ),
              Expanded(
                child: ListView.builder(
                  controller: scrollController,
                  padding: const EdgeInsets.symmetric(vertical: 8),
                  itemCount: _results.length,
                  itemBuilder: (context, i) {
                    final h = _results[i];
                    final selected = _selectedResultIndex == i;
                    return ListTile(
                      tileColor: selected
                          ? AppPallete.cypress.withValues(alpha: 0.06)
                          : null,
                      leading: const Icon(
                        Icons.place_outlined,
                        color: AppPallete.cypress,
                      ),
                      title: Text(
                        h.displayName,
                        maxLines: 3,
                        overflow: TextOverflow.ellipsis,
                        style: GoogleFonts.plusJakartaSans(
                          fontSize: 14,
                          height: 1.3,
                        ),
                      ),
                      trailing: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          IconButton(
                            tooltip: 'Use without adjusting map',
                            icon: const Icon(
                              Icons.check_circle_outline,
                              color: AppPallete.cypress,
                            ),
                            onPressed: () => _popWithHit(h),
                          ),
                        ],
                      ),
                      onTap: () => _applySearchHit(h, i),
                    );
                  },
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}
