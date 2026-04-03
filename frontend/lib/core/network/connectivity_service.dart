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

  /// True when any non-[ConnectivityResult.none] interface is available.
  Future<bool> get hasConnection async {
    final results = await checkConnectivity();
    return !results.contains(ConnectivityResult.none);
  }
}
