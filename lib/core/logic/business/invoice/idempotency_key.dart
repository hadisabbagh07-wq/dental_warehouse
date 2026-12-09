import 'dart:math';

/// A random UUID version 4 (RFC 9562), lowercase, for the
/// `Idempotency-Key` header. Generated once per sale draft and kept with
/// it, so every retry of the same save carries the same key and the
/// server creates the invoice at most once. Pass `Random.secure()` in the
/// app; tests pass a seeded [Random].
String newIdempotencyKey(Random random) {
  final bytes = [for (var i = 0; i < 16; i++) random.nextInt(256)];
  bytes[6] = (bytes[6] & 0x0f) | 0x40; // version 4
  bytes[8] = (bytes[8] & 0x3f) | 0x80; // RFC variant
  final hex = [for (final b in bytes) b.toRadixString(16).padLeft(2, '0')];
  return '${hex.sublist(0, 4).join()}-${hex.sublist(4, 6).join()}-'
      '${hex.sublist(6, 8).join()}-${hex.sublist(8, 10).join()}-'
      '${hex.sublist(10).join()}';
}
