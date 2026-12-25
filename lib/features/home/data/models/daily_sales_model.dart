import 'package:dental_warehouse/core/data/models/money_pair.dart';
import 'package:json_annotation/json_annotation.dart';
import 'package:meta/meta.dart';

part 'daily_sales_model.g.dart';

/// Whose sales a report covers. The server decides from the role.
@JsonEnum()
enum SalesScope {
  /// Every seller (admin).
  all,

  /// The signed-in seller's own sales (worker).
  own,
  unknown,
}

/// `GET /reports/daily-sales`: one server day. Every figure is the server's
/// own, `total` included: the app never adds the sellers up.
@immutable
@JsonSerializable(fieldRename: FieldRename.snake)
final class DailySalesModel {
  const new({
    required this.date,
    required this.scope,
    required this.total,
    this.sellers = const [],
  });

  factory fromJson(Map<String, Object?> json) =>
      _$DailySalesModelFromJson(json);

  Map<String, Object?> toJson() => _$DailySalesModelToJson(this);

  /// The server's day (`YYYY-MM-DD`), not the device's.
  final DateTime date;

  @JsonKey(unknownEnumValue: SalesScope.unknown)
  final SalesScope scope;
  final SalesTotalModel total;

  /// In the server's order. A worker gets only themselves.
  final List<SellerSalesModel> sellers;
}

/// The day's figures.
@immutable
@JsonSerializable(fieldRename: FieldRename.snake)
final class SalesTotalModel {
  const new({
    required this.invoicesCount,
    required this.unitsSold,
    required this.revenue,
  });

  factory fromJson(Map<String, Object?> json) =>
      _$SalesTotalModelFromJson(json);

  Map<String, Object?> toJson() => _$SalesTotalModelToJson(this);

  final int invoicesCount;
  final int unitsSold;
  final MoneyPair revenue;
}

/// One seller's figures for the day.
@immutable
@JsonSerializable(fieldRename: FieldRename.snake)
final class SellerSalesModel {
  const new({
    required this.sellerId,
    required this.sellerName,
    required this.invoicesCount,
    required this.unitsSold,
    required this.revenue,
  });

  factory fromJson(Map<String, Object?> json) =>
      _$SellerSalesModelFromJson(json);

  Map<String, Object?> toJson() => _$SellerSalesModelToJson(this);

  final int sellerId;
  final String sellerName;
  final int invoicesCount;
  final int unitsSold;
  final MoneyPair revenue;
}
