/// Whether the device has a network. It says nothing about the server: a
/// call can still fail.
abstract interface class ConnectionService {
  Future<bool> isConnected();

  /// The new value on every change.
  Stream<bool> get changes;
}
