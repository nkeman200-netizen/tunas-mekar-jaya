import 'package:tunas_mekar_jaya/features/reviews/data/reviews_models.dart';
import 'package:tunas_mekar_jaya/features/reviews/domain/reviews_entities.dart';
import 'package:tunas_mekar_jaya/features/storefront/domain/storefront_entities.dart';

int _i(dynamic v, [int fallback = 0]) {
  if (v is int) return v;
  if (v is num) return v.toInt();
  if (v is String) return int.tryParse(v) ?? fallback;
  return fallback;
}

double _d(dynamic v, [double fallback = 0.0]) {
  if (v is double) return v;
  if (v is num) return v.toDouble();
  if (v is String) return double.tryParse(v) ?? fallback;
  return fallback;
}

bool _b(dynamic v, [bool fallback = false]) {
  if (v is bool) return v;
  if (v is int) return v == 1;
  if (v is String) return v == '1' || v.toLowerCase() == 'true';
  return fallback;
}

StorefrontCategory storefrontCategoryFromJson(Map<String, dynamic> j) =>
    StorefrontCategory(
      id: _i(j['id']),
      name: (j['name'] ?? '').toString(),
      slug: (j['slug'] ?? '').toString(),
      description: j['description']?.toString(),
      productCount: _i(j['product_count']),
    );

StorefrontProductImage storefrontImageFromJson(Map<String, dynamic> j) =>
    StorefrontProductImage(
      id: _i(j['id']),
      productId: _i(j['product_id']),
      imageUrl: (j['image_url'] ?? '').toString(),
      isPrimary: _b(j['is_primary']),
      sortOrder: _i(j['sort_order']),
    );

StorefrontProduct storefrontProductFromJson(Map<String, dynamic> j) {
  final rawImages = j['images'];
  final images = rawImages is List
      ? rawImages
          .whereType<Map<String, dynamic>>()
          .map(storefrontImageFromJson)
          .toList(growable: false)
      : const <StorefrontProductImage>[];

  return StorefrontProduct(
    id: _i(j['id']),
    categoryId: _i(j['category_id']),
    categoryName: j['category_name']?.toString(),
    name: (j['name'] ?? '').toString(),
    slug: (j['slug'] ?? '').toString(),
    description: (j['description'] ?? '').toString(),
    price: _i(j['price']),
    stock: _i(j['stock']),
    weightGrams: _i(j['weight_grams'], 100),
    potSize: j['pot_size']?.toString(),
    leafCondition: j['leaf_condition']?.toString(),
    growingMedium: j['growing_medium']?.toString(),
    careTips: j['care_tips']?.toString(),
    butuhKemasanProtektif: _b(j['butuh_kemasan_protektif']),
    primaryImageUrl: j['primary_image_url']?.toString(),
    images: images,
    isFavorited: _b(j['is_favorited']),
    ratingAvg: _d(j['rating_avg']),
    reviewCount: _i(j['review_count']),
  );
}

StorefrontProductDetail storefrontProductDetailFromJson(
  Map<String, dynamic> j,
) {
  final rawRelated = j['related_products'];
  final related = rawRelated is List
      ? rawRelated
          .whereType<Map<String, dynamic>>()
          .map(storefrontProductFromJson)
          .toList(growable: false)
      : const <StorefrontProduct>[];

  final breakdown = <int, int>{5: 0, 4: 0, 3: 0, 2: 0, 1: 0};
  final rawBreakdown = j['rating_breakdown'];
  if (rawBreakdown is Map) {
    rawBreakdown.forEach((k, v) {
      final star = int.tryParse(k.toString());
      if (star != null && star >= 1 && star <= 5) {
        breakdown[star] = _i(v);
      }
    });
  }

  final rawRecent = j['recent_reviews'];
  final recent = rawRecent is List
      ? rawRecent
          .whereType<Map<String, dynamic>>()
          .map(PublicReviewModel.fromJson)
          .toList(growable: false)
      : const <PublicReviewItem>[];

  return StorefrontProductDetail(
    product: storefrontProductFromJson(j),
    favoriteCount: _i(j['favorite_count']),
    relatedProducts: related,
    ratingBreakdown: Map<int, int>.unmodifiable(breakdown),
    recentReviews: recent,
  );
}

StorefrontHighlights storefrontHighlightsFromJson(Map<String, dynamic> j) {
  List<StorefrontProduct> parseProducts(dynamic raw) => raw is List
      ? raw
          .whereType<Map<String, dynamic>>()
          .map(storefrontProductFromJson)
          .toList(growable: false)
      : const [];

  final rawCats = j['categories'];
  final cats = rawCats is List
      ? rawCats
          .whereType<Map<String, dynamic>>()
          .map(storefrontCategoryFromJson)
          .toList(growable: false)
      : const <StorefrontCategory>[];

  List<String> parseStrings(dynamic raw) =>
      raw is List ? raw.map((e) => e.toString()).toList(growable: false) : const [];

  return StorefrontHighlights(
    categories: cats,
    popularProducts: parseProducts(j['popular_products']),
    latestProducts: parseProducts(j['latest_products']),
    complementaryProducts: parseProducts(j['complementary_products']),
    popularKeywords: parseStrings(j['popular_keywords']),
    growingMediumOptions: parseStrings(j['growing_medium_options']),
  );
}
