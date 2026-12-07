import 'package:dio/dio.dart';
import 'package:tunas_mekar_jaya/core/error/app_failure.dart';
import 'package:tunas_mekar_jaya/features/cart_checkout/data/cart_checkout_models.dart';
import 'package:tunas_mekar_jaya/features/cart_checkout/domain/cart_checkout_entities.dart';
import 'package:tunas_mekar_jaya/features/orders/data/orders_models.dart';
import 'package:tunas_mekar_jaya/features/orders/domain/order_tracking_entities.dart';

class OrdersRemoteDatasource {
  const OrdersRemoteDatasource(this._dio);

  final Dio _dio;

  static const int maxSearchLength = 100;

  Future<PaginatedOrdersResult> fetchCustomerOrders({
    CustomerOrderTab tab = CustomerOrderTab.all,
    int page = 1,
    int perPage = 20,
    String query = '',
  }) async {
    final res = await _dio.get<dynamic>(
      '/orders',
      queryParameters: _buildListQuery(
        tab: tab.apiValue,
        page: page,
        perPage: perPage,
        query: query,
      ),
    );
    return PaginatedOrdersResultModel.fromJson(_extractRootMap(res.data));
  }

  Future<OrderSummary> fetchCustomerOrderDetail(int orderId) async {
    final res = await _dio.get<dynamic>('/orders/$orderId');
    return OrderModel.fromJson(_extractDataMap(res.data));
  }

  Future<OrderSummary> confirmReceived(int orderId) async {
    final res = await _dio.post<dynamic>('/orders/$orderId/confirm-received');
    return OrderModel.fromJson(_extractDataMap(res.data));
  }

  Future<BuyAgainResult> buyAgain(int orderId) async {
    final res = await _dio.post<dynamic>('/orders/$orderId/buy-again');
    return BuyAgainResultModel.fromJson(_extractDataMap(res.data));
  }

  Future<PaginatedOrdersResult> fetchAdminOrders({
    AdminOrderTab tab = AdminOrderTab.all,
    int page = 1,
    int perPage = 20,
    String query = '',
  }) async {
    final res = await _dio.get<dynamic>(
      '/admin/orders',
      queryParameters: _buildListQuery(
        tab: tab.apiValue,
        page: page,
        perPage: perPage,
        query: query,
      ),
    );
    return PaginatedOrdersResultModel.fromJson(_extractRootMap(res.data));
  }

  Future<OrderSummary> fetchAdminOrderDetail(int orderId) async {
    final res = await _dio.get<dynamic>('/admin/orders/$orderId');
    return OrderModel.fromJson(_extractDataMap(res.data));
  }

  Future<OrderSummary> updateAdminOrderStatus({
    required int orderId,
    required String status,
    String? trackingNumber,
  }) async {
    final body = <String, dynamic>{'status': status};
    if (status == 'shipped' && trackingNumber != null) {
      body['tracking_number'] = trackingNumber.trim();
    }

    final res = await _dio.patch<dynamic>(
      '/admin/orders/$orderId/status',
      data: body,
    );
    return OrderModel.fromJson(_extractDataMap(res.data));
  }

  Future<OrderSummary> cancelCustomerOrder({
    required int orderId,
    String? reason,
  }) async {
    final trimmed = reason?.trim();
    final body = <String, dynamic>{
      if (trimmed != null && trimmed.isNotEmpty) 'reason': trimmed,
    };
    final res = await _dio.post<dynamic>(
      '/orders/$orderId/cancel',
      data: body,
    );
    return OrderModel.fromJson(_extractDataMap(res.data));
  }

  Future<PaginatedOrdersResult> fetchOwnerCancellations({
    OwnerCancellationTab tab = OwnerCancellationTab.pending,
    int page = 1,
    int perPage = 20,
    String query = '',
  }) async {
    final res = await _dio.get<dynamic>(
      '/admin/owner/cancellations',
      queryParameters: _buildListQuery(
        tab: tab.apiValue,
        page: page,
        perPage: perPage,
        query: query,
      ),
    );
    return PaginatedOrdersResultModel.fromJson(_extractRootMap(res.data));
  }

  Future<OrderSummary> approveCancellation(int orderId) async {
    final res = await _dio.post<dynamic>(
      '/admin/owner/cancellations/$orderId/approve',
      data: <String, dynamic>{},
    );
    return OrderModel.fromJson(_extractDataMap(res.data));
  }

  Future<OrderSummary> rejectCancellation(int orderId) async {
    final res = await _dio.post<dynamic>(
      '/admin/owner/cancellations/$orderId/reject',
      data: <String, dynamic>{},
    );
    return OrderModel.fromJson(_extractDataMap(res.data));
  }

  Future<OrderSummary> markRefundCompleted(int orderId) async {
    final res = await _dio.patch<dynamic>(
      '/admin/owner/cancellations/$orderId/refund',
      data: const <String, dynamic>{'refund_status': 'completed'},
    );
    return OrderModel.fromJson(_extractDataMap(res.data));
  }

  Map<String, dynamic> _buildListQuery({
    required String tab,
    required int page,
    required int perPage,
    required String query,
  }) {
    final trimmed = query.trim();
    final safeQuery = trimmed.length > maxSearchLength
        ? trimmed.substring(0, maxSearchLength)
        : trimmed;
    return <String, dynamic>{
      'tab': tab,
      'page': page,
      'per_page': perPage,
      if (safeQuery.isNotEmpty) 'q': safeQuery,
    };
  }

  Map<String, dynamic> _extractRootMap(dynamic payload) {
    if (payload is! Map<String, dynamic>) {
      throw const ServerFailure(
        code: 'INVALID_RESPONSE',
        message: 'Format respons server pesanan tidak valid.',
      );
    }
    return payload;
  }

  Map<String, dynamic> _extractDataMap(dynamic payload) {
    final root = _extractRootMap(payload);
    final data = root['data'];
    if (data is! Map<String, dynamic>) {
      throw const ServerFailure(
        code: 'INVALID_RESPONSE',
        message: 'Data pesanan tidak valid.',
      );
    }
    return data;
  }
}
