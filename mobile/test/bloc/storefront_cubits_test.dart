import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:tunas_mekar_jaya/core/error/api_result.dart';
import 'package:tunas_mekar_jaya/features/storefront/domain/storefront_entities.dart';
import 'package:tunas_mekar_jaya/features/storefront/domain/storefront_repository.dart';
import 'package:tunas_mekar_jaya/features/storefront/presentation/cubit/customer_favorites_cubit.dart';
import 'package:tunas_mekar_jaya/features/storefront/presentation/cubit/storefront_detail_cubit.dart';
import 'package:tunas_mekar_jaya/features/storefront/presentation/cubit/storefront_explore_cubit.dart';
import 'package:tunas_mekar_jaya/features/storefront/presentation/cubit/storefront_home_cubit.dart';

class _MockStorefrontRepository extends Mock implements StorefrontRepository {}

const _sampleProduct = StorefrontProduct(
  id: 10,
  categoryId: 1,
  categoryName: 'Tanaman Hias Daun',
  name: 'Monstera Deliciosa',
  slug: 'monstera-deliciosa',
  description: 'Tanaman hias daun tropis eksotis.',
  price: 185000,
  stock: 8,
  weightGrams: 800,
  potSize: 'Pot 20 cm',
  leafCondition: 'Rimbun segar',
  growingMedium: 'Sekam Bakar',
  careTips: 'Siram 2 hari sekali, cahaya teduh.',
  butuhKemasanProtektif: true,
  primaryImageUrl: null,
  images: [],
  isFavorited: false,
);

const _sampleHighlights = StorefrontHighlights(
  categories: [
    StorefrontCategory(
      id: 1,
      name: 'Tanaman Hias Daun',
      slug: 'tanaman-hias-daun',
      description: null,
      productCount: 4,
    ),
  ],
  popularProducts: [_sampleProduct],
  latestProducts: [_sampleProduct],
  complementaryProducts: [],
  popularKeywords: ['Monstera'],
  growingMediumOptions: ['Sekam Bakar'],
);

void main() {
  late _MockStorefrontRepository repo;

  setUpAll(() {
    registerFallbackValue(const StorefrontFilterQuery());
  });

  setUp(() {
    repo = _MockStorefrontRepository();
  });

  test('StorefrontHomeCubit loads highlights', () async {
    when(() => repo.getHighlights())
        .thenAnswer((_) async => const ApiSuccess(_sampleHighlights));
    final cubit = StorefrontHomeCubit(repo);
    await cubit.loadHighlights();
    expect(cubit.state, const StorefrontHomeLoaded(_sampleHighlights));
    await cubit.close();
  });

  test('StorefrontExploreCubit tracks recent searches, sort, & filters', () async {
    when(() => repo.getHighlights())
        .thenAnswer((_) async => const ApiSuccess(_sampleHighlights));
    when(() => repo.listProducts(any(), page: any(named: 'page'), perPage: any(named: 'perPage')))
        .thenAnswer(
      (_) async => const ApiSuccess(
        StorefrontPaginatedProducts(
          items: [_sampleProduct],
          page: 1,
          perPage: 20,
          total: 1,
          totalPages: 1,
        ),
      ),
    );

    final cubit = StorefrontExploreCubit(repo);
    await cubit.initialize();
    expect(cubit.state.products, hasLength(1));

    await cubit.search('Monstera');
    expect(cubit.state.recentSearches, contains('Monstera'));

    await cubit.setSort('price_asc');
    expect(cubit.state.query.sort, 'price_asc');

    await cubit.applyFilters(categoryId: 1, growingMedium: 'Sekam Bakar');
    expect(cubit.state.query.hasActiveFilters, isTrue);
    await cubit.close();
  });

  test('StorefrontDetailCubit toggles favorite & CustomerFavoritesCubit removes item',
      () async {
    when(() => repo.getProductDetail('monstera-deliciosa')).thenAnswer(
      (_) async => const ApiSuccess(
        StorefrontProductDetail(
          product: _sampleProduct,
          favoriteCount: 2,
          relatedProducts: [],
        ),
      ),
    );
    when(() => repo.addFavorite(10))
        .thenAnswer((_) async => const ApiSuccess(true));

    final detailCubit = StorefrontDetailCubit(repo);
    await detailCubit.loadDetail('monstera-deliciosa');
    await detailCubit.toggleFavorite();
    expect(detailCubit.state.detail?.product.isFavorited, isTrue);
    expect(detailCubit.state.detail?.favoriteCount, 3);
    await detailCubit.close();

    when(() => repo.listFavorites(page: any(named: 'page'), perPage: any(named: 'perPage')))
        .thenAnswer(
      (_) async => ApiSuccess(
        StorefrontPaginatedProducts(
          items: [_sampleProduct.copyWith(isFavorited: true)],
          page: 1,
          perPage: 20,
          total: 1,
          totalPages: 1,
        ),
      ),
    );
    when(() => repo.removeFavorite(10))
        .thenAnswer((_) async => const ApiSuccess(false));

    final favCubit = CustomerFavoritesCubit(repo);
    await favCubit.loadFavorites();
    expect(favCubit.state.items, hasLength(1));
    await favCubit.removeFavorite(10);
    expect(favCubit.state.items, isEmpty);
    await favCubit.close();
  });
}
