import 'package:tunas_mekar_jaya/core/error/api_result.dart';
import 'package:tunas_mekar_jaya/features/cart_checkout/domain/cart_checkout_entities.dart';
import 'package:tunas_mekar_jaya/features/orders/domain/order_tracking_entities.dart';

abstract class OrdersRepository {
  Future<ApiResult<PaginatedOrdersResult>> fetchCustomerOrders({
    CustomerOrderTab tab = CustomerOrderTab.all,
    int page = 1,
    int perPage = 20,
    String query = '',
  });

  Future<ApiResult<OrderSummary>> fetchCustomerOrderDetail(int orderId);

  Future<ApiResult<OrderSummary>> confirmReceived(int orderId);

  Future<ApiResult<BuyAgainResult>> buyAgain(int orderId);

  Future<ApiResult<PaginatedOrdersResult>> fetchAdminOrders({
    AdminOrderTab tab = AdminOrderTab.all,
    int page = 1,
    int perPage = 20,
    String query = '',
  });

  Future<ApiResult<OrderSummary>> fetchAdminOrderDetail(int orderId);

  Future<ApiResult<OrderSummary>> updateAdminOrderStatus({
    required int orderId,
    required String status,
    String? trackingNumber,
  });

  Future<ApiResult<OrderSummary>> cancelCustomerOrder({
    required int orderId,
    String? reason,
  });

  Future<ApiResult<PaginatedOrdersResult>> fetchOwnerCancellations({
    OwnerCancellationTab tab = OwnerCancellationTab.pending,
    int page = 1,
    int perPage = 20,
    String query = '',
  });

  Future<ApiResult<OrderSummary>> approveCancellation(int orderId);

  Future<ApiResult<OrderSummary>> rejectCancellation(int orderId);

  Future<ApiResult<OrderSummary>> markRefundCompleted(int orderId);
}
