import 'package:tunas_mekar_jaya/features/admin_ops/domain/admin_dashboard_summary.dart';
import 'package:tunas_mekar_jaya/features/admin_ops/domain/admin_staff_user.dart';
import 'package:tunas_mekar_jaya/features/admin_ops/domain/store_settings.dart';

int _asInt(dynamic v, [int fallback = 0]) {
  if (v is int) return v;
  if (v is num) return v.toInt();
  if (v is String) return int.tryParse(v) ?? fallback;
  return fallback;
}

int? _asNullableInt(dynamic v) {
  if (v == null) return null;
  if (v is int) return v;
  if (v is num) return v.toInt();
  if (v is String) return int.tryParse(v);
  return null;
}

bool _asBool(dynamic v, [bool fallback = false]) {
  if (v is bool) return v;
  if (v is int) return v == 1;
  if (v is String) return v == '1' || v.toLowerCase() == 'true';
  return fallback;
}

class AdminLowStockProductModel extends AdminLowStockProduct {
  const AdminLowStockProductModel({
    required super.id,
    required super.name,
    required super.categoryName,
    required super.stock,
    required super.price,
  });

  factory AdminLowStockProductModel.fromJson(Map<String, dynamic> json) {
    return AdminLowStockProductModel(
      id: _asInt(json['id']),
      name: (json['name'] ?? '').toString(),
      categoryName: json['category_name']?.toString(),
      stock: _asInt(json['stock']),
      price: _asInt(json['price']),
    );
  }
}

class AdminDashboardSummaryModel extends AdminDashboardSummary {
  const AdminDashboardSummaryModel({
    required super.todayOrdersCount,
    required super.pendingProcessOrdersCount,
    required super.pendingCancellationRequestsCount,
    required super.ordersModuleReady,
    required super.activeProductsCount,
    required super.lowStockProductsCount,
    required super.archivedProductsCount,
    required super.activeStaffCount,
    required super.lowStockProducts,
  });

  factory AdminDashboardSummaryModel.fromJson(Map<String, dynamic> json) {
    final rawLowStock = json['low_stock_products'];
    final lowStock = rawLowStock is List
        ? rawLowStock
            .whereType<Map<String, dynamic>>()
            .map(AdminLowStockProductModel.fromJson)
            .toList(growable: false)
        : const <AdminLowStockProductModel>[];

    return AdminDashboardSummaryModel(
      todayOrdersCount: _asInt(json['today_orders_count']),
      pendingProcessOrdersCount: _asInt(json['pending_process_orders_count']),
      pendingCancellationRequestsCount:
          _asInt(json['pending_cancellation_requests_count']),
      ordersModuleReady: _asBool(json['orders_module_ready']),
      activeProductsCount: _asInt(json['active_products_count']),
      lowStockProductsCount: _asInt(json['low_stock_products_count']),
      archivedProductsCount: _asInt(json['archived_products_count']),
      activeStaffCount: _asInt(json['active_staff_count']),
      lowStockProducts: lowStock,
    );
  }
}

class StoreSettingsModel extends StoreSettings {
  const StoreSettingsModel({
    required super.id,
    required super.storeName,
    required super.originProvinceId,
    required super.originCityId,
    required super.originSubdistrictId,
    required super.originLabel,
    required super.protectivePackagingFee,
    required super.whatsappNumber,
    required super.storeAddress,
    required super.updatedAt,
  });

  factory StoreSettingsModel.fromJson(Map<String, dynamic> json) {
    return StoreSettingsModel(
      id: _asInt(json['id'], 1),
      storeName: (json['store_name'] ?? '').toString(),
      originProvinceId: _asNullableInt(json['origin_province_id']),
      originCityId: _asNullableInt(json['origin_city_id']),
      originSubdistrictId: _asNullableInt(json['origin_subdistrict_id']),
      originLabel: json['origin_label']?.toString(),
      protectivePackagingFee: _asInt(json['protective_packaging_fee']),
      whatsappNumber: (json['whatsapp_number'] ?? '').toString(),
      storeAddress: (json['store_address'] ?? '').toString(),
      updatedAt: (json['updated_at'] ?? '').toString(),
    );
  }
}

class AdminStaffUserModel extends AdminStaffUser {
  const AdminStaffUserModel({
    required super.id,
    required super.name,
    required super.email,
    required super.phone,
    required super.role,
    required super.isActive,
    required super.createdAt,
    required super.updatedAt,
  });

  factory AdminStaffUserModel.fromJson(Map<String, dynamic> json) {
    return AdminStaffUserModel(
      id: _asInt(json['id']),
      name: (json['name'] ?? '').toString(),
      email: (json['email'] ?? '').toString(),
      phone: json['phone']?.toString(),
      role: (json['role'] ?? 'staff').toString(),
      isActive: _asBool(json['is_active'], true),
      createdAt: (json['created_at'] ?? '').toString(),
      updatedAt: (json['updated_at'] ?? '').toString(),
    );
  }
}
