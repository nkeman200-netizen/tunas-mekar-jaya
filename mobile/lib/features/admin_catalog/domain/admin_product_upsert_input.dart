import 'package:equatable/equatable.dart';

class AdminProductUpsertInput extends Equatable {
  const AdminProductUpsertInput({
    required this.categoryId,
    required this.name,
    required this.description,
    required this.price,
    required this.stock,
    required this.weightGrams,
    required this.butuhKemasanProtektif,
    required this.isActive,
    this.potSize,
    this.leafCondition,
    this.growingMedium,
    this.careTips,
  });

  final int categoryId;
  final String name;
  final String description;
  final int price;
  final int stock;
  final int weightGrams;
  final String? potSize;
  final String? leafCondition;
  final String? growingMedium;
  final String? careTips;
  final bool butuhKemasanProtektif;
  final bool isActive;

  static String? _nullableTrim(String? raw) {
    final trimmed = raw?.trim();
    if (trimmed == null || trimmed.isEmpty) {
      return null;
    }
    return trimmed;
  }

  Map<String, dynamic> toJson() {
    return {
      'category_id': categoryId,
      'name': name.trim(),
      'description': description.trim(),
      'price': price,
      'stock': stock,
      'weight_grams': weightGrams,
      'pot_size': _nullableTrim(potSize),
      'leaf_condition': _nullableTrim(leafCondition),
      'growing_medium': _nullableTrim(growingMedium),
      'care_tips': _nullableTrim(careTips),
      'butuh_kemasan_protektif': butuhKemasanProtektif,
      'is_active': isActive,
    };
  }

  @override
  List<Object?> get props => [
        categoryId,
        name,
        description,
        price,
        stock,
        weightGrams,
        potSize,
        leafCondition,
        growingMedium,
        careTips,
        butuhKemasanProtektif,
        isActive,
      ];
}
