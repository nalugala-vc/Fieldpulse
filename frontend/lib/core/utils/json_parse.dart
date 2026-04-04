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
  return DateTime.parse(value);
}
