/// Response from POST /api/invitations/ (manager creates technician invite).
class TeamInvitationResult {
  const TeamInvitationResult({
    required this.email,
    required this.token,
    required this.expiresAt,
  });

  final String email;
  final String token;
  final DateTime expiresAt;

  factory TeamInvitationResult.fromJson(Map<String, dynamic> json) {
    return TeamInvitationResult(
      email: json['email']?.toString() ?? '',
      token: json['token']?.toString() ?? '',
      expiresAt: DateTime.tryParse(json['expires_at']?.toString() ?? '') ??
          DateTime.fromMillisecondsSinceEpoch(0, isUtc: true),
    );
  }
}
