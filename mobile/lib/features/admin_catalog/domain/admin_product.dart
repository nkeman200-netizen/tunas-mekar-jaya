import 'package:equatable/equatable.dart';
import 'package:tunas_mekar_jaya/features/admin_catalog/domain/admin_product_image.dart';

class AdminProduct extends Equatable {
  const AdminProduct({
    required this.id,
    required this.categoryId,
    required this.name,
    required this.slug,
    required this.description,
    required this.price,
    required this.stock,
    required this.weightGrams,
    required this.butuhKemasanProtektif,
    required this.isActive,
    required this.isArchived,
    required this.images,
    this.categoryName,
    this.potSize,
    this.leafCondition,
    this.growingMedium,
    this.careTips,
  });

  final int id;
  final int categoryId;
  final String? categoryName;
  final String name;
  final String slug;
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
  final bool isArchived;
  final List<AdminProductImage> images;

  bool get isLowStock => !isArchived && stock <= 5;

  String? get primaryImageUrl {
    if (images.isEmpty) {
      return null;
    }
    for (final img in images) {
      if (img.isPrimary) {
        return img.imageUrl;
      }
    }
    return images.first.imageUrl;
  }

  @override
  List<Object?> get props => [
        id,
        categoryId,
        categoryName,
        name,
        slug,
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
        isArchived,
        images,
      ];
}
