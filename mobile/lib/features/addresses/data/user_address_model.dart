import 'package:tunas_mekar_jaya/features/addresses/domain/user_address.dart';

class UserAddressModel extends UserAddress {
  const UserAddressModel({
    required super.id,
    required super.recipientName,
    required super.recipientPhone,
    required super.provinceId,
    required super.provinceName,
    required super.cityId,
    required super.cityName,
    required super.subdistrictId,
    required super.subdistrictName,
    required super.fullAddress,
    required super.isDefault,
    required super.createdAt,
    required super.updatedAt,
    super.label,
    super.postalCode,
    super.handlingNotes,
  });

  factory UserAddressModel.fromJson(Map<String, dynamic> json) {
    final id = json['id'];
    final label = json['label'];
    final recipientName = json['recipient_name'];
    final recipientPhone = json['recipient_phone'];
    final provinceId = json['province_id'];
    final provinceName = json['province_name'];
    final cityId = json['city_id'];
    final cityName = json['city_name'];
    final subdistrictId = json['subdistrict_id'];
    final subdistrictName = json['subdistrict_name'];
    final postalCode = json['postal_code'];
    final fullAddress = json['full_address'];
    final handlingNotes = json['handling_notes'];
    final isDefault = json['is_default'];
    final createdAt = json['created_at'];
    final updatedAt = json['updated_at'];

    if (id is! int ||
        recipientName is! String ||
        recipientPhone is! String ||
        provinceId is! int ||
        provinceName is! String ||
        cityId is! int ||
        cityName is! String ||
        subdistrictId is! int ||
        subdistrictName is! String ||
        fullAddress is! String ||
        isDefault is! bool ||
        createdAt is! String ||
        updatedAt is! String) {
      throw const FormatException('Payload UserAddress tidak sesuai skema OpenAPI.');
    }

    if ((label != null && label is! String) ||
        (postalCode != null && postalCode is! String) ||
        (handlingNotes != null && handlingNotes is! String)) {
      throw const FormatException('Field opsional UserAddress harus String atau null.');
    }

    return UserAddressModel(
      id: id,
      label: label as String?,
      recipientName: recipientName,
      recipientPhone: recipientPhone,
      provinceId: provinceId,
      provinceName: provinceName,
      cityId: cityId,
      cityName: cityName,
      subdistrictId: subdistrictId,
      subdistrictName: subdistrictName,
      postalCode: postalCode as String?,
      fullAddress: fullAddress,
      handlingNotes: handlingNotes as String?,
      isDefault: isDefault,
      createdAt: createdAt,
      updatedAt: updatedAt,
    );
  }
}
