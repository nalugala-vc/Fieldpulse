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

  factory AuthUser.fromLoginJson(Map<String, dynamic> json) {
    final user = json['user'] as Map<String, dynamic>? ?? {};
    final roles = (user['roles'] as List<dynamic>?) ?? [];
    return AuthUser(
      id: user['id'] as int,
      email: user['email'] as String,
      firstName: user['first_name'] as String? ?? '',
      lastName: user['last_name'] as String? ?? '',
      roles: roles.map((e) => e.toString()).toList(),
      accessToken: json['access'] as String,
      refreshToken: json['refresh'] as String,
    );
  }
}
