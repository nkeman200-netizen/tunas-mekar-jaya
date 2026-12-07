import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tunas_mekar_jaya/core/config/app_config.dart';
import 'package:tunas_mekar_jaya/core/error/api_result.dart';
import 'package:tunas_mekar_jaya/core/network/auth_interceptor.dart';
import 'package:tunas_mekar_jaya/core/network/session_expiry_notifier.dart';
import 'package:tunas_mekar_jaya/core/storage/token_storage.dart';
import 'package:tunas_mekar_jaya/features/auth/domain/auth_tokens.dart';
import 'package:tunas_mekar_jaya/features/cart_checkout/data/cart_checkout_models.dart';
import 'package:tunas_mekar_jaya/features/reviews/data/reviews_models.dart';
import 'package:tunas_mekar_jaya/features/reviews/data/reviews_remote_datasource.dart';
import 'package:tunas_mekar_jaya/features/reviews/data/reviews_repository_impl.dart';
import 'package:tunas_mekar_jaya/features/reviews/domain/review_photo_picker_service.dart';
import 'package:tunas_mekar_jaya/features/reviews/domain/reviews_entities.dart';
import 'package:tunas_mekar_jaya/features/storefront/data/storefront_models.dart';

import '../fixtures/auth_responses.dart';
import '../fixtures/reviews_fixtures.dart';

class _InMemoryTokenStorage implements TokenStorage {
  String? _accessToken;
  String? _refreshToken;
  int _sessionEpoch = 0;

  @override
  int get sessionEpoch => _sessionEpoch;

  @override
  Future<String?> readAccessToken() async => _accessToken;

  @override
  Future<String?> readRefreshToken() async => _refreshToken;

  @override
  Future<void> saveTokens(AuthTokens tokens) async {
    _sessionEpoch++;
    _accessToken = tokens.accessToken;
    _refreshToken = tokens.refreshToken;
  }

  @override
  Future<bool> saveRefreshedTokens(
    AuthTokens tokens, {
    required int expectedEpoch,
  }) async {
    if (expectedEpoch != _sessionEpoch) return false;
    _accessToken = tokens.accessToken;
    _refreshToken = tokens.refreshToken;
    return true;
  }

  @override
  Future<void> clearTokens() async {
    _sessionEpoch++;
    _accessToken = null;
    _refreshToken = null;
  }
}

class _MockAdapter implements HttpClientAdapter {
  _MockAdapter(this.handler);

  final Future<ResponseBody> Function(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
  ) handler;

  @override
  void close({bool force = false}) {}

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) =>
      handler(options, requestStream);
}

ResponseBody _jsonBody(Map<String, dynamic> body, int statusCode) {
  return ResponseBody.fromString(
    jsonEncode(body),
    statusCode,
    headers: {
      Headers.contentTypeHeader: [Headers.jsonContentType],
    },
  );
}

