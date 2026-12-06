import 'package:tunas_mekar_jaya/features/admin_catalog/domain/admin_product_image.dart';

class AdminProductImageModel extends AdminProductImage {
  const AdminProductImageModel({
    required super.id,
    required super.productId,
    required super.imageUrl,
    required super.isPrimary,
    required super.sortOrder,
  });

  factory AdminProductImageModel.fromJson(Map<String, dynamic> json) {
    final id = json['id'];
    final productId = json['product_id'];
    final imageUrl = json['image_url'];
    final isPrimary = json['is_primary'];
    final sortOrder = json['sort_order'];

    if (id is! int ||
        productId is! int ||
        imageUrl is! String ||
        isPrimary is! bool ||
        sortOrder is! int) {
      throw const FormatException('Payload AdminProductImage tidak valid.');
    }

    return AdminProductImageModel(
      id: id,
      productId: productId,
      imageUrl: imageUrl,
      isPrimary: isPrimary,
      sortOrder: sortOrder,
    );
  }
}
