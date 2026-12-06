import 'package:flutter_test/flutter_test.dart';
import 'package:tunas_mekar_jaya/features/admin_ops/data/admin_ops_models.dart';
import 'package:tunas_mekar_jaya/features/admin_ops/domain/store_settings.dart';

void main() {
  group('AdminOps Models & Serialization (E2-S2b)', () {
    test('AdminDashboardSummaryModel parses catalog & low-stock metrics', () {
      final model = AdminDashboardSummaryModel.fromJson({
        'today_orders_count': 4,
        'pending_process_orders_count': 2,
        'pending_cancellation_requests_count': 1,
        'orders_module_ready': true,
        'active_products_count': 18,
        'low_stock_products_count': 3,
        'archived_products_count': 2,
        'active_staff_count': 2,
        'low_stock_products': [
          {
            'id': 11,
            'name': 'Monstera Variegata',
            'category_name': 'Tanaman Hias Daun',
            'stock': 2,
            'price': 185000,
          },
        ],
      });

      expect(model.todayOrdersCount, 4);
      expect(model.ordersModuleReady, isTrue);
      expect(model.activeProductsCount, 18);
      expect(model.lowStockProductsCount, 3);
      expect(model.lowStockProducts, hasLength(1));
      expect(model.lowStockProducts.first.name, 'Monstera Variegata');
      expect(model.lowStockProducts.first.stock, 2);
    });

    test('StoreSettingsModel & UpdateStoreSettingsInput serialize cleanly', () {
      final model = StoreSettingsModel.fromJson({
        'id': 1,
        'store_name': 'Tunas Mekar Jaya',
        'origin_province_id': 10,
        'origin_city_id': 105,
        'origin_subdistrict_id': 1450,
        'origin_label': 'Cilacap Tengah',
        'protective_packaging_fee': 12000,
        'whatsapp_number': '6281200000000',
        'store_address': 'Jl. Gatot Subroto No. 10',
        'updated_at': '2026-12-06 16:00:00',
      });

      expect(model.protectivePackagingFee, 12000);
      expect(model.originSubdistrictId, 1450);

      const input = UpdateStoreSettingsInput(
        storeName: '  Tunas Mekar Jaya  ',
        originProvinceId: null,
        originCityId: null,
        originSubdistrictId: null,
        originLabel: '   ',
        protectivePackagingFee: 10000,
        whatsappNumber: '081234567890',
        storeAddress: 'Cilacap, Jawa Tengah',
      );
      final json = input.toJson();
      expect(json['store_name'], 'Tunas Mekar Jaya');
      expect(json['origin_label'], isNull);
      expect(json['protective_packaging_fee'], 10000);
    });

    test('AdminStaffUserModel parses boolean & nullable phone', () {
      final staff = AdminStaffUserModel.fromJson({
        'id': 7,
        'name': 'Budi Santoso',
        'email': 'budi@tunasmekarjaya.id',
        'phone': null,
        'role': 'staff',
        'is_active': true,
        'created_at': '2026-12-06 10:00:00',
        'updated_at': '2026-12-06 10:00:00',
      });

      expect(staff.id, 7);
      expect(staff.phone, isNull);
      expect(staff.isActive, isTrue);
    });
  });
}
