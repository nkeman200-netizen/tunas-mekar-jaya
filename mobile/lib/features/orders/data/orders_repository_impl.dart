import 'package:tunas_mekar_jaya/core/error/api_result.dart';
import 'package:tunas_mekar_jaya/features/cart_checkout/domain/cart_checkout_entities.dart';
import 'package:tunas_mekar_jaya/features/orders/data/orders_remote_datasource.dart';
import 'package:tunas_mekar_jaya/features/orders/domain/order_tracking_entities.dart';
import 'package:tunas_mekar_jaya/features/orders/domain/orders_repository.dart';

class OrdersRepositoryImpl implements OrdersRepository {
  const OrdersRepositoryImpl(this._remote);

  final OrdersRemoteDatasource _remote;

  @override
  Future<ApiResult<PaginatedOrdersResult>> fetchCustomerOrders({
    CustomerOrderTab tab = CustomerOrderTab.all,
    int page = 1,
    int perPage = 20,
    String query = '',
  }) =>
      guardApiCall(
        () => _remote.fetchCustomerOrders(
          tab: tab,
          page: page,
          perPage: perPage,
          query: query,
        ),
      );

  @override
  Future<ApiResult<OrderSummary>> fetchCustomerOrderDetail(int orderId) =>
      guardApiCall(() => _remote.fetchCustomerOrderDetail(orderId));

  @override
  Future<ApiResult<OrderSummary>> confirmReceived(int orderId) =>
      guardApiCall(() => _remote.confirmReceived(orderId));

  @override
  Future<ApiResult<BuyAgainResult>> buyAgain(int orderId) =>
      guardApiCall(() => _remote.buyAgain(orderId));

  @override
  Future<ApiResult<PaginatedOrdersResult>> fetchAdminOrders({
    AdminOrderTab tab = AdminOrderTab.all,
    int page = 1,
    int perPage = 20,
    String query = '',
  }) =>
      guardApiCall(
        () => _remote.fetchAdminOrders(
          tab: tab,
          page: page,
          perPage: perPage,
          query: query,
        ),
      );

  @override
  Future<ApiResult<OrderSummary>> fetchAdminOrderDetail(int orderId) =>
      guardApiCall(() => _remote.fetchAdminOrderDetail(orderId));

  @override
  Future<ApiResult<OrderSummary>> updateAdminOrderStatus({
    required int orderId,
    required String status,
    String? trackingNumber,
  }) =>
      guardApiCall(
        () => _remote.updateAdminOrderStatus(
          orderId: orderId,
          status: status,
          trackingNumber: trackingNumber,
        ),
      );

  @override
  Future<ApiResult<OrderSummary>> cancelCustomerOrder({
    required int orderId,
    String? reason,
  }) =>
      guardApiCall(
        () => _remote.cancelCustomerOrder(orderId: orderId, reason: reason),
      );

  @override
  Future<ApiResult<PaginatedOrdersResult>> fetchOwnerCancellations({
    OwnerCancellationTab tab = OwnerCancellationTab.pending,
    int page = 1,
    int perPage = 20,
    String query = '',
  }) =>
      guardApiCall(
        () => _remote.fetchOwnerCancellations(
          tab: tab,
          page: page,
          perPage: perPage,
          query: query,
        ),
      );

  @override
  Future<ApiResult<OrderSummary>> approveCancellation(int orderId) =>
      guardApiCall(() => _remote.approveCancellation(orderId));

  @override
  Future<ApiResult<OrderSummary>> rejectCancellation(int orderId) =>
      guardApiCall(() => _remote.rejectCancellation(orderId));

  @override
  Future<ApiResult<OrderSummary>> markRefundCompleted(int orderId) =>
      guardApiCall(() => _remote.markRefundCompleted(orderId));
}
