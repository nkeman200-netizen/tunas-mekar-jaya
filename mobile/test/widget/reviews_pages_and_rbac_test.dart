import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:tunas_mekar_jaya/core/error/api_result.dart';
import 'package:tunas_mekar_jaya/core/theme/app_theme.dart';
import 'package:tunas_mekar_jaya/features/cart_checkout/domain/cart_checkout_entities.dart';
import 'package:tunas_mekar_jaya/features/orders/domain/orders_repository.dart';
import 'package:tunas_mekar_jaya/features/orders/presentation/cubit/customer_order_detail_cubit.dart';
import 'package:tunas_mekar_jaya/features/orders/presentation/pages/customer_order_detail_page.dart';
import 'package:tunas_mekar_jaya/features/reviews/domain/review_photo_picker_service.dart';
import 'package:tunas_mekar_jaya/features/reviews/domain/reviews_entities.dart';
import 'package:tunas_mekar_jaya/features/reviews/domain/reviews_repository.dart';
import 'package:tunas_mekar_jaya/features/reviews/presentation/cubit/admin_reviews_cubit.dart';
import 'package:tunas_mekar_jaya/features/reviews/presentation/cubit/product_reviews_cubit.dart';
import 'package:tunas_mekar_jaya/features/reviews/presentation/cubit/write_review_cubit.dart';
import 'package:tunas_mekar_jaya/features/reviews/presentation/pages/admin_reviews_page.dart';
import 'package:tunas_mekar_jaya/features/reviews/presentation/pages/product_reviews_page.dart';
import 'package:tunas_mekar_jaya/features/reviews/presentation/pages/write_review_page.dart';
import 'package:tunas_mekar_jaya/features/storefront/presentation/widgets/storefront_product_card.dart';
import 'package:tunas_mekar_jaya/features/storefront/presentation/widgets/storefront_product_detail_content.dart';

import '../fixtures/reviews_fixtures.dart';
import '../helpers/golden_test_helper.dart';

class _MockReviewsRepository extends Mock implements ReviewsRepository {}

class _MockReviewPhotoPickerService extends Mock
    implements ReviewPhotoPickerService {}

class _MockOrdersRepository extends Mock implements OrdersRepository {}

Future<void> _pumpViewport(WidgetTester tester, Widget child) async {
  await tester.binding.setSurfaceSize(const Size(402, 874));
  addTearDown(() => tester.binding.setSurfaceSize(null));
  await tester.pumpWidget(
    MaterialApp(
      theme: AppTheme.light,
      home: child,
    ),
  );
  await tester.pumpAndSettle();
}

