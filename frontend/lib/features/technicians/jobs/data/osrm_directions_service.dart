import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:latlong2/latlong.dart';

const _nominatimHeaders = {
  'User-Agent': 'FieldPulse/1.0 (mobile; job navigation)',
  'Accept-Language': 'en',
};

/// Normalizes job/API coordinates. Swaps axes when the latitude field clearly
/// holds a longitude (|lat| > 90 and |lon| ≤ 90), which would otherwise make
/// OSRM return HTTP 400.
LatLng? normalizeJobCoordinates(double? latitude, double? longitude) {
  if (latitude == null || longitude == null) return null;
  if (latitude.isNaN || longitude.isNaN) return null;
  if (latitude.isInfinite || longitude.isInfinite) return null;
  var lat = latitude;
  var lon = longitude;
  if (lat.abs() > 90 && lon.abs() <= 90 && lat.abs() <= 180) {
    lat = longitude;
    lon = latitude;
  }
  if (lat.abs() > 90 || lon.abs() > 180) return null;
  return LatLng(lat, lon);
}

bool _isValidWgs84(LatLng p) {
  final lat = p.latitude;
  final lon = p.longitude;
  if (lat.isNaN || lon.isNaN || lat.isInfinite || lon.isInfinite) {
    return false;
  }
  return lat >= -90 && lat <= 90 && lon >= -180 && lon <= 180;
}

/// Public OSRM demo server — fine for development; use your own routing stack in production.
class OsrmDirectionsService {
  OsrmDirectionsService({http.Client? client}) : _client = client ?? http.Client();

  final http.Client _client;

  /// Demo server — often slow or overloaded; we race a mirror as well.
  static const _osrmBases = [
    'https://router.project-osrm.org/route/v1/driving',
    'https://routing.openstreetmap.de/routed-car/route/v1/driving',
  ];

  static const _osrmHeaders = {
    'User-Agent': 'FieldPulse/1.0 (mobile app; job navigation)',
  };

  static const _perAttemptTimeout = Duration(seconds: 22);
  static const _overallTimeout = Duration(seconds: 40);

  static Uri _osrmUri(String base, String coordSegment) {
    final baseUri = Uri.parse(base);
    final path = '${baseUri.path}/$coordSegment';
    return baseUri.replace(
      path: path,
      queryParameters: const {
        'overview': 'full',
        'geometries': 'geojson',
        'steps': 'true',
      },
    );
  }

  /// Driving route with step-by-step maneuvers and geometry as [LatLng] (lat, lon order).
  ///
  /// [onFailureCode] is called (before returning null) with the OSRM error
  /// code string (e.g. `'NoRoute'`, `'NoSegment'`) when all servers agree on
  /// the reason.  Useful for showing specific UI notes.
  Future<OsrmRouteResult?> fetchRoute({
    required LatLng from,
    required LatLng to,
    void Function(String code)? onFailureCode,
  }) async {
    if (!_isValidWgs84(from) || !_isValidWgs84(to)) {
      if (kDebugMode) {
        debugPrint(
          'OsrmDirectionsService: invalid WGS84 coordinates '
          'from=(${from.latitude},${from.longitude}) '
          'to=(${to.latitude},${to.longitude})',
        );
      }
      return null;
    }

    final coordSegment =
        '${from.longitude.toStringAsFixed(6)},${from.latitude.toStringAsFixed(6)};'
        '${to.longitude.toStringAsFixed(6)},${to.latitude.toStringAsFixed(6)}';

    final completer = Completer<OsrmRouteResult?>();
    var pending = _osrmBases.length;
    // Track failure codes; if every attempt gives the same code, surface it.
    final failureCodes = <String>[];

    void finishAttempt(OsrmRouteResult? r, {String? failureCode}) {
      if (completer.isCompleted) return;
      if (r != null) {
        completer.complete(r);
        return;
      }
      if (failureCode != null) failureCodes.add(failureCode);
      pending--;
      if (pending == 0) {
        if (onFailureCode != null && failureCodes.isNotEmpty) {
          // Surface the most common code; prefer NoRoute over generic errors.
          final code = failureCodes.contains('NoRoute')
              ? 'NoRoute'
              : failureCodes.first;
          onFailureCode(code);
        }
        completer.complete(null);
      }
    }

    for (final base in _osrmBases) {
      final uri = _osrmUri(base, coordSegment);
      unawaited(
        _fetchRouteSingle(uri).then((r) => finishAttempt(r)).catchError(
          (Object e) {
            final code = e is _OsrmCodeException ? e.code : null;
            if (kDebugMode && e is! _OsrmCodeException) {
              debugPrint('OsrmDirectionsService: $uri failed: $e');
            }
            finishAttempt(null, failureCode: code);
          },
        ),
      );
    }

    try {
      return await completer.future.timeout(_overallTimeout);
    } on TimeoutException {
      if (kDebugMode) {
        debugPrint('OsrmDirectionsService: all OSRM attempts timed out');
      }
      return null;
    }
  }