void main() {
  group('AppConfig.resolveMediaUrl', () {
    test('menyambungkan path relatif ke origin tanpa /api/v1 dan menolak skema berbahaya', () {
      expect(
        AppConfig.resolveMediaUrl(
          '/uploads/reviews/rev-1.jpg',
          baseUrl: 'http://10.0.2.2:8080/api/v1',
        ),
        equals('http://10.0.2.2:8080/uploads/reviews/rev-1.jpg'),
      );
      expect(
        AppConfig.resolveMediaUrl(
          'https://cdn.example.com/uploads/rev-2.png',
          baseUrl: 'http://10.0.2.2:8080/api/v1',
        ),
        equals('https://cdn.example.com/uploads/rev-2.png'),
      );
      expect(AppConfig.resolveMediaUrl('//evil.com/x.png'), isNull);
      expect(AppConfig.resolveMediaUrl('https://'), isNull);
      expect(AppConfig.resolveMediaUrl('javascript:alert(1)'), isNull);
      expect(AppConfig.resolveMediaUrl('file:///etc/passwd'), isNull);
      expect(AppConfig.resolveMediaUrl('   '), isNull);
    });
  });

  group('Reviews Models & Storefront/Order Extensions', () {
    test('parsing PaginatedReviews camelCase meta & AdminReviewItem lengkap', () {
      final publicPage = PaginatedPublicReviewsModel.fromJson(
        ReviewsFixtures.publicReviewsResponseJson,
      );
      expect(publicPage.items, hasLength(1));
      expect(publicPage.page, 1);
      expect(publicPage.perPage, 15);
      expect(publicPage.total, 1);
      expect(publicPage.totalPages, 1);
      expect(publicPage.hasMore, isFalse);
      expect(publicPage.items.first.comment, contains('<3'));

      final adminPage = PaginatedAdminReviewsModel.fromJson(
        ReviewsFixtures.adminReviewsResponseJson,
      );
      expect(adminPage.items, hasLength(1));
      expect(adminPage.items.first.orderCode, 'TMJ-20261207-0050');
      expect(adminPage.items.first.customer.email, 'sari@example.com');
    });

    test('StorefrontProductDetail & OrderItemModel mem-parse field ulasan dan menjaga copyWith', () {
      final detail = storefrontProductDetailFromJson({
        'id': 10,
        'category_id': 1,
        'category_name': 'Tanaman Hias Daun',
        'name': 'Monstera Deliciosa',
        'slug': 'monstera-deliciosa',
        'description': 'Deskripsi',
        'price': 185000,
        'stock': 8,
        'weight_grams': 800,
        'butuh_kemasan_protektif': true,
        'images': [],
        'is_favorited': false,
        'rating_avg': 4.85,
        'review_count': 12,
        'favorite_count': 5,
        'rating_breakdown': {'5': 10, '4': 2, '3': 0, '2': 0, '1': 0},
        'recent_reviews': ReviewsFixtures.publicReviewsResponseJson['data'],
        'related_products': [],
      });

      expect(detail.product.ratingAvg, closeTo(4.85, 0.001));
      expect(detail.product.reviewCount, 12);
      expect(detail.ratingBreakdown[5], 10);
      expect(detail.recentReviews, hasLength(1));

      final toggled = detail.copyWith(
        product: detail.product.copyWith(isFavorited: true),
        favoriteCount: 6,
      );
      expect(toggled.product.ratingAvg, closeTo(4.85, 0.001));
      expect(toggled.product.reviewCount, 12);
      expect(toggled.ratingBreakdown[5], 10);
      expect(toggled.recentReviews, hasLength(1));

      final item = OrderItemModel.fromJson({
        'id': 501,
        'product_id': 10,
        'product_name': 'Monstera Deliciosa',
        'product_slug': 'monstera-deliciosa',
        'unit_price': 185000,
        'weight_grams': 800,
        'butuh_kemasan_protektif': true,
        'packaging_fee_per_unit': 5000,
        'quantity': 1,
        'line_subtotal': 185000,
        'line_packaging_fee': 0,
        'review': {
          'id': 101,
          'order_id': 50,
          'order_item_id': 501,
          'product_id': 10,
          'rating': 5,
          'comment': 'Mantap!',
          'is_hidden': false,
          'images': [],
          'created_at': '2026-12-07T08:00:00+00:00',
        },
      });
      expect(item.review?.rating, 5);
      expect(item.review?.comment, 'Mantap!');
    });
  });

  group('ReviewsRemoteDatasource & AuthInterceptor FormData Clone', () {
    test('submitOrderItemReview mengirim JSON saat tanpa foto dan FormData images[] saat ada foto', () async {
      RequestOptions? capturedJsonReq;
      RequestOptions? capturedMultipartReq;

      final tempDir = await Directory.systemTemp.createTemp('tmj_rev_test_');
      final photoFile = File('${tempDir.path}${Platform.pathSeparator}test1.jpg');
      await photoFile.writeAsBytes([0xFF, 0xD8, 0xFF, 0xE0, 1, 2, 3]);

      addTearDown(() async {
        try {
          if (await tempDir.exists()) {
            await tempDir.delete(recursive: true);
          }
        } catch (_) {}
      });

      final dio = Dio(BaseOptions(baseUrl: 'http://localhost/api/v1'));
      dio.httpClientAdapter = _MockAdapter((options, requestStream) async {
        await requestStream?.drain<void>();
        if (options.data is FormData) {
          capturedMultipartReq = options;
        } else {
          capturedJsonReq = options;
        }
        return _jsonBody({
          'status': 'success',
          'message': 'Ulasan produk berhasil dikirim.',
          'data': {
            'id': 101,
            'order_id': 50,
            'order_item_id': 501,
            'product_id': 10,
            'rating': 5,
            'comment': 'Segar!',
            'is_hidden': false,
            'images': [],
            'created_at': '2026-12-07T08:00:00+00:00',
          },
          'links': {},
        }, 201);
      });

      final repo = ReviewsRepositoryImpl(ReviewsRemoteDatasource(dio));

      final resJson = await repo.submitOrderItemReview(
        orderId: 50,
        orderItemId: 501,
        rating: 5,
        comment: 'Segar!',
      );
      expect(resJson, isA<ApiSuccess<OrderItemReview>>());
      expect(capturedJsonReq?.data, isA<Map<String, dynamic>>());

      final resMulti = await repo.submitOrderItemReview(
        orderId: 50,
        orderItemId: 501,
        rating: 5,
        comment: 'Dengan foto',
        photos: [
          PickedReviewPhoto(
            path: photoFile.path,
            name: 'test1.jpg',
            sizeBytes: 7,
          ),
        ],
      );
      expect(resMulti, isA<ApiSuccess<OrderItemReview>>());
      final form = capturedMultipartReq?.data as FormData;
      expect(
        form.files.where((entry) => entry.key == 'images[]'),
        hasLength(1),
      );
    });

    test('AuthInterceptor._retryWithToken meng-clone FormData saat retry 401 TOKEN_EXPIRED', () async {
      final tokenStorage = _InMemoryTokenStorage();
      await tokenStorage.saveTokens(
        const AuthTokens(
          accessToken: AuthResponseFixtures.accessToken,
          refreshToken: AuthResponseFixtures.refreshToken,
          expiresIn: 900,
          tokenType: 'Bearer',
        ),
      );
      final expiryNotifier = SessionExpiryNotifier();
      addTearDown(expiryNotifier.dispose);

      var attempts = 0;
      final dio = Dio(BaseOptions(baseUrl: 'http://localhost/api/v1'));
      final refreshDio = Dio(BaseOptions(baseUrl: 'http://localhost/api/v1'));
      dio.httpClientAdapter = _MockAdapter((options, requestStream) async {
        attempts++;
        // Konsumsi stream multipart agar persis kondisi request jaringan asli sebelum 401 terjadi.
        await requestStream?.drain<void>();
        if (options.headers['Authorization'] ==
            'Bearer ${AuthResponseFixtures.refreshedAccessToken}') {
          return _jsonBody({
            'status': 'success',
            'data': {'ok': true},
            'links': {},
          }, 201);
        }
        return _jsonBody(AuthResponseFixtures.error401TokenExpiredJson, 401);
      });
      refreshDio.httpClientAdapter = _MockAdapter(
        (_, _) async => _jsonBody(AuthResponseFixtures.refreshSuccess200Json, 200),
      );
      dio.interceptors.add(
        AuthInterceptor(
          dio: dio,
          refreshDio: refreshDio,
          tokenStorage: tokenStorage,
          sessionExpiryNotifier: expiryNotifier,
          shouldAttachAuth: () => true,
        ),
      );

      final formData = FormData()
        ..fields.add(const MapEntry('rating', '5'))
        ..files.add(
          MapEntry(
            'images[]',
            MultipartFile.fromBytes([1, 2, 3], filename: 'foto.jpg'),
          ),
        );

      final res = await dio.post<dynamic>(
        '/orders/50/items/501/review',
        data: formData,
      );
      expect(res.statusCode, 201);
      expect(attempts, 2);
    });
  });
}
