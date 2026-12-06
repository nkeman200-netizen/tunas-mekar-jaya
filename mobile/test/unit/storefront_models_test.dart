import 'package:flutter_test/flutter_test.dart';
import 'package:tunas_mekar_jaya/features/storefront/data/storefront_models.dart';
import 'package:tunas_mekar_jaya/features/storefront/presentation/widgets/storefront_product_card.dart';

void main() {
  group('Storefront Models & Helpers (E2-S3b)', () {
    test('storefrontHighlightsFromJson parses categories, products, & options', () {
      final hl = storefrontHighlightsFromJson({
        'categories': [
          {
            'id': 1,
            'name': 'Tanaman Hias Daun',
            'slug': 'tanaman-hias-daun',
            'description': 'Indoor',
            'product_count': 4,
          },
        ],
        'popular_products': [
          {
            'id': 10,
            'category_id': 1,
            'category_name': 'Tanaman Hias Daun',
            'name': 'Monstera Deliciosa',
            'slug': 'monstera-deliciosa',
            'description': 'Daun tropis',
            'price': 185000,
            'stock': 8,
            'weight_grams': 800,
            'pot_size': 'Pot 20 cm',
            'leaf_condition': 'Rimbun',
            'growing_medium': 'Sekam Bakar',
            'care_tips': 'Siram 2 hari sekali',
            'butuh_kemasan_protektif': true,
            'primary_image_url': '/uploads/products/m.jpg',
            'images': [
              {
                'id': 1,
                'product_id': 10,
                'image_url': '/uploads/products/m.jpg',
                'is_primary': true,
                'sort_order': 0,
              },
            ],
            'is_favorited': true,
          },
        ],
        'latest_products': const [],
        'complementary_products': const [],
        'popular_keywords': ['Monstera', 'Pupuk'],
        'growing_medium_options': ['Sekam Bakar', 'Cocopeat'],
      });

      expect(hl.categories, hasLength(1));
      expect(hl.popularProducts.first.isFavorited, isTrue);
      expect(hl.popularProducts.first.butuhKemasanProtektif, isTrue);
      expect(hl.growingMediumOptions, contains('Sekam Bakar'));
    });

    test('formatRupiah formats Indonesian thousand separators', () {
      expect(formatRupiah(185000), 'Rp185.000');
      expect(formatRupiah(25000), 'Rp25.000');
      expect(formatRupiah(1250000), 'Rp1.250.000');
    });
  });
}