  Future<OsrmRouteResult?> _fetchRouteSingle(Uri uri) async {
    final res = await _client
        .get(uri, headers: _osrmHeaders)
        .timeout(_perAttemptTimeout);

    // Parse body regardless of status — OSRM often returns 400 + JSON code.
    Map<String, dynamic>? decoded;
    try {
      final raw = jsonDecode(res.body);
      if (raw is Map<String, dynamic>) decoded = raw;
    } catch (_) {}

    if (res.statusCode != 200) {
      final code = decoded?['code']?.toString();
      if (code != null) {
        if (kDebugMode) {
          debugPrint(
            'OsrmDirectionsService: HTTP ${res.statusCode} ${uri.host} '
            'code=$code ${decoded?['message'] ?? ''}',
          );
        }
        throw _OsrmCodeException(code);
      }
      if (kDebugMode) {
        final snippet = res.body.length > 240
            ? '${res.body.substring(0, 240)}…'
            : res.body;
        debugPrint(
          'OsrmDirectionsService: HTTP ${res.statusCode} for ${uri.host} '
          '$snippet',
        );
      }
      return null;
    }

    if (decoded == null) return null;

    final code = decoded['code']?.toString();
    if (code != null && code != 'Ok') {
      if (kDebugMode) {
        debugPrint(
          'OsrmDirectionsService: ${uri.host} code=$code '
          '${decoded['message'] ?? ''}',
        );
      }
      throw _OsrmCodeException(code);
    }

    final routes = decoded['routes'] as List<dynamic>?;
    if (routes == null || routes.isEmpty) return null;
    final route = routes.first;
    if (route is! Map<String, dynamic>) return null;

    final points = _routePolylinePoints(route);
    if (points.isEmpty) return null;

    final legs = route['legs'] as List<dynamic>?;
    final steps = <TurnByTurnStep>[];
    if (legs != null) {
      for (final leg in legs) {
        if (leg is! Map<String, dynamic>) continue;
        final stepList = leg['steps'] as List<dynamic>?;
        if (stepList == null) continue;
        for (final s in stepList) {
          if (s is! Map<String, dynamic>) continue;
          final dist = (s['distance'] as num?)?.toDouble() ?? 0;
          final dur = (s['duration'] as num?)?.toInt() ?? 0;
          final text = _instructionForStep(s);
          steps.add(TurnByTurnStep(
            instruction: text,
            distanceMeters: dist,
            durationSeconds: dur,
          ));
        }
      }
    }

    final dist = (route['distance'] as num?)?.toDouble();
    final dur = (route['duration'] as num?)?.toDouble();

    return OsrmRouteResult(
      points: points,
      steps: steps,
      distanceMeters: dist,
      durationSeconds: dur,
    );
  }

  /// Prefer full-route geometry; fall back to merging per-step GeoJSON or encoded polyline.
  List<LatLng> _routePolylinePoints(Map<String, dynamic> route) {
    final fromTop = _parseGeometry(route['geometry']);
    if (fromTop.isNotEmpty) return fromTop;
    return _mergeStepGeometries(route['legs'] as List<dynamic>?);
  }

  List<LatLng> _mergeStepGeometries(List<dynamic>? legs) {
    final out = <LatLng>[];
    if (legs == null) return out;
    for (final leg in legs) {
      if (leg is! Map<String, dynamic>) continue;
      final stepList = leg['steps'] as List<dynamic>?;
      if (stepList == null) continue;
      for (final s in stepList) {
        if (s is! Map<String, dynamic>) continue;
        final pts = _parseGeometry(s['geometry']);
        if (pts.isEmpty) continue;
        if (out.isNotEmpty && pts.first == out.last) {
          out.addAll(pts.skip(1));
        } else {
          out.addAll(pts);
        }
      }
    }
    return out;
  }

  List<LatLng> _parseGeometry(dynamic geometry) {
    if (geometry is String && geometry.isNotEmpty) {
      return _decodePolyline(geometry);
    }
    if (geometry is Map<String, dynamic>) {
      final type = geometry['type']?.toString();
      final coords = geometry['coordinates'];
      if (type == 'LineString' && coords is List) {
        return _coordsToLatLng(coords);
      }
    }
    return const [];
  }

