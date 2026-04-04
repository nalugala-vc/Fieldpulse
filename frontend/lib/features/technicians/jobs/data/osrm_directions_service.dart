import 'dart:convert';

import 'package:http/http.dart' as http;
import 'package:latlong2/latlong.dart';

const _nominatimHeaders = {
  'User-Agent': 'FieldPulse/1.0 (mobile; job navigation)',
  'Accept-Language': 'en',
};

/// Public OSRM demo server — fine for development; use your own routing stack in production.
class OsrmDirectionsService {
  OsrmDirectionsService({http.Client? client}) : _client = client ?? http.Client();

  final http.Client _client;

  static const _osrmBase = 'https://router.project-osrm.org/route/v1/driving';

  /// Driving route with step-by-step maneuvers and geometry as [LatLng] (lat, lon order).
  Future<OsrmRouteResult?> fetchRoute({
    required LatLng from,
    required LatLng to,
  }) async {
    final coord =
        '${from.longitude},${from.latitude};${to.longitude},${to.latitude}';
    final uri = Uri.parse(
      '$_osrmBase/$coord?overview=full&geometries=geojson&steps=true',
    );
    try {
      final res = await _client
          .get(uri, headers: {'User-Agent': 'FieldPulse/1.0'})
          .timeout(const Duration(seconds: 25));
      if (res.statusCode != 200) return null;
      final body = jsonDecode(res.body);
      if (body is! Map<String, dynamic>) return null;
      final routes = body['routes'] as List<dynamic>?;
      if (routes == null || routes.isEmpty) return null;
      final route = routes.first as Map<String, dynamic>;
      final geometry = route['geometry'];
      final points = _parseGeometry(geometry);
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
    } catch (_) {
      return null;
    }
  }

  List<LatLng> _parseGeometry(dynamic geometry) {
    if (geometry is Map<String, dynamic>) {
      final type = geometry['type']?.toString();
      final coords = geometry['coordinates'];
      if (type == 'LineString' && coords is List) {
        return _coordsToLatLng(coords);
      }
    }
    return const [];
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
    if (lat == null || lon == null) return null;
    return LatLng(lat, lon);
  } catch (_) {
    return null;
  }
}
