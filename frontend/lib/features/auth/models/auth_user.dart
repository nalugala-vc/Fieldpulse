import 'package:fieldpulse/core/utils/json_parse.dart';

class AuthUser {
  const AuthUser({
    required this.id,
    required this.email,
    required this.firstName,
    required this.lastName,
    required this.roles,
    required this.accessToken,
    required this.refreshToken,
  });

  final int id;
  final String email;
  final String firstName;
  final String lastName;
  final List<String> roles;
  final String accessToken;
  final String refreshToken;

  bool get isManager => roles.contains('Manager');
  bool get isTechnician => roles.contains('Technician');

  String get displayName {
    final n = '$firstName $lastName'.trim();
    return n.isEmpty ? email : n;
  }

  AuthUser copyWith({
    int? id,
    String? email,
    String? firstName,
    String? lastName,
    List<String>? roles,
    String? accessToken,
    String? refreshToken,
  }) {
    return AuthUser(
      id: id ?? this.id,
      email: email ?? this.email,
      firstName: firstName ?? this.firstName,
      lastName: lastName ?? this.lastName,
      roles: roles ?? this.roles,
      accessToken: accessToken ?? this.accessToken,
      refreshToken: refreshToken ?? this.refreshToken,
    );
  }

  factory AuthUser.fromLoginJson(Map<String, dynamic> json) {
    final user = json['user'] as Map<String, dynamic>? ?? {};
    final roles = (user['roles'] as List<dynamic>?) ?? [];
    return AuthUser(
      id: jsonInt(user['id']),
      email: user['email']?.toString() ?? '',
      firstName: user['first_name']?.toString() ?? '',
      lastName: user['last_name']?.toString() ?? '',
      roles: roles.map((e) => e.toString()).toList(),
      accessToken: json['access'] as String,
      refreshToken: json['refresh'] as String,
    );
  }

  /// Response body from `GET/PATCH /api/users/me/` plus stored tokens.
  factory AuthUser.fromMeJson(
    Map<String, dynamic> json, {
    required String accessToken,
    required String refreshToken,
  }) {
    final roles = (json['roles'] as List<dynamic>?) ?? [];
    return AuthUser(
      id: jsonInt(json['id']),
      email: json['email']?.toString() ?? '',
      firstName: json['first_name']?.toString() ?? '',
      lastName: json['last_name']?.toString() ?? '',
      roles: roles.map((e) => e.toString()).toList(),
      accessToken: accessToken,
      refreshToken: refreshToken,
    );
  }
}