  /// Google-encoded polyline (precision 5), as returned by OSRM with `geometries=polyline`.
  List<LatLng> _decodePolyline(String encoded) {
    final points = <LatLng>[];
    var index = 0;
    var lat = 0;
    var lng = 0;
    final len = encoded.length;
    while (index < len) {
      var b = 0;
      var shift = 0;
      var result = 0;
      do {
        b = encoded.codeUnitAt(index++) - 63;
        result |= (b & 0x1f) << shift;
        shift += 5;
      } while (b >= 0x20);
      final dlat = (result & 1) != 0 ? ~(result >> 1) : (result >> 1);
      lat += dlat;

      shift = 0;
      result = 0;
      do {
        b = encoded.codeUnitAt(index++) - 63;
        result |= (b & 0x1f) << shift;
        shift += 5;
      } while (b >= 0x20);
      final dlng = (result & 1) != 0 ? ~(result >> 1) : (result >> 1);
      lng += dlng;

      points.add(LatLng(lat / 1e5, lng / 1e5));
    }
    return points;
  }

  List<LatLng> _coordsToLatLng(List<dynamic> coords) {
    final out = <LatLng>[];
    for (final c in coords) {
      if (c is List && c.length >= 2) {
        final lon = (c[0] as num).toDouble();
        final lat = (c[1] as num).toDouble();
        out.add(LatLng(lat, lon));
      }
    }
    return out;
  }
}

class TurnByTurnStep {
  const TurnByTurnStep({
    required this.instruction,
    required this.distanceMeters,
    required this.durationSeconds,
  });

  final String instruction;
  final double distanceMeters;
  final int durationSeconds;
}

class OsrmRouteResult {
  const OsrmRouteResult({
    required this.points,
    required this.steps,
    this.distanceMeters,
    this.durationSeconds,
  });

  final List<LatLng> points;
  final List<TurnByTurnStep> steps;
  final double? distanceMeters;
  final double? durationSeconds;
}

class _OsrmCodeException implements Exception {
  const _OsrmCodeException(this.code);
  final String code;
}

String _instructionForStep(Map<String, dynamic> step) {
  final name = step['name']?.toString().trim() ?? '';
  final maneuver = step['maneuver'];
  if (maneuver is! Map<String, dynamic>) {
    return name.isNotEmpty ? 'Continue on $name' : 'Continue';
  }
  final type = maneuver['type']?.toString() ?? '';
  final modifier = maneuver['modifier']?.toString();

  String modPhrase(String? m) {
    switch (m) {
      case 'uturn':
        return 'Make a U-turn';
      case 'sharp right':
        return 'Turn sharp right';
      case 'right':
        return 'Turn right';
      case 'slight right':
        return 'Bear right';
      case 'sharp left':
        return 'Turn sharp left';
      case 'left':
        return 'Turn left';
      case 'slight left':
        return 'Bear left';
      case 'straight':
        return 'Go straight';
      default:
        return '';
    }
  }

  switch (type) {
    case 'depart':
      return name.isNotEmpty ? 'Head toward $name' : 'Start driving';
    case 'arrive':
      return 'Arrive at destination';
    case 'roundabout':
    case 'rotary':
      final exit = maneuver['exit']?.toString();
      if (exit != null) {
        return 'Enter the roundabout, take exit $exit'
            '${name.isNotEmpty ? ' toward $name' : ''}';
      }
      return name.isNotEmpty ? 'Enter roundabout toward $name' : 'Enter roundabout';
    case 'roundabout turn':
      return modPhrase(modifier).isNotEmpty
          ? '${modPhrase(modifier)} at the roundabout'
          : 'At the roundabout, continue';
    case 'end of road':
      final m = modPhrase(modifier);
      if (m.isNotEmpty && name.isNotEmpty) return '$m onto $name';
      if (m.isNotEmpty) return m;
      break;
    case 'turn':
    case 'fork':
    case 'merge':
    case 'on ramp':
    case 'off ramp':
    case 'continue':
      final m = modPhrase(modifier);
      if (m.isNotEmpty && name.isNotEmpty) return '$m onto $name';
      if (m.isNotEmpty) return m;
      if (name.isNotEmpty) return 'Continue onto $name';
      return 'Continue';
    case 'new name':
      return name.isNotEmpty ? 'Continue on $name' : 'Continue';
    default:
      break;
  }
  return name.isNotEmpty ? 'Continue on $name' : 'Continue';
}

/// Forward geocode a postal address via Nominatim (no API key).
Future<LatLng?> geocodeJobAddress(String address) async {
  final q = address.trim();
  if (q.isEmpty) return null;
  try {
    final uri = Uri.https(
      'nominatim.openstreetmap.org',
      '/search',
      {'q': q, 'format': 'json', 'limit': '1'},
    );
    final res = await http
        .get(uri, headers: _nominatimHeaders)
        .timeout(const Duration(seconds: 20));
    if (res.statusCode != 200) return null;
    final list = jsonDecode(res.body) as List<dynamic>?;
    if (list == null || list.isEmpty) return null;
    final row = list.first;
    if (row is! Map<String, dynamic>) return null;
    final lat = double.tryParse(row['lat']?.toString() ?? '');
    final lon = double.tryParse(row['lon']?.toString() ?? '');
    return normalizeJobCoordinates(lat, lon);
  } catch (_) {
    return null;
  }
}
