import 'package:flutter_test/flutter_test.dart';
import 'package:tunas_mekar_jaya/features/admin_catalog/data/admin_category_model.dart';
import 'package:tunas_mekar_jaya/features/admin_catalog/data/admin_product_image_model.dart';
import 'package:tunas_mekar_jaya/features/admin_catalog/data/admin_product_model.dart';
import 'package:tunas_mekar_jaya/features/admin_catalog/domain/admin_product_upsert_input.dart';

import '../fixtures/admin_catalog_fixtures.dart';

void main() {
  group('AdminCatalog Models & Input Serialization', () {
    test('AdminCategoryModel mem-parse JSON valid dan menolak tipe salah', () {
      final model = AdminCategoryModel.fromJson(AdminCatalogFixtures.categoryJson());
      expect(model.id, 1);
      expect(model.name, 'Tanaman Hias Daun');
      expect(model.productCount, 5);
      expect(model.archivedProductCount, 1);
      expect(model.isActive, isTrue);

      expect(
        () => AdminCategoryModel.fromJson({'id': 'bad'}),
        throwsFormatException,
      );
    });

    test('AdminProductModel mem-parse spesifikasi biologis, protektif, arsip, & galeri', () {
      final activeLow = AdminProductModel.fromJson(
        AdminCatalogFixtures.productJson(id: 6, stock: 3, isArchived: false, isActive: true),
      );
      expect(activeLow.isLowStock, isTrue);

      final model = AdminProductModel.fromJson(
        AdminCatalogFixtures.productJson(id: 7, stock: 3, isArchived: true, isActive: false),
      );
      expect(model.id, 7);
      expect(model.price, 145000);
      expect(model.stock, 3);
      expect(model.isLowStock, isFalse);
      expect(model.butuhKemasanProtektif, isTrue);
      expect(model.isArchived, isTrue);
      expect(model.categoryName, 'Tanaman Hias Daun');
      expect(model.images, hasLength(1));
      expect(model.primaryImageUrl, contains('/uploads/products/'));
    });

    test('AdminProductImageModel menolak payload non-int', () {
      expect(
        () => AdminProductImageModel.fromJson({'id': 'x'}),
        throwsFormatException,
      );
    });

    test('AdminProductUpsertInput.toJson mengirim null untuk field opsional kosong dan bool asli', () {
      const input = AdminProductUpsertInput(
        categoryId: 2,
        name: '  Monstera  ',
        description: '  Tanaman sehat rimbun  ',
        price: 120000,
        stock: 8,
        weightGrams: 1200,
        potSize: '   ',
        leafCondition: 'Segar',
        growingMedium: '',
        careTips: null,
        butuhKemasanProtektif: true,
        isActive: false,
      );

      final json = input.toJson();
      expect(json['category_id'], 2);
      expect(json['name'], 'Monstera');
      expect(json['pot_size'], isNull);
      expect(json['leaf_condition'], 'Segar');
      expect(json['growing_medium'], isNull);
      expect(json['care_tips'], isNull);
      expect(json['butuh_kemasan_protektif'], isTrue);
      expect(json['is_active'], isFalse);
    });
  });
}
