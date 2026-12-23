import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:dental_warehouse/core/services/connection/connection_service.dart';

/// [ConnectionService] over `connectivity_plus`.
final class DeviceConnection implements ConnectionService {
  final _connectivity = Connectivity();

  @override
  Future<bool> isConnected() async =>
      _connected(await _connectivity.checkConnectivity());

  @override
  Stream<bool> get changes =>
      _connectivity.onConnectivityChanged.map(_connected).distinct();

  static bool _connected(List<ConnectivityResult> results) =>
      results.any((r) => r != ConnectivityResult.none);
}
