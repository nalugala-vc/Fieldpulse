int jsonInt(dynamic value) {
  if (value == null) {
    throw FormatException('Expected int, got null');
  }
  if (value is int) return value;
  if (value is num) return value.toInt();
  final s = value.toString().trim();
  if (s.isEmpty || s == 'null') {
    throw FormatException('Expected int, got "$s"');
  }
  final parsed = int.tryParse(s);
  if (parsed == null) {
    throw FormatException('Invalid radix-10 number: "$s"');
  }
  return parsed;
}

DateTime jsonDateTime(String? value) {
  if (value == null || value.isEmpty) {
    return DateTime.fromMillisecondsSinceEpoch(0, isUtc: true);
  }
  var s = value.trim();
  // Django/DRF often omits `Z` on UTC ISO strings; Dart would parse those as *local* wall time.
  final hasZone = s.endsWith('Z') ||
      RegExp(r'[+-]\d{2}:\d{2}$').hasMatch(s) ||
      RegExp(r'[+-]\d{4}$').hasMatch(s);
  if (!hasZone && RegExp(r'^\d{4}-\d{2}-\d{2}T\d').hasMatch(s)) {
    s = '${s}Z';
  }
  return DateTime.parse(s);
}
