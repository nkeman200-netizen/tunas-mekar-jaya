import 'package:equatable/equatable.dart';

class AdminStaffUser extends Equatable {
  const AdminStaffUser({
    required this.id,
    required this.name,
    required this.email,
    required this.phone,
    required this.role,
    required this.isActive,
    required this.createdAt,
    required this.updatedAt,
  });

  final int id;
  final String name;
  final String email;
  final String? phone;
  final String role;
  final bool isActive;
  final String createdAt;
  final String updatedAt;

  @override
  List<Object?> get props => [
        id,
        name,
        email,
        phone,
        role,
        isActive,
        createdAt,
        updatedAt,
      ];
}

class AdminPaginatedStaff extends Equatable {
  const AdminPaginatedStaff({
    required this.items,
    required this.page,
    required this.perPage,
    required this.total,
    required this.totalPages,
  });

  final List<AdminStaffUser> items;
  final int page;
  final int perPage;
  final int total;
  final int totalPages;

  @override
  List<Object?> get props => [items, page, perPage, total, totalPages];
}
