import 'package:equatable/equatable.dart';

class AdminProductImage extends Equatable {
  const AdminProductImage({
    required this.id,
    required this.productId,
    required this.imageUrl,
    required this.isPrimary,
    required this.sortOrder,
  });

  final int id;
  final int productId;
  final String imageUrl;
  final bool isPrimary;
  final int sortOrder;

  @override
  List<Object?> get props => [id, productId, imageUrl, isPrimary, sortOrder];
}
