import 'package:tunas_mekar_jaya/features/admin_reports/domain/owner_sales_report.dart';

int _i(dynamic v, [int fallback = 0]) {
  if (v is int) return v;
  if (v is num) return v.toInt();
  if (v is String) return int.tryParse(v) ?? fallback;
  return fallback;
}

class OwnerSalesReportSummaryModel extends OwnerSalesReportSummary {
  const OwnerSalesReportSummaryModel({
    required super.totalGrossRevenue,
    required super.totalNetRevenue,
    required super.refundedOrCancelledAmount,
    required super.pendingRefundAmount,
    required super.completedRefundAmount,
    required super.cancelRequestedAmount,
    required super.paidOrdersCount,
    required super.netOrdersCount,
    required super.completedOrdersCount,
    required super.inProgressOrdersCount,
    required super.cancelRequestedOrdersCount,
    required super.cancelledOrRefundedOrdersCount,
    required super.averageOrderValue,
    required super.totalProductSubtotal,
    required super.totalShippingCost,
    required super.totalProtectivePackagingFee,
    required super.totalVoucherDiscount,
    required super.expeditionOrdersCount,
    required super.pickupOrdersCount,
  });

  factory OwnerSalesReportSummaryModel.fromJson(Map<String, dynamic> j) {
    return OwnerSalesReportSummaryModel(
      totalGrossRevenue: _i(j['total_gross_revenue']),
      totalNetRevenue: _i(j['total_net_revenue']),
      refundedOrCancelledAmount: _i(j['refunded_or_cancelled_amount']),
      pendingRefundAmount: _i(j['pending_refund_amount']),
      completedRefundAmount: _i(j['completed_refund_amount']),
      cancelRequestedAmount: _i(j['cancel_requested_amount']),
      paidOrdersCount: _i(j['paid_orders_count']),
      netOrdersCount: _i(j['net_orders_count']),
      completedOrdersCount: _i(j['completed_orders_count']),
      inProgressOrdersCount: _i(j['in_progress_orders_count']),
      cancelRequestedOrdersCount: _i(j['cancel_requested_orders_count']),
      cancelledOrRefundedOrdersCount: _i(j['cancelled_or_refunded_orders_count']),
      averageOrderValue: _i(j['average_order_value']),
      totalProductSubtotal: _i(j['total_product_subtotal']),
      totalShippingCost: _i(j['total_shipping_cost']),
      totalProtectivePackagingFee: _i(j['total_protective_packaging_fee']),
      totalVoucherDiscount: _i(j['total_voucher_discount']),
      expeditionOrdersCount: _i(j['expedition_orders_count']),
      pickupOrdersCount: _i(j['pickup_orders_count']),
    );
  }
}

class TopSellingProductItemModel extends TopSellingProductItem {
  const TopSellingProductItemModel({
    required super.productId,
    required super.productName,
    required super.productSlug,
    required super.totalQuantity,
    required super.totalRevenue,
    required super.ordersCount,
  });

  factory TopSellingProductItemModel.fromJson(Map<String, dynamic> j) {
    return TopSellingProductItemModel(
      productId: _i(j['product_id']),
      productName: j['product_name']?.toString() ?? '',
      productSlug: j['product_slug']?.toString() ?? '',
      totalQuantity: _i(j['total_quantity']),
      totalRevenue: _i(j['total_revenue']),
      ordersCount: _i(j['orders_count']),
    );
  }
}

class DailySalesTrendItemModel extends DailySalesTrendItem {
  const DailySalesTrendItemModel({
    required super.date,
    required super.ordersCount,
    required super.netRevenue,
  });

  factory DailySalesTrendItemModel.fromJson(Map<String, dynamic> j) {
    return DailySalesTrendItemModel(
      date: j['date']?.toString() ?? '',
      ordersCount: _i(j['orders_count']),
      netRevenue: _i(j['net_revenue']),
    );
  }
}

class OwnerSalesReportModel extends OwnerSalesReport {
  const OwnerSalesReportModel({
    required super.period,
    required super.startDate,
    required super.endDate,
    required super.timezone,
    required super.currency,
    required super.summary,
    required super.topProducts,
    required super.dailyBreakdown,
  });

  factory OwnerSalesReportModel.fromJson(Map<String, dynamic> j) {
    final summaryMap = j['summary'] is Map<String, dynamic>
        ? j['summary'] as Map<String, dynamic>
        : const <String, dynamic>{};

    final rawTop = j['top_products'];
    final topProducts = rawTop is List
        ? rawTop
            .whereType<Map<String, dynamic>>()
            .map(TopSellingProductItemModel.fromJson)
            .toList(growable: false)
        : const <TopSellingProductItem>[];

    final rawDaily = j['daily_breakdown'];
    final dailyBreakdown = rawDaily is List
        ? rawDaily
            .whereType<Map<String, dynamic>>()
            .map(DailySalesTrendItemModel.fromJson)
            .toList(growable: false)
        : const <DailySalesTrendItem>[];

    return OwnerSalesReportModel(
      period: SalesReportPeriod.fromApi(j['period']?.toString()),
      startDate: j['start_date']?.toString() ?? '',
      endDate: j['end_date']?.toString() ?? '',
      timezone: j['timezone']?.toString() ?? 'Asia/Jakarta',
      currency: j['currency']?.toString() ?? 'IDR',
      summary: OwnerSalesReportSummaryModel.fromJson(summaryMap),
      topProducts: topProducts,
      dailyBreakdown: dailyBreakdown,
    );
  }
}
