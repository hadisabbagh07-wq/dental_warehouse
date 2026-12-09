import 'package:dental_warehouse/core/constants/design/k_keys.dart';
import 'package:dental_warehouse/core/constants/server/caching_services.dart';
import 'package:dental_warehouse/core/logic/business/money/currency.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

/// The currency prices are shown in (SYP or USD), remembered on this
/// device in Hive. App-wide, like `ThemeCubit`: every price on screen
/// follows it. SYP by default.
class CurrencyCubit extends Cubit<Currency> {
  new(this._cache) : super(_read(_cache));

  final CachingServices _cache;

  static Currency _read(CachingServices cache) {
    final stored = cache.getString(KKeys.priceCurrency);
    return Currency.values.where((c) => c.name == stored).firstOrNull ??
        Currency.syp;
  }

  Future<void> select(Currency currency) async {
    if (currency == state) return;
    emit(currency);
    await _cache.putString(KKeys.priceCurrency, currency.name);
  }
}