void main() {
  setUpAll(() async {
    registerFallbackValue(ReviewPhotoOrigin.gallery);
    registerFallbackValue(AdminReviewVisibilityFilter.all);
    await loadAppFontsForGolden();
  });

  group('Storefront Rating Enrichment & ProductReviewsPage', () {
    testWidgets('StorefrontProductCard menampilkan rating tanpa overflow pada grid 402x874', (tester) async {
      await _pumpViewport(
        tester,
        Scaffold(
          body: GridView.count(
            crossAxisCount: 2,
            childAspectRatio: 0.76,
            padding: const EdgeInsets.all(16),
            crossAxisSpacing: 12,
            mainAxisSpacing: 12,
            children: [
              StorefrontProductCard(
                product: ReviewsFixtures.ratedProduct,
                onTap: () {},
              ),
              StorefrontProductCard(
                product: ReviewsFixtures.ratedProduct.copyWith(isFavorited: false),
                onTap: () {},
              ),
            ],
          ),
        ),
      );

      expect(tester.takeException(), isNull);
      expect(find.textContaining('4.9'), findsNWidgets(2));
    });

    testWidgets('StorefrontProductDetailContent menampilkan ringkasan rating, sebaran, ulasan terbaru, dan Lihat Semua Ulasan', (tester) async {
      var tappedAllReviews = false;
      await _pumpViewport(
        tester,
        Scaffold(
          body: StorefrontProductDetailContent(
            detail: ReviewsFixtures.ratedProductDetail,
            onOpenProduct: (_) {},
            onViewAllReviews: () => tappedAllReviews = true,
          ),
        ),
      );

      expect(find.textContaining('4.9'), findsAtLeastNWidgets(1));
      expect(find.textContaining('12 ulasan'), findsAtLeastNWidgets(1));

      await tester.scrollUntilVisible(find.text('Ulasan Pembeli'), 200);
      expect(find.text('Ulasan Pembeli'), findsOneWidget);

      await tester.scrollUntilVisible(find.text('S**i R****u'), 200);
      expect(find.text('S**i R****u'), findsOneWidget);

      await tester.ensureVisible(find.text('Lihat Semua Ulasan'));
      await tester.tap(find.text('Lihat Semua Ulasan'));
      expect(tappedAllReviews, isTrue);
    });

    testWidgets('ProductReviewsPage memuat ulasan dan filter Dengan Foto', (tester) async {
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
            items: [ReviewsFixtures.publicReview1, ReviewsFixtures.publicReview2],
            page: 1,
            perPage: 15,
            total: 2,
            totalPages: 1,
          ),
        ),
      );
      when(
        () => repo.getProductReviews(
          idOrSlug: 'monstera-deliciosa',
          page: 1,
          perPage: 15,
          rating: null,
          withPhotos: true,
        ),
      ).thenAnswer(
        (_) async => const ApiSuccess(
          PaginatedReviewsResult(
            items: [ReviewsFixtures.publicReview1],
            page: 1,
            perPage: 15,
            total: 1,
            totalPages: 1,
          ),
        ),
      );

      await _pumpViewport(
        tester,
        BlocProvider(
          create: (_) => ProductReviewsCubit(
            repository: repo,
            idOrSlug: 'monstera-deliciosa',
          )..loadReviews(),
          child: const ProductReviewsPage(productTitle: 'Monstera Deliciosa'),
        ),
      );

      expect(find.text('S**i R****u'), findsOneWidget);
      expect(find.text('B**i'), findsOneWidget);

      await tester.tap(find.text('Dengan Foto'));
      await tester.pumpAndSettle();
      expect(find.text('S**i R****u'), findsOneWidget);
      expect(find.text('B**i'), findsNothing);
    });
  });

  group('WriteReviewPage & CustomerOrderDetailPage Integration', () {
    testWidgets('CustomerOrderDetailPage menampilkan Tulis Ulasan untuk completed tanpa ulasan dan Sudah Diulas bila sudah ada', (tester) async {
      final ordersRepo = _MockOrdersRepository();
      when(() => ordersRepo.fetchCustomerOrderDetail(50)).thenAnswer(
        (_) async => ApiSuccess(ReviewsFixtures.completedOrder(withReview: false)),
      );

      OrderItemSummary? clickedItem;
      await _pumpViewport(
        tester,
        BlocProvider(
          key: const Key('order_detail_50'),
          create: (_) =>
              CustomerOrderDetailCubit(orderId: 50, repository: ordersRepo)
                ..loadDetail(),
          child: CustomerOrderDetailPage(
            onBack: () {},
            onPayOrder: (_) {},
            onWriteReview: (order, item) async {
              clickedItem = item;
              return true;
            },
          ),
        ),
      );

      await tester.scrollUntilVisible(find.text('Tulis Ulasan'), 200);
      expect(find.text('Tulis Ulasan'), findsOneWidget);
      await tester.tap(find.text('Tulis Ulasan'));
      await tester.pumpAndSettle();
      expect(clickedItem?.id, 501);

      // Sudah Diulas state
      when(() => ordersRepo.fetchCustomerOrderDetail(51)).thenAnswer(
        (_) async => ApiSuccess(ReviewsFixtures.completedOrder(withReview: true)),
      );
      await _pumpViewport(
        tester,
        BlocProvider(
          key: const Key('order_detail_51'),
          create: (_) =>
              CustomerOrderDetailCubit(orderId: 51, repository: ordersRepo)
                ..loadDetail(),
          child: CustomerOrderDetailPage(
            onBack: () {},
            onPayOrder: (_) {},
          ),
        ),
      );
      await tester.scrollUntilVisible(find.textContaining('Sudah Diulas'), 200);
      expect(find.textContaining('Sudah Diulas'), findsOneWidget);
      expect(find.text('Tulis Ulasan'), findsNothing);
    });

    testWidgets('WriteReviewPage mendukung pilih bintang, upload foto, dan kirim ulasan', (tester) async {
      final repo = _MockReviewsRepository();
      final picker = _MockReviewPhotoPickerService();
      when(() => picker.pickPhoto(ReviewPhotoOrigin.gallery))
          .thenAnswer((_) async => ReviewsFixtures.validPhoto);
      when(
        () => repo.submitOrderItemReview(
          orderId: 50,
          orderItemId: 501,
          rating: 5,
          comment: 'Sangat segar!',
          photos: [ReviewsFixtures.validPhoto],
        ),
      ).thenAnswer((_) async => const ApiSuccess(ReviewsFixtures.orderItemReview));

      OrderItemReview? submitted;
      await _pumpViewport(
        tester,
        BlocProvider(
          create: (_) => WriteReviewCubit(
            repository: repo,
            photoPicker: picker,
            orderId: 50,
            orderItemId: 501,
          ),
          child: WriteReviewPage(
            orderId: 50,
            orderItemId: 501,
            itemSummary: ReviewsFixtures.completedOrder().items.first,
            onBack: () {},
            onSubmitted: (rev) => submitted = rev,
          ),
        ),
      );

      await tester.tap(find.byKey(const Key('write_review_star_5')));
      await tester.enterText(
        find.byKey(const Key('write_review_comment_field')),
        'Sangat segar!',
      );
      await tester.tap(find.text('+ Galeri'));
      await tester.pumpAndSettle();

      expect(find.text('1/3 foto terpilih'), findsOneWidget);

      await tester.scrollUntilVisible(
        find.text('Kirim Ulasan'),
        200,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.tap(find.text('Kirim Ulasan'));
      await tester.pumpAndSettle();

      expect(submitted?.id, 101);
    });
  });

  group('AdminReviewsPage RBAC Staff vs Owner', () {
    testWidgets('Staff hanya bisa melihat/cari tanpa tombol Sembunyikan atau Tampilkan Lagi', (tester) async {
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
            items: [
              ReviewsFixtures.adminReviewVisible,
              ReviewsFixtures.adminReviewHidden,
            ],
            page: 1,
            perPage: 20,
            total: 2,
            totalPages: 1,
          ),
        ),
      );

      await _pumpViewport(
        tester,
        BlocProvider(
          create: (_) => AdminReviewsCubit(repository: repo)..loadReviews(),
          child: AdminReviewsPage(
            isOwner: false,
            onBack: () {},
          ),
        ),
      );

      expect(find.text('TMJ-20261207-0050'), findsOneWidget);
      expect(find.text('Sembunyikan'), findsNothing);
      expect(find.text('Tampilkan Lagi'), findsNothing);
    });

    testWidgets('Owner dapat menyembunyikan ulasan via dialog alasan >= 5 char dengan collapse whitespace', (tester) async {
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
            items: [ReviewsFixtures.adminReviewVisible],
            page: 1,
            perPage: 20,
            total: 1,
            totalPages: 1,
          ),
        ),
      );
      when(
        () => repo.moderateReviewVisibility(
          reviewId: 101,
          isHidden: true,
          hiddenReason: 'Spam iklan promosi',
        ),
      ).thenAnswer((_) async => const ApiSuccess(ReviewsFixtures.adminReviewHidden));

      await _pumpViewport(
        tester,
        BlocProvider(
          create: (_) => AdminReviewsCubit(repository: repo)..loadReviews(),
          child: AdminReviewsPage(
            isOwner: true,
            onBack: () {},
          ),
        ),
      );

      await tester.tap(find.text('Sembunyikan'));
      await tester.pumpAndSettle();

      // Alasan terlalu pendek termasuk emoji (< 5 runes / Unicode code points) ditolak
      await tester.enterText(
        find.byKey(const Key('admin_hide_reason_field')),
        '😀😀😀',
      );
      await tester.tap(find.text('Konfirmasi'));
      await tester.pumpAndSettle();
      expect(find.textContaining('Minimal 5 karakter'), findsOneWidget);

      // Alasan valid dengan spasi ganda di-collapse
      await tester.enterText(
        find.byKey(const Key('admin_hide_reason_field')),
        '  Spam   iklan   promosi  ',
      );
      await tester.tap(find.text('Konfirmasi'));
      await tester.pumpAndSettle();

      verify(
        () => repo.moderateReviewVisibility(
          reviewId: 101,
          isHidden: true,
          hiddenReason: 'Spam iklan promosi',
        ),
      ).called(1);
    });
  });
}
