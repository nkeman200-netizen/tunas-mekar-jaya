import 'package:equatable/equatable.dart';
import 'package:tunas_mekar_jaya/features/admin_catalog/domain/admin_product.dart';

class AdminPaginatedProducts extends Equatable {
  const AdminPaginatedProducts({
    required this.items,
    required this.page,
    required this.perPage,
    required this.total,
    required this.totalPages,
  });

  final List<AdminProduct> items;
  final int page;
  final int perPage;
  final int total;
  final int totalPages;

  bool get hasMore => page < totalPages;

  @override
  List<Object?> get props => [items, page, perPage, total, totalPages];
}
