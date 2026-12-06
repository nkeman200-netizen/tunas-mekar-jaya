import 'package:equatable/equatable.dart';

class UserAddress extends Equatable {
  const UserAddress({
    required this.id,
    required this.recipientName,
    required this.recipientPhone,
    required this.provinceId,
    required this.provinceName,
    required this.cityId,
    required this.cityName,
    required this.subdistrictId,
    required this.subdistrictName,
    required this.fullAddress,
    required this.isDefault,
    required this.createdAt,
    required this.updatedAt,
    this.label,
    this.postalCode,
    this.handlingNotes,
  });

  final int id;
  final String? label;
  final String recipientName;
  final String recipientPhone;
  final int provinceId;
  final String provinceName;
  final int cityId;
  final String cityName;
  final int subdistrictId;
  final String subdistrictName;
  final String? postalCode;
  final String fullAddress;
  final String? handlingNotes;
  final bool isDefault;
  final String createdAt;
  final String updatedAt;

  String get regionSummary => '$subdistrictName, $cityName, $provinceName';

  @override
  List<Object?> get props => [
        id,
        label,
        recipientName,
        recipientPhone,
        provinceId,
        provinceName,
        cityId,
        cityName,
        subdistrictId,
        subdistrictName,
        postalCode,
        fullAddress,
        handlingNotes,
        isDefault,
        createdAt,
        updatedAt,
      ];
}
