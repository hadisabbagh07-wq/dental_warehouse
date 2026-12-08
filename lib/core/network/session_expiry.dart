import 'dart:async';

import 'package:riverpod_annotation/riverpod_annotation.dart';

part 'session_expiry.g.dart';

/// Signals that the server rejected the token (HTTP 401) on a normal
/// request. The session controller listens and signs the user out, so the
/// network layer never depends on the auth feature.
final class SessionExpiry {
  final _events = StreamController<void>.broadcast(sync: true);

  Stream<void> get events => _events.stream;

  void notify() => _events.add(null);

  Future<void> dispose() => _events.close();
}

@Riverpod(keepAlive: true)
SessionExpiry sessionExpiry(Ref ref) {
  final expiry = SessionExpiry();
  ref.onDispose(expiry.dispose);
  return expiry;
}
