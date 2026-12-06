import 'package:tunas_mekar_jaya/features/admin_catalog/domain/admin_category.dart';

class AdminCategoryModel extends AdminCategory {
  const AdminCategoryModel({
    required super.id,
    required super.name,
    required super.slug,
    required super.isActive,
    required super.productCount,
    required super.archivedProductCount,
    super.description,
  });

  factory AdminCategoryModel.fromJson(Map<String, dynamic> json) {
    final id = json['id'];
    final name = json['name'];
    final slug = json['slug'];
    final isActive = json['is_active'];

    if (id is! int || name is! String || slug is! String || isActive is! bool) {
      throw const FormatException('Payload AdminCategory tidak valid.');
    }

    final rawDesc = json['description'];
    if (rawDesc != null && rawDesc is! String) {
      throw const FormatException('Field description AdminCategory tidak valid.');
    }

    final productCount = json['product_count'] ?? 0;
    final archivedCount = json['archived_product_count'] ?? 0;
    if (productCount is! int || archivedCount is! int) {
      throw const FormatException('Field agregasi produk AdminCategory tidak valid.');
    }

    return AdminCategoryModel(
      id: id,
      name: name,
      slug: slug,
      description: rawDesc as String?,
      isActive: isActive,
      productCount: productCount,
      archivedProductCount: archivedCount,
    );
  }
}
