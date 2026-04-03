import 'package:fieldpulse/features/auth/models/auth_user.dart';
import 'package:injectable/injectable.dart';

/// In-memory profile for the current app session.
///
/// Tokens live in [SecureStorageService] (via [AuthRepository]); this store
/// mirrors the logged-in user for UI (e.g. profile tab). Cleared on logout.
@lazySingleton
class SessionStore {
  AuthUser? currentUser;

  void setUser(AuthUser user) => currentUser = user;

  void clear() => currentUser = null;
}
