import 'package:tunas_mekar_jaya/features/admin_catalog/data/admin_product_image_model.dart';
import 'package:tunas_mekar_jaya/features/admin_catalog/domain/admin_product.dart';

class AdminProductModel extends AdminProduct {
  const AdminProductModel({
    required super.id,
    required super.categoryId,
    required super.name,
    required super.slug,
    required super.description,
    required super.price,
    required super.stock,
    required super.weightGrams,
    required super.butuhKemasanProtektif,
    required super.isActive,
    required super.isArchived,
    required super.images,
    super.categoryName,
    super.potSize,
    super.leafCondition,
    super.growingMedium,
    super.careTips,
  });

  factory AdminProductModel.fromJson(Map<String, dynamic> json) {
    final id = json['id'];
    final categoryId = json['category_id'];
    final name = json['name'];
    final slug = json['slug'];
    final description = json['description'];
    final price = json['price'];
    final stock = json['stock'];
    final weightGrams = json['weight_grams'];
    final protective = json['butuh_kemasan_protektif'];
    final isActive = json['is_active'];
    final isArchived = json['is_archived'];
    final rawImages = json['images'];

    if (id is! int ||
        categoryId is! int ||
        name is! String ||
        slug is! String ||
        description is! String ||
        price is! int ||
        stock is! int ||
        weightGrams is! int ||
        protective is! bool ||
        isActive is! bool ||
        isArchived is! bool ||
        rawImages is! List) {
      throw const FormatException('Payload AdminProduct tidak valid.');
    }

    final categoryObj = json['category'];
    String? categoryName;
    if (categoryObj is Map<String, dynamic> && categoryObj['name'] is String) {
      categoryName = categoryObj['name'] as String;
    }

    final images = rawImages.map((item) {
      if (item is! Map<String, dynamic>) {
        throw const FormatException('Elemen images produk bukan objek JSON.');
      }
      return AdminProductImageModel.fromJson(item);
    }).toList(growable: false);

    return AdminProductModel(
      id: id,
      categoryId: categoryId,
      categoryName: categoryName,
      name: name,
      slug: slug,
      description: description,
      price: price,
      stock: stock,
      weightGrams: weightGrams,
      potSize: json['pot_size'] is String ? json['pot_size'] as String : null,
      leafCondition:
          json['leaf_condition'] is String ? json['leaf_condition'] as String : null,
      growingMedium:
          json['growing_medium'] is String ? json['growing_medium'] as String : null,
      careTips: json['care_tips'] is String ? json['care_tips'] as String : null,
      butuhKemasanProtektif: protective,
      isActive: isActive,
      isArchived: isArchived,
      images: images,
    );
  }
}
