import 'package:dental_warehouse/core/data/models/money_pair.dart';
import 'package:dental_warehouse/core/logic/business/pricing/price_groups.dart';
import 'package:json_annotation/json_annotation.dart';
import 'package:meta/meta.dart';

part 'product_prices_model.g.dart';

/// A product's four prices, each a [MoneyPair] from the server.
///
/// **No cost field.** Laravel sends `prices.cost` to admins on
/// `GET /products/{id}`; it is not a field here, so it is never read, shown
/// or cached, for any role (CLAUDE.md section 1).
@immutable
@JsonSerializable(fieldRename: FieldRename.snake)
final class ProductPricesModel {
  const new({
    required this.student,
    required this.doctor,
    required this.pharmacist,
    required this.public,
  });

  factory fromJson(Map<String, Object?> json) =>
      _$ProductPricesModelFromJson(json);

  final MoneyPair student;
  final MoneyPair doctor;
  final MoneyPair pharmacist;
  final MoneyPair public;

  MoneyPair of(PricingTier tier) => switch (tier) {
    PricingTier.student => student,
    PricingTier.doctor => doctor,
    PricingTier.pharmacist => pharmacist,
    PricingTier.public => public,
  };

  Map<String, Object?> toJson() => _$ProductPricesModelToJson(this);

  @override
  bool operator ==(Object other) =>
      other is ProductPricesModel &&
      other.student == student &&
      other.doctor == doctor &&
      other.pharmacist == pharmacist &&
      other.public == public;

  @override
  int get hashCode => Object.hash(student, doctor, pharmacist, public);
}
