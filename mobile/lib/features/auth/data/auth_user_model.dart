import 'package:tunas_mekar_jaya/features/auth/domain/auth_user.dart';

/// DTO `UserProfile` sinkron 100% terhadap `docs/api/openapi.json`.
class AuthUserModel extends AuthUser {
  const AuthUserModel({
    required super.id,
    required super.name,
    required super.email,
    required super.role,
    required super.isActive,
    required super.createdAt,
    super.phone,
  });

  factory AuthUserModel.fromJson(Map<String, dynamic> json) {
    final id = json['id'];
    final name = json['name'];
    final email = json['email'];
    final phone = json['phone'];
    final rawRole = json['role'];
    final isActive = json['is_active'];
    final createdAt = json['created_at'];

    if (id is! int ||
        name is! String ||
        email is! String ||
        rawRole is! String ||
        isActive is! bool ||
        createdAt is! String) {
      throw const FormatException('Payload UserProfile tidak sesuai skema OpenAPI.');
    }

    if (phone != null && phone is! String) {
      throw const FormatException('Field phone pada UserProfile harus String atau null.');
    }

    return AuthUserModel(
      id: id,
      name: name,
      email: email,
      phone: phone as String?,
      role: AuthUserRole.fromApiValue(rawRole),
      isActive: isActive,
      createdAt: createdAt,
    );
  }
}
