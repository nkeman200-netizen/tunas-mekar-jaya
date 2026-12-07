import 'package:equatable/equatable.dart';
import 'package:tunas_mekar_jaya/features/reviews/domain/reviews_entities.dart';

class StorefrontCategory extends Equatable {
  const StorefrontCategory({
    required this.id,
    required this.name,
    required this.slug,
    required this.description,
    required this.productCount,
  });

  final int id;
  final String name;
  final String slug;
  final String? description;
  final int productCount;

  @override
  List<Object?> get props => [id, name, slug, description, productCount];
}

class StorefrontProductImage extends Equatable {
  const StorefrontProductImage({
    required this.id,
    required this.productId,
    required this.imageUrl,
    required this.isPrimary,
    required this.sortOrder,
  });

  final int id;
  final int productId;
  final String imageUrl;
  final bool isPrimary;
  final int sortOrder;

  @override
  List<Object?> get props => [id, productId, imageUrl, isPrimary, sortOrder];
}

class StorefrontProduct extends Equatable {
  const StorefrontProduct({
    required this.id,
    required this.categoryId,
    required this.categoryName,
    required this.name,
    required this.slug,
    required this.description,
    required this.price,
    required this.stock,
    required this.weightGrams,
    required this.potSize,
    required this.leafCondition,
    required this.growingMedium,
    required this.careTips,
    required this.butuhKemasanProtektif,
    required this.primaryImageUrl,
    required this.images,
    required this.isFavorited,
    this.ratingAvg = 0.0,
    this.reviewCount = 0,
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
  final String? primaryImageUrl;
  final List<StorefrontProductImage> images;
  final bool isFavorited;
  final double ratingAvg;
  final int reviewCount;

  bool get isOutOfStock => stock <= 0;

  StorefrontProduct copyWith({
    bool? isFavorited,
    double? ratingAvg,
    int? reviewCount,
  }) =>
      StorefrontProduct(
        id: id,
        categoryId: categoryId,
        categoryName: categoryName,
        name: name,
        slug: slug,
        description: description,
        price: price,
        stock: stock,
        weightGrams: weightGrams,
        potSize: potSize,
        leafCondition: leafCondition,
        growingMedium: growingMedium,
        careTips: careTips,
        butuhKemasanProtektif: butuhKemasanProtektif,
        primaryImageUrl: primaryImageUrl,
        images: images,
        isFavorited: isFavorited ?? this.isFavorited,
        ratingAvg: ratingAvg ?? this.ratingAvg,
        reviewCount: reviewCount ?? this.reviewCount,
      );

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
        primaryImageUrl,
        images,
        isFavorited,
        ratingAvg,
        reviewCount,
      ];
}

class StorefrontProductDetail extends Equatable {
  const StorefrontProductDetail({
    required this.product,
    required this.favoriteCount,
    required this.relatedProducts,
    this.ratingBreakdown = const {5: 0, 4: 0, 3: 0, 2: 0, 1: 0},
    this.recentReviews = const [],
  });

  final StorefrontProduct product;
  final int favoriteCount;
  final List<StorefrontProduct> relatedProducts;
  final Map<int, int> ratingBreakdown;
  final List<PublicReviewItem> recentReviews;

  StorefrontProductDetail copyWith({
    StorefrontProduct? product,
    int? favoriteCount,
    Map<int, int>? ratingBreakdown,
    List<PublicReviewItem>? recentReviews,
  }) =>
      StorefrontProductDetail(
        product: product ?? this.product,
        favoriteCount: favoriteCount ?? this.favoriteCount,
        relatedProducts: relatedProducts,
        ratingBreakdown: ratingBreakdown ?? this.ratingBreakdown,
        recentReviews: recentReviews ?? this.recentReviews,
      );

  @override
  List<Object?> get props => [
        product,
        favoriteCount,
        relatedProducts,
        ratingBreakdown,
        recentReviews,
      ];
}

class StorefrontHighlights extends Equatable {
  const StorefrontHighlights({
    required this.categories,
    required this.popularProducts,
    required this.latestProducts,
    required this.complementaryProducts,
    required this.popularKeywords,
    required this.growingMediumOptions,
  });

  final List<StorefrontCategory> categories;
  final List<StorefrontProduct> popularProducts;
  final List<StorefrontProduct> latestProducts;
  final List<StorefrontProduct> complementaryProducts;
  final List<String> popularKeywords;
  final List<String> growingMediumOptions;

  @override
  List<Object?> get props => [
        categories,
        popularProducts,
        latestProducts,
        complementaryProducts,
        popularKeywords,
        growingMediumOptions,
      ];
}

class StorefrontPaginatedProducts extends Equatable {
  const StorefrontPaginatedProducts({
    required this.items,
    required this.page,
    required this.perPage,
    required this.total,
    required this.totalPages,
  });

  final List<StorefrontProduct> items;
  final int page;
  final int perPage;
  final int total;
  final int totalPages;

  @override
  List<Object?> get props => [items, page, perPage, total, totalPages];
}

class StorefrontFilterQuery extends Equatable {
  const StorefrontFilterQuery({
    this.search = '',
    this.categoryId,
    this.growingMedium,
    this.minPrice,
    this.maxPrice,
    this.sort = 'latest',
  });

  final String search;
  final int? categoryId;
  final String? growingMedium;
  final int? minPrice;
  final int? maxPrice;
  final String sort;

  bool get hasActiveFilters =>
      categoryId != null ||
      (growingMedium != null && growingMedium!.trim().isNotEmpty) ||
      minPrice != null ||
      maxPrice != null;

  StorefrontFilterQuery copyWith({
    String? search,
    int? categoryId,
    bool clearCategoryId = false,
    String? growingMedium,
    bool clearGrowingMedium = false,
    int? minPrice,
    bool clearMinPrice = false,
    int? maxPrice,
    bool clearMaxPrice = false,
    String? sort,
  }) {
    return StorefrontFilterQuery(
      search: search ?? this.search,
      categoryId: clearCategoryId ? null : (categoryId ?? this.categoryId),
      growingMedium:
          clearGrowingMedium ? null : (growingMedium ?? this.growingMedium),
      minPrice: clearMinPrice ? null : (minPrice ?? this.minPrice),
      maxPrice: clearMaxPrice ? null : (maxPrice ?? this.maxPrice),
      sort: sort ?? this.sort,
    );
  }

  @override
  List<Object?> get props => [
        search,
        categoryId,
        growingMedium,
        minPrice,
        maxPrice,
        sort,
      ];
}
