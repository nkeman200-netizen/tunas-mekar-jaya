import 'package:equatable/equatable.dart';
import 'package:tunas_mekar_jaya/features/cart_checkout/domain/cart_checkout_entities.dart';

enum CustomerOrderTab {
  all('all', 'Semua'),
  unpaid('unpaid', 'Belum Bayar'),
  processing('processing', 'Diproses'),
  inDelivery('in_delivery', 'Dikirim / Siap Diambil'),
  completed('completed', 'Selesai'),
  cancelled('cancelled', 'Dibatalkan');

  const CustomerOrderTab(this.apiValue, this.label);
  final String apiValue;
  final String label;
}

enum AdminOrderTab {
  all('all', 'Semua'),
  unpaid('unpaid', 'Belum Bayar'),
  processing('processing', 'Diproses'),
  cancelRequested('cancel_requested', 'Ajuan Batal'),
  inDelivery('in_delivery', 'Dikirim / Siap Diambil'),
  completed('completed', 'Selesai'),
  cancelled('cancelled', 'Dibatalkan');

  const AdminOrderTab(this.apiValue, this.label);
  final String apiValue;
  final String label;
}

enum OwnerCancellationTab {
  pending('pending', 'Menunggu Keputusan'),
  approvedRefundPending('approved_refund_pending', 'Menunggu Refund'),
  refundCompleted('refund_completed', 'Refund Selesai'),
  all('all', 'Semua');

  const OwnerCancellationTab(this.apiValue, this.label);
  final String apiValue;
  final String label;
}

class PaginatedOrdersResult extends Equatable {
  const PaginatedOrdersResult({
    required this.items,
    required this.page,
    required this.perPage,
    required this.total,
    required this.totalPages,
  });

  final List<OrderSummary> items;
  final int page;
  final int perPage;
  final int total;
  final int totalPages;

  bool get hasMore => page < totalPages;

  @override
  List<Object?> get props => [items, page, perPage, total, totalPages];
}

class BuyAgainAddedItem extends Equatable {
  const BuyAgainAddedItem({
    required this.productId,
    required this.productName,
    required this.quantityRequested,
    required this.quantityAdded,
    required this.cartQuantity,
    required this.capped,
  });

  final int productId;
  final String productName;
  final int quantityRequested;
  final int quantityAdded;
  final int cartQuantity;
  final bool capped;

  @override
  List<Object?> get props => [
        productId,
        productName,
        quantityRequested,
        quantityAdded,
        cartQuantity,
        capped,
      ];
}

class BuyAgainSkippedItem extends Equatable {
  const BuyAgainSkippedItem({
    required this.productId,
    required this.productName,
    required this.quantityRequested,
    required this.reasonCode,
    required this.reason,
  });

  final int productId;
  final String productName;
  final int quantityRequested;
  final String reasonCode;
  final String reason;

  @override
  List<Object?> get props => [
        productId,
        productName,
        quantityRequested,
        reasonCode,
        reason,
      ];
}

class BuyAgainResult extends Equatable {
  const BuyAgainResult({
    required this.addedItems,
    required this.skippedItems,
    required this.cart,
  });

  final List<BuyAgainAddedItem> addedItems;
  final List<BuyAgainSkippedItem> skippedItems;
  final CartSummary cart;

  @override
  List<Object?> get props => [addedItems, skippedItems, cart];
}
