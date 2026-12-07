import 'package:tunas_mekar_jaya/features/cart_checkout/domain/cart_checkout_entities.dart';
import 'package:tunas_mekar_jaya/features/reviews/domain/review_photo_picker_service.dart';
import 'package:tunas_mekar_jaya/features/reviews/domain/reviews_entities.dart';
import 'package:tunas_mekar_jaya/features/storefront/domain/storefront_entities.dart';

class ReviewsFixtures {
  const ReviewsFixtures._();

  static const sampleImage1 = ReviewImageItem(
    id: 1,
    imageUrl: '/uploads/reviews/rev-1.jpg',
    sortOrder: 0,
  );

  static const sampleImage2 = ReviewImageItem(
    id: 2,
    imageUrl: '/uploads/reviews/rev-2.png',
    sortOrder: 1,
  );

  static const publicReview1 = PublicReviewItem(
    id: 101,
    productId: 10,
    reviewerName: 'S**i R****u',
    rating: 5,
    comment: 'Tanaman sehat rimbun <3 packing aman banget!',
    images: [sampleImage1],
    createdAt: '2026-12-07T08:00:00+00:00',
  );

  static const publicReview2 = PublicReviewItem(
    id: 102,
    productId: 10,
    reviewerName: 'B**i',
    rating: 4,
    comment: 'Pengiriman cepat, pot sesuai ukuran.',
    images: [],
    createdAt: '2026-12-06T12:30:00+00:00',
  );

  static const orderItemReview = OrderItemReview(
    id: 101,
    orderId: 50,
    orderItemId: 501,
    productId: 10,
    rating: 5,
    comment: 'Tanaman sehat rimbun <3 packing aman banget!',
    isHidden: false,
    images: [sampleImage1],
    createdAt: '2026-12-07T08:00:00+00:00',
  );

  static const adminReviewVisible = AdminReviewItem(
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
    comment: 'Tanaman sehat rimbun <3 packing aman banget!',
    isHidden: false,
    hiddenReason: null,
    hiddenBy: null,
    hiddenAt: null,
    images: [sampleImage1],
    createdAt: '2026-12-07T08:00:00+00:00',
    updatedAt: '2026-12-07T08:00:00+00:00',
  );

  static const adminReviewHidden = AdminReviewItem(
    id: 103,
    orderId: 49,
    orderCode: 'TMJ-20261205-0049',
    orderItemId: 491,
    productId: 10,
    productName: 'Monstera Deliciosa Variegata',
    productSlug: 'monstera-deliciosa',
    customer: AdminReviewCustomer(
      id: 8,
      name: 'Budi Santoso',
      email: 'budi@example.com',
    ),
    rating: 1,
    comment: 'Komentar spam promosi link eksternal.',
    isHidden: true,
    hiddenReason: 'Spam promosi di kolom ulasan',
    hiddenBy: 1,
    hiddenAt: '2026-12-06T09:00:00+00:00',
    images: [],
    createdAt: '2026-12-05T10:00:00+00:00',
    updatedAt: '2026-12-06T09:00:00+00:00',
  );

  static const ratedProduct = StorefrontProduct(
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
    careTips: 'Siram 2 hari sekali, cahaya tidak langsung.',
    butuhKemasanProtektif: true,
    primaryImageUrl: null,
    images: [],
    isFavorited: true,
    ratingAvg: 4.9,
    reviewCount: 12,
  );

  static const ratedProductDetail = StorefrontProductDetail(
    product: ratedProduct,
    favoriteCount: 25,
    relatedProducts: [],
    ratingBreakdown: {5: 11, 4: 1, 3: 0, 2: 0, 1: 0},
    recentReviews: [publicReview1, publicReview2],
  );

  static OrderSummary completedOrder({bool withReview = false}) => OrderSummary(
        id: 50,
        orderCode: 'TMJ-20261207-0050',
        userId: 7,
        fulfillmentMethod: 'pickup',
        status: 'completed',
        paymentStatus: 'paid',
        subtotal: 185000,
        shippingCost: 0,
        protectivePackagingFee: 0,
        discountAmount: 0,
        totalAmount: 185000,
        totalWeightGrams: 800,
        createdAt: '2026-12-06T09:00:00+00:00',
        completedAt: '2026-12-07T07:00:00+00:00',
        items: [
          OrderItemSummary(
            id: 501,
            productId: 10,
            productName: 'Monstera Deliciosa Variegata',
            productSlug: 'monstera-deliciosa',
            unitPrice: 185000,
            weightGrams: 800,
            butuhKemasanProtektif: true,
            packagingFeePerUnit: 5000,
            quantity: 1,
            lineSubtotal: 185000,
            linePackagingFee: 0,
            review: withReview ? orderItemReview : null,
          ),
        ],
      );

  static const validPhoto = PickedReviewPhoto(
    path: 'test_fixtures_missing_on_disk_but_valid.jpg',
    name: 'daun-segar.jpg',
    sizeBytes: 512000,
  );

  static const publicReviewsResponseJson = <String, dynamic>{
    'status': 'success',
    'message': 'Daftar ulasan produk berhasil diambil.',
    'data': [
      {
        'id': 101,
        'product_id': 10,
        'reviewer_name': 'S**i R****u',
        'rating': 5,
        'comment': 'Tanaman sehat rimbun <3 packing aman banget!',
        'images': [
          {
            'id': 1,
            'image_url': '/uploads/reviews/rev-1.jpg',
            'sort_order': 0,
          },
        ],
        'created_at': '2026-12-07T08:00:00+00:00',
      },
    ],
    'meta': {
      'page': 1,
      'perPage': 15,
      'total': 1,
      'totalPages': 1,
    },
    'links': {'self': '/api/v1/products/monstera-deliciosa/reviews'},
  };

  static const adminReviewsResponseJson = <String, dynamic>{
    'status': 'success',
    'message': 'Daftar ulasan pembeli berhasil diambil.',
    'data': [
      {
        'id': 101,
        'order_id': 50,
        'order_code': 'TMJ-20261207-0050',
        'order_item_id': 501,
        'product_id': 10,
        'product_name': 'Monstera Deliciosa Variegata',
        'product_slug': 'monstera-deliciosa',
        'customer': {
          'id': 7,
          'name': 'Sari Rahayu',
          'email': 'sari@example.com',
        },
        'rating': 5,
        'comment': 'Tanaman sehat rimbun <3 packing aman banget!',
        'is_hidden': false,
        'hidden_reason': null,
        'hidden_by': null,
        'hidden_at': null,
        'images': [
          {
            'id': 1,
            'image_url': '/uploads/reviews/rev-1.jpg',
            'sort_order': 0,
          },
        ],
        'created_at': '2026-12-07T08:00:00+00:00',
        'updated_at': '2026-12-07T08:00:00+00:00',
      },
    ],
    'meta': {
      'page': 1,
      'perPage': 20,
      'total': 1,
      'totalPages': 1,
    },
    'links': {'self': '/api/v1/admin/reviews'},
  };
}
