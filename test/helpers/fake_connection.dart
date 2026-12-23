import 'dart:async';

import 'package:dental_warehouse/core/services/connection/connection_service.dart';

/// A network a test turns on and off.
final class FakeConnection implements ConnectionService {
  final _changes = StreamController<bool>.broadcast();
  bool _connected = true;

  void set({required bool connected}) {
    _connected = connected;
    _changes.add(connected);
  }

  @override
  Future<bool> isConnected() async => _connected;

  @override
  Stream<bool> get changes => _changes.stream;
}
