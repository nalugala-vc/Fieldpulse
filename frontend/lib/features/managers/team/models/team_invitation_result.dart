/// Response from POST /api/invitations/ (manager creates technician account).
class TeamInvitationResult {
  const TeamInvitationResult({
    required this.email,
    required this.tempPassword,
    required this.firstName,
    required this.lastName,
  });

  final String email;

  /// The temporary password the technician should use on first login.
  /// They can change it later via Profile → Change Password.
  final String tempPassword;

  final String firstName;
  final String lastName;

  factory TeamInvitationResult.fromJson(Map<String, dynamic> json) {
    return TeamInvitationResult(
      email: json['email']?.toString() ?? '',
      tempPassword: json['temp_password']?.toString() ?? '123456',
      firstName: json['first_name']?.toString() ?? '',
      lastName: json['last_name']?.toString() ?? '',
    );
  }
}
