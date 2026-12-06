import 'package:equatable/equatable.dart';

class AdminLowStockProduct extends Equatable {
  const AdminLowStockProduct({
    required this.id,
    required this.name,
    required this.categoryName,
    required this.stock,
    required this.price,
  });

  final int id;
  final String name;
  final String? categoryName;
  final int stock;
  final int price;

  @override
  List<Object?> get props => [id, name, categoryName, stock, price];
}

class AdminDashboardSummary extends Equatable {
  const AdminDashboardSummary({
    required this.todayOrdersCount,
    required this.pendingProcessOrdersCount,
    required this.pendingCancellationRequestsCount,
    required this.ordersModuleReady,
    required this.activeProductsCount,
    required this.lowStockProductsCount,
    required this.archivedProductsCount,
    required this.activeStaffCount,
    required this.lowStockProducts,
  });

  final int todayOrdersCount;
  final int pendingProcessOrdersCount;
  final int pendingCancellationRequestsCount;
  final bool ordersModuleReady;
  final int activeProductsCount;
  final int lowStockProductsCount;
  final int archivedProductsCount;
  final int activeStaffCount;
  final List<AdminLowStockProduct> lowStockProducts;

  @override
  List<Object?> get props => [
        todayOrdersCount,
        pendingProcessOrdersCount,
        pendingCancellationRequestsCount,
        ordersModuleReady,
        activeProductsCount,
        lowStockProductsCount,
        archivedProductsCount,
        activeStaffCount,
        lowStockProducts,
      ];
}
