import 'dart:convert';

import 'package:dental_warehouse/core/constants/design/k_keys.dart';
import 'package:dental_warehouse/core/constants/server/caching_services.dart';
import 'package:dental_warehouse/core/data/models/app_user_model.dart';
import 'package:dental_warehouse/features/invoices/data/models/sale_draft_model.dart';
import 'package:dental_warehouse/features/invoices/data/models/sale_draft_record_model.dart';

/// The open sale on this device (Hive), one per user (D5): saved on every
/// change, restored after a restart, and cleared only once the server has
/// saved the invoice.
///
/// **Cost prices are never stored**: the record has no field for them.
/// Unreadable data counts as "no draft", never a crash.
final class SaleDraftStore {
  new(this._cache);

  final CachingServices _cache;

  SaleDraftModel? read(UserId user) {
    final raw = _cache.getString(KKeys.saleDraftOf(user.value));
    if (raw == null) return null;
    try {
      return SaleDraftRecordModel.fromJson(
        jsonDecode(raw) as Map<String, Object?>,
      ).toDraft();
      // Anything wrong with stored data means "no draft".
      // ignore: avoid_catches_without_on_clauses
    } catch (_) {
      return null;
    }
  }

  Future<void> save(UserId user, SaleDraftModel draft) => _cache.putString(
    KKeys.saleDraftOf(user.value),
    jsonEncode(SaleDraftRecordModel.fromDraft(draft).toJson()),
  );

  Future<void> clear(UserId user) =>
      _cache.remove(KKeys.saleDraftOf(user.value));
}
