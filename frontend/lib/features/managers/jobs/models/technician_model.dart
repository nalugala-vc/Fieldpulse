import 'package:fieldpulse/core/utils/json_parse.dart';

class TechnicianModel {
  const TechnicianModel({
    required this.id,
    required this.email,
    required this.firstName,
    required this.lastName,
    required this.phoneNumber,
    required this.roles,
  });

  final int id;
  final String email;
  final String firstName;
  final String lastName;
  final String phoneNumber;
  final List<String> roles;

  String get displayName {
    final n = '$firstName $lastName'.trim();
    return n.isEmpty ? email : n;
  }

  factory TechnicianModel.fromJson(Map<String, dynamic> json) {
    final rolesRaw = json['roles'] as List<dynamic>? ?? [];
    return TechnicianModel(
      id: jsonInt(json['id']),
      email: json['email']?.toString() ?? '',
      firstName: json['first_name']?.toString() ?? '',
      lastName: json['last_name']?.toString() ?? '',
      phoneNumber: json['phone_number']?.toString() ?? '',
      roles: rolesRaw.map((e) => e.toString()).toList(),
    );
  }
}
