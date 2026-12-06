class AdminCatalogFixtures {
  const AdminCatalogFixtures._();

  static Map<String, dynamic> categoryJson({
    int id = 1,
    String name = 'Tanaman Hias Daun',
    String slug = 'tanaman-hias-daun',
    String? description = 'Koleksi tanaman daun tropis',
    bool isActive = true,
    int productCount = 5,
    int archivedProductCount = 1,
  }) {
    return {
      'id': id,
      'name': name,
      'slug': slug,
      'description': description,
      'is_active': isActive,
      'product_count': productCount,
      'archived_product_count': archivedProductCount,
      'created_at': '2026-12-06 10:00:00',
      'updated_at': '2026-12-06 10:00:00',
    };
  }

  static Map<String, dynamic> productImageJson({
    int id = 10,
    int productId = 1,
    String imageUrl = '/uploads/products/a1b2c3d4e5f60718293a4b5c6d7e8f90.jpg',
    bool isPrimary = true,
    int sortOrder = 0,
  }) {
    return {
      'id': id,
      'product_id': productId,
      'image_url': imageUrl,
      'is_primary': isPrimary,
      'sort_order': sortOrder,
      'created_at': '2026-12-06 10:00:00',
    };
  }

  static Map<String, dynamic> productJson({
    int id = 1,
    int categoryId = 1,
    String categoryName = 'Tanaman Hias Daun',
    String name = 'Monstera Deliciosa',
    String slug = 'monstera-deliciosa',
    int price = 145000,
    int stock = 4,
    int weightGrams = 1500,
    bool protective = true,
    bool isActive = true,
    bool isArchived = false,
    List<Map<String, dynamic>>? images,
  }) {
    return {
      'id': id,
      'category_id': categoryId,
      'category': {
        'id': categoryId,
        'name': categoryName,
        'slug': 'tanaman-hias-daun',
      },
      'name': name,
      'slug': slug,
      'description': 'Tanaman hias daun berlubang sehat rimbun.',
      'price': price,
      'stock': stock,
      'weight_grams': weightGrams,
      'pot_size': 'Pot 20 cm',
      'leaf_condition': '5-6 daun segar',
      'growing_medium': 'Sekam bakar & cocopeat',
      'care_tips': 'Siram 2 hari sekali, cahaya tidak langsung.',
      'butuh_kemasan_protektif': protective,
      'is_active': isActive,
      'is_archived': isArchived,
      'images': images ?? [productImageJson(productId: id)],
      'created_at': '2026-12-06 10:00:00',
      'updated_at': '2026-12-06 10:00:00',
      'deleted_at': isArchived ? '2026-12-06 12:00:00' : null,
    };
  }
}
