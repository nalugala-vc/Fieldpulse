import 'dart:async';
import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:fieldpulse/core/network/connectivity_service.dart';

/// Controllable fake for [ConnectivityService].
///
/// Call [goOnline] / [goOffline] to simulate connectivity changes;
/// `onConnectivityChanged` emits the corresponding event automatically.
class FakeConnectivityService implements ConnectivityService {
  FakeConnectivityService({bool initiallyOnline = true})
      : _online = initiallyOnline;

  bool _online;
  final _controller =
      StreamController<List<ConnectivityResult>>.broadcast();

  bool get currentlyOnline => _online;

  void goOnline() {
    _online = true;
    _controller.add([ConnectivityResult.wifi]);
  }

  void goOffline() {
    _online = false;
    _controller.add([ConnectivityResult.none]);
  }

  void dispose() => _controller.close();

  @override
  Future<bool> get hasConnection async => _online;

  @override
  Stream<List<ConnectivityResult>> get onConnectivityChanged =>
      _controller.stream;

  @override
  Future<List<ConnectivityResult>> checkConnectivity() async =>
      _online ? [ConnectivityResult.wifi] : [ConnectivityResult.none];
}
