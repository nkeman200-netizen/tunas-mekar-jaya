import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:tunas_mekar_jaya/core/error/api_result.dart';
import 'package:tunas_mekar_jaya/core/theme/app_theme.dart';
import 'package:tunas_mekar_jaya/features/storefront/domain/storefront_entities.dart';
import 'package:tunas_mekar_jaya/features/storefront/domain/storefront_repository.dart';
import 'package:tunas_mekar_jaya/features/storefront/presentation/cubit/storefront_detail_cubit.dart';
import 'package:tunas_mekar_jaya/features/storefront/presentation/cubit/storefront_explore_cubit.dart';
import 'package:tunas_mekar_jaya/features/storefront/presentation/cubit/storefront_home_cubit.dart';
import 'package:tunas_mekar_jaya/features/storefront/presentation/pages/storefront_explore_page.dart';
import 'package:tunas_mekar_jaya/features/storefront/presentation/pages/storefront_home_page.dart';
import 'package:tunas_mekar_jaya/features/storefront/presentation/pages/storefront_product_detail_page.dart';

import '../helpers/golden_test_helper.dart';

class _MockStorefrontRepository extends Mock implements StorefrontRepository {}

const _p1 = StorefrontProduct(
  id: 10,
  categoryId: 1,
  categoryName: 'Tanaman Hias Daun',
  name: 'Monstera Deliciosa Variegata',
  slug: 'monstera-deliciosa',
  description: 'Tanaman hias daun tropis berdaun sobek eksotis dan sehat.',
  price: 185000,
  stock: 8,
  weightGrams: 800,
  potSize: 'Pot 20 cm',
  leafCondition: 'Rimbun 6 daun sehat',
  growingMedium: 'Sekam Bakar',
  careTips: 'Siram 2 hari sekali, tempatkan di cahaya tidak langsung.',
  butuhKemasanProtektif: true,
  primaryImageUrl: null,
  images: [],
  isFavorited: true,
);

const _p2 = StorefrontProduct(
  id: 11,
  categoryId: 1,
  categoryName: 'Tanaman Hias Daun',
  name: 'Aglaonema Red Anjamani',
  slug: 'aglaonema-red',
  description: 'Daun merah merona cocok untuk teras dan indoor.',
  price: 95000,
  stock: 14,
  weightGrams: 500,
  potSize: 'Pot 15 cm',
  leafCondition: 'Daun cerah',
  growingMedium: 'Cocopeat',
  careTips: 'Hindari sinar matahari langsung siang hari.',
  butuhKemasanProtektif: true,
  primaryImageUrl: null,
  images: [],
  isFavorited: false,
);

const _p3 = StorefrontProduct(
  id: 12,
  categoryId: 2,
  categoryName: 'Pupuk & Media',
  name: 'Pupuk Organik Cair 500ml',
  slug: 'pupuk-organik-cair',
  description: 'Nutrisi lengkap untuk pertumbuhan daun dan akar.',
  price: 35000,
  stock: 30,
  weightGrams: 600,
  potSize: null,
  leafCondition: null,
  growingMedium: null,
  careTips: null,
  butuhKemasanProtektif: false,
  primaryImageUrl: null,
  images: [],
  isFavorited: false,
);

const _highlights = StorefrontHighlights(
  categories: [
    StorefrontCategory(id: 1, name: 'Tanaman Hias Daun', slug: 'tanaman-hias', description: null, productCount: 12),
    StorefrontCategory(id: 2, name: 'Pupuk & Media', slug: 'pupuk-media', description: null, productCount: 6),
    StorefrontCategory(id: 3, name: 'Pot & Alat', slug: 'pot-alat', description: null, productCount: 5),
  ],
  popularProducts: [_p1, _p2],
  latestProducts: [_p1, _p2],
  complementaryProducts: [_p3],
  popularKeywords: ['Monstera', 'Aglaonema', 'Pupuk'],
  growingMediumOptions: ['Sekam Bakar', 'Cocopeat'],
);

Future<void> _pumpGolden(WidgetTester tester, Widget home) async {
  configureGoldenViewport(tester);
  await tester.pumpWidget(
    MaterialApp(
      debugShowCheckedModeBanner: false,
      theme: AppTheme.light,
      home: home,
    ),
  );
  await tester.pumpAndSettle();
}

void main() {
  late _MockStorefrontRepository repo;

  setUpAll(() async {
    registerFallbackValue(const StorefrontFilterQuery());
    await loadAppFontsForGolden();
  });

  setUp(() {
    repo = _MockStorefrontRepository();
  });

  group('E2-S3b Storefront Golden Tests (402x874 Light Mode — DESIGN.md)', () {
    testWidgets('golden: 01 StorefrontHomePage loaded', (tester) async {
      when(() => repo.getHighlights())
          .thenAnswer((_) async => const ApiSuccess(_highlights));

      await _pumpGolden(
        tester,
        Scaffold(
          appBar: AppBar(title: const Text('Tunas Mekar Jaya')),
          body: BlocProvider(
            create: (_) => StorefrontHomeCubit(repo)..loadHighlights(),
            child: StorefrontHomePage(
              greetingName: 'Nabila',
              onOpenExplore: () {},
              onSelectCategory: (_) {},
              onOpenProduct: (_) {},
            ),
          ),
        ),
      );

      await expectLater(
        find.byType(Scaffold),
        matchesGoldenFile('goldens/storefront_home_loaded.png'),
      );
    });

    testWidgets('golden: 02 StorefrontExplorePage loaded', (tester) async {
      when(() => repo.getHighlights())
          .thenAnswer((_) async => const ApiSuccess(_highlights));
      when(() => repo.listProducts(any(), page: any(named: 'page'), perPage: any(named: 'perPage')))
          .thenAnswer(
        (_) async => const ApiSuccess(
          StorefrontPaginatedProducts(
            items: [_p1, _p2, _p3],
            page: 1,
            perPage: 20,
            total: 3,
            totalPages: 1,
          ),
        ),
      );

      await _pumpGolden(
        tester,
        BlocProvider(
          create: (_) => StorefrontExploreCubit(repo)..initialize(),
          child: StorefrontExplorePage(onOpenProduct: (_) {}),
        ),
      );

      await expectLater(
        find.byType(StorefrontExplorePage),
        matchesGoldenFile('goldens/storefront_explore_loaded.png'),
      );
    });

    testWidgets('golden: 03 StorefrontProductDetailPage loaded', (tester) async {
      when(() => repo.getProductDetail('monstera-deliciosa')).thenAnswer(
        (_) async => const ApiSuccess(
          StorefrontProductDetail(
            product: _p1,
            favoriteCount: 7,
            relatedProducts: [_p2, _p3],
          ),
        ),
      );

      await _pumpGolden(
        tester,
        BlocProvider(
          create: (_) =>
              StorefrontDetailCubit(repo)..loadDetail('monstera-deliciosa'),
          child: StorefrontProductDetailPage(
            idOrSlug: 'monstera-deliciosa',
            isAuthenticatedCustomer: true,
            onRequireLogin: () {},
            onOpenProduct: (_) {},
          ),
        ),
      );

      await expectLater(
        find.byType(StorefrontProductDetailPage),
        matchesGoldenFile('goldens/storefront_product_detail_loaded.png'),
      );
    });
  });
}
