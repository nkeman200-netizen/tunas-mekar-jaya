import 'package:equatable/equatable.dart';
import 'package:tunas_mekar_jaya/core/error/app_failure.dart';
import 'package:tunas_mekar_jaya/features/cart_checkout/domain/cart_checkout_entities.dart';

enum CartStatus { initial, loading, loaded, failure }

class CartState extends Equatable {
  const CartState({
    this.status = CartStatus.initial,
    this.cart = CartSummary.empty,
    this.selectedIds = const {},
    this.updatingItemIds = const {},
    this.isAdding = false,
    this.loadFailure,
    this.actionFailure,
    this.actionNotice,
  });

  final CartStatus status;
  final CartSummary cart;
  final Set<int> selectedIds;
  final Set<int> updatingItemIds;
  final bool isAdding;
  final AppFailure? loadFailure;
  final AppFailure? actionFailure;
  final String? actionNotice;

  int get totalBadgeQuantity => cart.totalQuantity;

  List<CartItem> get selectedAvailableItems => cart.items
      .where((item) => item.isAvailable && selectedIds.contains(item.id))
      .toList(growable: false);

  int get selectedSubtotal => selectedAvailableItems.fold(
        0,
        (sum, item) => sum + item.lineSubtotal,
      );

  int get selectedUnitCount => selectedAvailableItems.fold(
        0,
        (sum, item) => sum + item.quantity,
      );

  bool get isAllAvailableSelected {
    final available = cart.items.where((e) => e.isAvailable).toList();
    if (available.isEmpty) {
      return false;
    }
    return available.every((e) => selectedIds.contains(e.id));
  }

  CartState copyWith({
    CartStatus? status,
    CartSummary? cart,
    Set<int>? selectedIds,
    Set<int>? updatingItemIds,
    bool? isAdding,
    AppFailure? loadFailure,
    bool clearLoadFailure = false,
    AppFailure? actionFailure,
    bool clearActionFailure = false,
    String? actionNotice,
    bool clearActionNotice = false,
  }) {
    return CartState(
      status: status ?? this.status,
      cart: cart ?? this.cart,
      selectedIds: selectedIds ?? this.selectedIds,
      updatingItemIds: updatingItemIds ?? this.updatingItemIds,
      isAdding: isAdding ?? this.isAdding,
      loadFailure: clearLoadFailure ? null : (loadFailure ?? this.loadFailure),
      actionFailure:
          clearActionFailure ? null : (actionFailure ?? this.actionFailure),
      actionNotice:
          clearActionNotice ? null : (actionNotice ?? this.actionNotice),
    );
  }

  @override
  List<Object?> get props => [
        status,
        cart,
        selectedIds,
        updatingItemIds,
        isAdding,
        loadFailure,
        actionFailure,
        actionNotice,
      ];
}
