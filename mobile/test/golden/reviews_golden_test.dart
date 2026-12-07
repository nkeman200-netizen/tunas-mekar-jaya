import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:tunas_mekar_jaya/core/error/api_result.dart';
import 'package:tunas_mekar_jaya/core/theme/app_theme.dart';
import 'package:tunas_mekar_jaya/features/reviews/domain/review_photo_picker_service.dart';
import 'package:tunas_mekar_jaya/features/reviews/domain/reviews_entities.dart';
import 'package:tunas_mekar_jaya/features/reviews/domain/reviews_repository.dart';
import 'package:tunas_mekar_jaya/features/reviews/presentation/cubit/admin_reviews_cubit.dart';
import 'package:tunas_mekar_jaya/features/reviews/presentation/cubit/product_reviews_cubit.dart';
import 'package:tunas_mekar_jaya/features/reviews/presentation/cubit/write_review_cubit.dart';
import 'package:tunas_mekar_jaya/features/reviews/presentation/pages/admin_reviews_page.dart';
import 'package:tunas_mekar_jaya/features/reviews/presentation/pages/product_reviews_page.dart';
import 'package:tunas_mekar_jaya/features/reviews/presentation/pages/write_review_page.dart';

import '../fixtures/reviews_fixtures.dart';
import '../helpers/golden_test_helper.dart';

class _MockReviewsRepository extends Mock implements ReviewsRepository {}

class _MockReviewPhotoPickerService extends Mock
    implements ReviewPhotoPickerService {}

const _goldenVisibleAdminReview = AdminReviewItem(
  id: 101,
  orderId: 50,
  orderCode: 'TMJ-20261207-0050',
  orderItemId: 501,
  productId: 10,
  productName: 'Monstera Deliciosa Variegata',
  productSlug: 'monstera-deliciosa',
  customer: AdminReviewCustomer(
    id: 7,
    name: 'Sari Rahayu',
    email: 'sari@example.com',
  ),
  rating: 5,
  comment: 'Daun segar rimbun, kemasan protektif sangat rapi dan aman.',
  isHidden: false,
  hiddenReason: null,
  hiddenBy: null,
  hiddenAt: null,
  images: [],
  createdAt: '2026-12-07T08:00:00+00:00',
  updatedAt: '2026-12-07T08:00:00+00:00',
);

const _goldenPublicReview1 = PublicReviewItem(
  id: 101,
  productId: 10,
  reviewerName: 'S**i R****u',
  rating: 5,
  comment: 'Daun segar rimbun, kemasan protektif sangat rapi dan aman.',
  images: [],
  createdAt: '2026-12-07T08:00:00+00:00',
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
  setUpAll(() async {
    await loadAppFontsForGolden();
    registerFallbackValue(AdminReviewVisibilityFilter.all);
    registerFallbackValue(ReviewPhotoOrigin.gallery);
  });

  testWidgets('Golden 402x874 - AdminReviewsPage Owner populated', (tester) async {
    final repo = _MockReviewsRepository();
    when(
      () => repo.getAdminReviews(
        page: 1,
        perPage: 20,
        visibility: AdminReviewVisibilityFilter.all,
        query: null,
      ),
    ).thenAnswer(
      (_) async => const ApiSuccess(
        PaginatedReviewsResult(
          items: [_goldenVisibleAdminReview, ReviewsFixtures.adminReviewHidden],
          page: 1,
          perPage: 20,
          total: 2,
          totalPages: 1,
        ),
      ),
    );

    await _pumpGolden(
      tester,
      BlocProvider(
        create: (_) => AdminReviewsCubit(repository: repo)..loadReviews(),
        child: AdminReviewsPage(
          isOwner: true,
          onBack: () {},
        ),
      ),
    );

    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile('goldens/admin_reviews_owner_loaded.png'),
    );
  });

  testWidgets('Golden 402x874 - WriteReviewPage populated', (tester) async {
    final repo = _MockReviewsRepository();
    final picker = _MockReviewPhotoPickerService();
    final cubit = WriteReviewCubit(
      repository: repo,
      photoPicker: picker,
      orderId: 50,
      orderItemId: 501,
    )
      ..setRating(5)
      ..setComment('Tanaman sangat sehat dan akar kuat, pengiriman cepat!');

    await _pumpGolden(
      tester,
      BlocProvider.value(
        value: cubit,
        child: WriteReviewPage(
          orderId: 50,
          orderItemId: 501,
          itemSummary: ReviewsFixtures.completedOrder().items.first,
          onBack: () {},
        ),
      ),
    );

    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile('goldens/write_review_page_loaded.png'),
    );
  });

  testWidgets('Golden 402x874 - ProductReviewsPage populated', (tester) async {
    final repo = _MockReviewsRepository();
    when(
      () => repo.getProductReviews(
        idOrSlug: 'monstera-deliciosa',
        page: 1,
        perPage: 15,
        rating: null,
        withPhotos: false,
      ),
    ).thenAnswer(
      (_) async => const ApiSuccess(
        PaginatedReviewsResult(
          items: [_goldenPublicReview1, ReviewsFixtures.publicReview2],
          page: 1,
          perPage: 15,
          total: 2,
          totalPages: 1,
        ),
      ),
    );

    await _pumpGolden(
      tester,
      BlocProvider(
        create: (_) => ProductReviewsCubit(
          repository: repo,
          idOrSlug: 'monstera-deliciosa',
        )..loadReviews(),
        child: const ProductReviewsPage(
          productTitle: 'Monstera Deliciosa Variegata',
        ),
      ),
    );

    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile('goldens/product_reviews_page_loaded.png'),
    );
  });
}
