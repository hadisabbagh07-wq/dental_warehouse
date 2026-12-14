import 'package:dental_warehouse/core/constants/design/k_keys.dart';
import 'package:dental_warehouse/core/constants/server/caching_services.dart';

/// The id of the open server draft on this device (Hive), one per user.
/// The sale itself lives on the server: only this id is kept, so a restart
/// reopens the same draft (CLAUDE.md §5).
final class SaleDraftIdStore {
  new(this._cache);

  final CachingServices _cache;

  int? read(int userId) => _cache.getInt(KKeys.saleDraftOf(userId));

  Future<void> save(int userId, int draftId) =>
      _cache.putInt(KKeys.saleDraftOf(userId), draftId);

  Future<void> clear(int userId) => _cache.remove(KKeys.saleDraftOf(userId));
}
