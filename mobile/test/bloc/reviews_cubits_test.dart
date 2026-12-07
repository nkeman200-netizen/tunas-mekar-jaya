import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:tunas_mekar_jaya/core/error/api_result.dart';
import 'package:tunas_mekar_jaya/core/error/app_failure.dart';
import 'package:tunas_mekar_jaya/features/reviews/domain/review_photo_picker_service.dart';
import 'package:tunas_mekar_jaya/features/reviews/domain/reviews_entities.dart';
import 'package:tunas_mekar_jaya/features/reviews/domain/reviews_repository.dart';
import 'package:tunas_mekar_jaya/features/reviews/presentation/cubit/admin_reviews_cubit.dart';
import 'package:tunas_mekar_jaya/features/reviews/presentation/cubit/product_reviews_cubit.dart';
import 'package:tunas_mekar_jaya/features/reviews/presentation/cubit/write_review_cubit.dart';

import '../fixtures/reviews_fixtures.dart';

class _MockReviewsRepository extends Mock implements ReviewsRepository {}

class _MockReviewPhotoPickerService extends Mock
    implements ReviewPhotoPickerService {}

void main() {
  setUpAll(() {
    registerFallbackValue(ReviewPhotoOrigin.gallery);
    registerFallbackValue(AdminReviewVisibilityFilter.all);
  });

  group('ProductReviewsCubit', () {
    late _MockReviewsRepository repo;

    setUp(() {
      repo = _MockReviewsRepository();
    });

    test('loadReviews, filter withPhotos/rating, deduplikasi loadMore, dan stale _reqSeq guard', () async {
      final page2Completer =
          Completer<ApiResult<PaginatedReviewsResult<PublicReviewItem>>>();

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
            items: [ReviewsFixtures.publicReview1],
            page: 1,
            perPage: 15,
            total: 2,
            totalPages: 2,
          ),
        ),
      );

      when(
        () => repo.getProductReviews(
          idOrSlug: 'monstera-deliciosa',
          page: 2,
          perPage: 15,
          rating: null,
          withPhotos: false,
        ),
      ).thenAnswer((_) => page2Completer.future);

      when(
        () => repo.getProductReviews(
          idOrSlug: 'monstera-deliciosa',
          page: 1,
          perPage: 15,
          rating: 5,
          withPhotos: false,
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

      final cubit = ProductReviewsCubit(
        repository: repo,
        idOrSlug: 'monstera-deliciosa',
      );
      addTearDown(cubit.close);

      await cubit.loadReviews();
      expect(cubit.state.items, hasLength(1));
      expect(cubit.state.hasMore, isTrue);

      // Mulai loadMore page 2, tetapi sebelum selesai user ganti filter rating=5
      final loadMoreFuture = cubit.loadMore();
      await cubit.setRatingFilter(5);
      expect(cubit.state.ratingFilter, 5);
      expect(cubit.state.items, hasLength(1));

      // Ketika page 2 yang lama akhirnya selesai, harus diabaikan oleh _reqSeq guard!
      page2Completer.complete(
        const ApiSuccess(
          PaginatedReviewsResult(
            items: [ReviewsFixtures.publicReview1, ReviewsFixtures.publicReview2],
            page: 2,
            perPage: 15,
            total: 2,
            totalPages: 2,
          ),
        ),
      );
      await loadMoreFuture;
      expect(cubit.state.ratingFilter, 5);
      expect(cubit.state.items, hasLength(1));
    });
  });

  group('WriteReviewCubit', () {
    late _MockReviewsRepository repo;
    late _MockReviewPhotoPickerService picker;

    setUp(() {
      repo = _MockReviewsRepository();
      picker = _MockReviewPhotoPickerService();
    });

    test('menolak foto <= 0 byte atau > 2MB, batas maks 3 foto, komentar > 1000 char, dan submit sukses', () async {
      final cubit = WriteReviewCubit(
        repository: repo,
        photoPicker: picker,
        orderId: 50,
        orderItemId: 501,
      );
      addTearDown(cubit.close);

      // 0-byte photo ditolak
      when(() => picker.pickPhoto(ReviewPhotoOrigin.gallery)).thenAnswer(
        (_) async => const PickedReviewPhoto(
          path: '/tmp/empty.jpg',
          name: 'empty.jpg',
          sizeBytes: 0,
        ),
      );
      await cubit.pickPhoto(ReviewPhotoOrigin.gallery);
      expect(cubit.state.photos, isEmpty);
      expect(cubit.state.validationError, isNotNull);

      // > 2 MB photo ditolak
      when(() => picker.pickPhoto(ReviewPhotoOrigin.gallery)).thenAnswer(
        (_) async => const PickedReviewPhoto(
          path: '/tmp/huge.jpg',
          name: 'huge.jpg',
          sizeBytes: 2097153,
        ),
      );
      await cubit.pickPhoto(ReviewPhotoOrigin.gallery);
      expect(cubit.state.photos, isEmpty);
      expect(cubit.state.validationError, contains('2 MB'));

      // Ekstensi invalid ditolak
      when(() => picker.pickPhoto(ReviewPhotoOrigin.gallery)).thenAnswer(
        (_) async => const PickedReviewPhoto(
          path: '/tmp/doc.pdf',
          name: 'doc.pdf',
          sizeBytes: 1024,
        ),
      );
      await cubit.pickPhoto(ReviewPhotoOrigin.gallery);
      expect(cubit.state.photos, isEmpty);

      // Tambah 3 foto valid, foto ke-4 ditolak batas maks 3
      var counter = 0;
      when(() => picker.pickPhoto(ReviewPhotoOrigin.gallery)).thenAnswer((_) async {
        counter++;
        return PickedReviewPhoto(
          path: '/tmp/valid_$counter.jpg',
          name: 'valid_$counter.jpg',
          sizeBytes: 100000,
        );
      });
      await cubit.pickPhoto(ReviewPhotoOrigin.gallery);
      await cubit.pickPhoto(ReviewPhotoOrigin.gallery);
      await cubit.pickPhoto(ReviewPhotoOrigin.gallery);
      await cubit.pickPhoto(ReviewPhotoOrigin.gallery);
      expect(cubit.state.photos, hasLength(3));

      // Komentar > 1000 char gagal sebelum hit repository
      cubit.setRating(5);
      cubit.setComment('a' * 1001);
      await cubit.submit();
      expect(cubit.state.validationError, contains('1000'));
      verifyNever(
        () => repo.submitOrderItemReview(
          orderId: any(named: 'orderId'),
          orderItemId: any(named: 'orderItemId'),
          rating: any(named: 'rating'),
          comment: any(named: 'comment'),
          photos: any(named: 'photos'),
        ),
      );

      // Submit valid
      cubit.setComment('Daun rimbun segar');
      when(
        () => repo.submitOrderItemReview(
          orderId: 50,
          orderItemId: 501,
          rating: 5,
          comment: 'Daun rimbun segar',
          photos: cubit.state.photos,
        ),
      ).thenAnswer((_) async => const ApiSuccess(ReviewsFixtures.orderItemReview));

      await cubit.submit();
      expect(cubit.state.submittedReview, equals(ReviewsFixtures.orderItemReview));
    });
  });

  group('AdminReviewsCubit', () {
    late _MockReviewsRepository repo;

    setUp(() {
      repo = _MockReviewsRepository();
    });

    test('sinkronisasi tab filter visible ketika ulasan disembunyikan dan pemotongan search q max 100 char', () async {
      when(
        () => repo.getAdminReviews(
          page: 1,
          perPage: 20,
          visibility: AdminReviewVisibilityFilter.visible,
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
          hiddenReason: 'Spam promosi di ulasan',
        ),
      ).thenAnswer(
        (_) async => ApiSuccess(
          AdminReviewItem(
            id: ReviewsFixtures.adminReviewVisible.id,
            orderId: ReviewsFixtures.adminReviewVisible.orderId,
            orderCode: ReviewsFixtures.adminReviewVisible.orderCode,
            orderItemId: ReviewsFixtures.adminReviewVisible.orderItemId,
            productId: ReviewsFixtures.adminReviewVisible.productId,
            productName: ReviewsFixtures.adminReviewVisible.productName,
            productSlug: ReviewsFixtures.adminReviewVisible.productSlug,
            customer: ReviewsFixtures.adminReviewVisible.customer,
            rating: ReviewsFixtures.adminReviewVisible.rating,
            comment: ReviewsFixtures.adminReviewVisible.comment,
            isHidden: true,
            hiddenReason: 'Spam promosi di ulasan',
            hiddenBy: 1,
            hiddenAt: '2026-12-07T10:00:00+00:00',
            images: ReviewsFixtures.adminReviewVisible.images,
            createdAt: ReviewsFixtures.adminReviewVisible.createdAt,
            updatedAt: '2026-12-07T10:00:00+00:00',
          ),
        ),
      );

      when(
        () => repo.getAdminReviews(
          page: 1,
          perPage: 20,
          visibility: AdminReviewVisibilityFilter.visible,
          query: 'x' * 100,
        ),
      ).thenAnswer(
        (_) async => const ApiError(NetworkFailure(message: 'Err')),
      );

      final cubit = AdminReviewsCubit(
        repository: repo,
        initialFilter: AdminReviewVisibilityFilter.visible,
      );
      addTearDown(cubit.close);

      await cubit.loadReviews();
      expect(cubit.state.items, hasLength(1));

      await cubit.moderateVisibility(
        reviewId: 101,
        isHidden: true,
        hiddenReason: 'Spam promosi di ulasan',
      );
      expect(cubit.state.items, isEmpty);
      expect(cubit.state.total, 0);

      await cubit.setSearchQuery('x' * 120);
      verify(
        () => repo.getAdminReviews(
          page: 1,
          perPage: 20,
          visibility: AdminReviewVisibilityFilter.visible,
          query: 'x' * 100,
        ),
      ).called(1);
    });
  });
}
