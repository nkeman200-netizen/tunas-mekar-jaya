import 'package:equatable/equatable.dart';

/// Peran RBAC resmi Tunas Mekar Jaya untuk pengguna terautentikasi.
enum AuthUserRole {
  customer,
  staff,
  owner;

  static AuthUserRole fromApiValue(String raw) {
    switch (raw) {
      case 'customer':
        return AuthUserRole.customer;
      case 'staff':
        return AuthUserRole.staff;
      case 'owner':
        return AuthUserRole.owner;
      default:
        throw FormatException('Peran pengguna tidak dikenali: $raw');
    }
  }
}

/// Entitas profil pengguna aktif ter-sanitasi dari `/api/v1/auth/*`.
class AuthUser extends Equatable {
  const AuthUser({
    required this.id,
    required this.name,
    required this.email,
    required this.role,
    required this.isActive,
    required this.createdAt,
    this.phone,
  });

  final int id;
  final String name;
  final String email;
  final String? phone;
  final AuthUserRole role;
  final bool isActive;
  final String createdAt;

  bool get isAdmin => role == AuthUserRole.staff || role == AuthUserRole.owner;

  @override
  List<Object?> get props => [id, name, email, phone, role, isActive, createdAt];
}
