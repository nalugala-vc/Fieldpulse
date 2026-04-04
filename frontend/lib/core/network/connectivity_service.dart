import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:injectable/injectable.dart';

@lazySingleton
class ConnectivityService {
  ConnectivityService(this._connectivity);

  final Connectivity _connectivity;

  /// Emits whenever the platform reports a connectivity change.
  Stream<List<ConnectivityResult>> get onConnectivityChanged =>
      _connectivity.onConnectivityChanged;

  Future<List<ConnectivityResult>> checkConnectivity() =>
      _connectivity.checkConnectivity();

  /// True when any active interface is reported.
  ///
  /// Uses [List.any] because `connectivity_plus` can return **multiple**
  /// [ConnectivityResult] values (e.g. Wi‑Fi + `none` on some iOS/macOS builds).
  /// Treating “list contains none” as offline was incorrectly blocking requests.
  Future<bool> get hasConnection async {
    try {
      final results = await checkConnectivity();
      if (results.isEmpty) return true;
      return results.any((r) => r != ConnectivityResult.none);
    } catch (_) {
      return true;
    }
  }
}
