import 'package:equatable/equatable.dart';

enum SalesReportPeriod {
  today('today', 'Hari Ini'),
  last7Days('7d', '7 Hari'),
  last30Days('30d', '30 Hari'),
  thisMonth('month', 'Bulan Ini'),
  custom('custom', 'Pilih Tanggal');

  const SalesReportPeriod(this.apiValue, this.label);

  final String apiValue;
  final String label;

  static SalesReportPeriod fromApi(String? raw) {
    for (final v in values) {
      if (v.apiValue == raw) {
        return v;
      }
    }
    return SalesReportPeriod.last30Days;
  }
}

class OwnerSalesReportSummary extends Equatable {
  const OwnerSalesReportSummary({
    required this.totalGrossRevenue,
    required this.totalNetRevenue,
    required this.refundedOrCancelledAmount,
    required this.pendingRefundAmount,
    required this.completedRefundAmount,
    required this.cancelRequestedAmount,
    required this.paidOrdersCount,
    required this.netOrdersCount,
    required this.completedOrdersCount,
    required this.inProgressOrdersCount,
    required this.cancelRequestedOrdersCount,
    required this.cancelledOrRefundedOrdersCount,
    required this.averageOrderValue,
    required this.totalProductSubtotal,
    required this.totalShippingCost,
    required this.totalProtectivePackagingFee,
    required this.totalVoucherDiscount,
    required this.expeditionOrdersCount,
    required this.pickupOrdersCount,
  });

  final int totalGrossRevenue;
  final int totalNetRevenue;
  final int refundedOrCancelledAmount;
  final int pendingRefundAmount;
  final int completedRefundAmount;
  final int cancelRequestedAmount;
  final int paidOrdersCount;
  final int netOrdersCount;
  final int completedOrdersCount;
  final int inProgressOrdersCount;
  final int cancelRequestedOrdersCount;
  final int cancelledOrRefundedOrdersCount;
  final int averageOrderValue;
  final int totalProductSubtotal;
  final int totalShippingCost;
  final int totalProtectivePackagingFee;
  final int totalVoucherDiscount;
  final int expeditionOrdersCount;
  final int pickupOrdersCount;

  @override
  List<Object?> get props => [
        totalGrossRevenue,
        totalNetRevenue,
        refundedOrCancelledAmount,
        pendingRefundAmount,
        completedRefundAmount,
        cancelRequestedAmount,
        paidOrdersCount,
        netOrdersCount,
        completedOrdersCount,
        inProgressOrdersCount,
        cancelRequestedOrdersCount,
        cancelledOrRefundedOrdersCount,
        averageOrderValue,
        totalProductSubtotal,
        totalShippingCost,
        totalProtectivePackagingFee,
        totalVoucherDiscount,
        expeditionOrdersCount,
        pickupOrdersCount,
      ];
}

class TopSellingProductItem extends Equatable {
  const TopSellingProductItem({
    required this.productId,
    required this.productName,
    required this.productSlug,
    required this.totalQuantity,
    required this.totalRevenue,
    required this.ordersCount,
  });

  final int productId;
  final String productName;
  final String productSlug;
  final int totalQuantity;
  final int totalRevenue;
  final int ordersCount;

  @override
  List<Object?> get props => [
        productId,
        productName,
        productSlug,
        totalQuantity,
        totalRevenue,
        ordersCount,
      ];
}

class DailySalesTrendItem extends Equatable {
  const DailySalesTrendItem({
    required this.date,
    required this.ordersCount,
    required this.netRevenue,
  });

  final String date;
  final int ordersCount;
  final int netRevenue;

  @override
  List<Object?> get props => [date, ordersCount, netRevenue];
}

class OwnerSalesReport extends Equatable {
  const OwnerSalesReport({
    required this.period,
    required this.startDate,
    required this.endDate,
    required this.timezone,
    required this.currency,
    required this.summary,
    required this.topProducts,
    required this.dailyBreakdown,
  });

  final SalesReportPeriod period;
  final String startDate;
  final String endDate;
  final String timezone;
  final String currency;
  final OwnerSalesReportSummary summary;
  final List<TopSellingProductItem> topProducts;
  final List<DailySalesTrendItem> dailyBreakdown;

  @override
  List<Object?> get props => [
        period,
        startDate,
        endDate,
        timezone,
        currency,
        summary,
        topProducts,
        dailyBreakdown,
      ];
}
