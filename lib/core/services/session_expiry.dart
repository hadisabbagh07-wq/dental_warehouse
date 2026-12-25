import 'dart:async';

/// Why the server ended the session.
enum SessionEnd {
  /// HTTP 401: the token is missing, expired or revoked.
  expired,

  /// `403 account_disabled`: the dashboard stopped this account.
  accountDisabled,
}

/// Signals that the server ended the session on a normal request. The
/// session listens and signs the user out, so the network layer never
/// depends on the auth feature.
final class SessionExpiry {
  final _events = StreamController<SessionEnd>.broadcast(sync: true);

  Stream<SessionEnd> get events => _events.stream;

  void notify(SessionEnd why) => _events.add(why);

  Future<void> dispose() => _events.close();
}
