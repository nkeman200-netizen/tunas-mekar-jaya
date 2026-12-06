import 'package:equatable/equatable.dart';

class AdminCategory extends Equatable {
  const AdminCategory({
    required this.id,
    required this.name,
    required this.slug,
    required this.isActive,
    required this.productCount,
    required this.archivedProductCount,
    this.description,
  });

  final int id;
  final String name;
  final String slug;
  final String? description;
  final bool isActive;
  final int productCount;
  final int archivedProductCount;

  @override
  List<Object?> get props => [
        id,
        name,
        slug,
        description,
        isActive,
        productCount,
        archivedProductCount,
      ];
}
