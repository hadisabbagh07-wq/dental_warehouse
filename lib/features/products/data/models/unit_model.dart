import 'package:json_annotation/json_annotation.dart';
import 'package:meta/meta.dart';

part 'unit_model.g.dart';

/// A unit of measure (`GET /units`): قطعة, علبة, كرتونة… The dashboard
/// manages the list; an inactive one is not offered for new units.
@immutable
@JsonSerializable(fieldRename: FieldRename.snake)
final class UnitModel {
  const new({required this.id, required this.name, this.isActive = true});

  factory fromJson(Map<String, Object?> json) => _$UnitModelFromJson(json);

  final int id;
  final String name;
  final bool isActive;

  Map<String, Object?> toJson() => _$UnitModelToJson(this);

  @override
  bool operator ==(Object other) =>
      other is UnitModel &&
      other.id == id &&
      other.name == name &&
      other.isActive == isActive;

  @override
  int get hashCode => Object.hash(id, name, isActive);
}
