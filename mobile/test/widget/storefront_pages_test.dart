import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:tunas_mekar_jaya/core/error/api_result.dart';
import 'package:tunas_mekar_jaya/core/theme/app_theme.dart';
import 'package:tunas_mekar_jaya/features/storefront/domain/storefront_entities.dart';
import 'package:tunas_mekar_jaya/features/storefront/domain/storefront_repository.dart';
import 'package:tunas_mekar_jaya/features/storefront/presentation/cubit/customer_favorites_cubit.dart';
import 'package:tunas_mekar_jaya/features/storefront/presentation/cubit/storefront_detail_cubit.dart';
import 'package:tunas_mekar_jaya/features/storefront/presentation/pages/customer_favorites_page.dart';
import 'package:tunas_mekar_jaya/features/storefront/presentation/pages/storefront_product_detail_page.dart';

class _MockStorefrontRepository extends Mock implements StorefrontRepository {}

const _prod = StorefrontProduct(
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

void main() {
  late _MockStorefrontRepository repo;

  setUp(() {
    repo = _MockStorefrontRepository();
  });

  testWidgets('Guest tapping Favorite or Add to Cart on Detail triggers onRequireLogin',
      (tester) async {
    when(() => repo.getProductDetail('monstera-deliciosa')).thenAnswer(
      (_) async => const ApiSuccess(
        StorefrontProductDetail(
          product: _prod,
          favoriteCount: 3,
          relatedProducts: [],
        ),
      ),
    );

    var loginPromptCount = 0;
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        home: BlocProvider(
          create: (_) => StorefrontDetailCubit(repo)..loadDetail('monstera-deliciosa'),
          child: StorefrontProductDetailPage(
            idOrSlug: 'monstera-deliciosa',
            isAuthenticatedCustomer: false,
            onRequireLogin: () => loginPromptCount++,
            onOpenProduct: (_) {},
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Monstera Deliciosa'), findsOneWidget);
    await tester.scrollUntilVisible(
      find.text('Siram 2 hari sekali, cahaya teduh.'),
      200,
    );
    expect(find.text('Pot 20 cm'), findsOneWidget);
    expect(find.text('Siram 2 hari sekali, cahaya teduh.'), findsOneWidget);

    await tester.tap(find.byKey(const Key('product_detail_favorite_btn')));
    await tester.tap(find.byKey(const Key('product_detail_add_cart_btn')));
    expect(loginPromptCount, 2);
  });

  testWidgets('CustomerFavoritesPage renders list & removes favorite', (tester) async {
    when(() => repo.listFavorites(page: any(named: 'page'), perPage: any(named: 'perPage')))
        .thenAnswer(
      (_) async => ApiSuccess(
        StorefrontPaginatedProducts(
          items: [_prod.copyWith(isFavorited: true)],
          page: 1,
          perPage: 20,
          total: 1,
          totalPages: 1,
        ),
      ),
    );
    when(() => repo.removeFavorite(10))
        .thenAnswer((_) async => const ApiSuccess(false));

    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        home: Scaffold(
          body: BlocProvider(
            create: (_) => CustomerFavoritesCubit(repo)..loadFavorites(),
            child: CustomerFavoritesPage(
              onOpenProduct: (_) {},
              onExplore: () {},
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Monstera Deliciosa'), findsOneWidget);
    await tester.tap(find.byTooltip('Hapus dari Favorit'));
    await tester.pumpAndSettle();

    verify(() => repo.removeFavorite(10)).called(1);
    expect(find.text('Belum Ada Tanaman Favorit'), findsOneWidget);
  });
}
