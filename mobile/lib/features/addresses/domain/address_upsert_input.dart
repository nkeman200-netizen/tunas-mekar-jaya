import 'package:equatable/equatable.dart';

class AddressUpsertInput extends Equatable {
  const AddressUpsertInput({
    required this.recipientName,
    required this.recipientPhone,
    required this.provinceId,
    required this.cityId,
    required this.subdistrictId,
    required this.fullAddress,
    this.label,
    this.postalCode,
    this.handlingNotes,
    this.isDefault,
  });

  final String? label;
  final String recipientName;
  final String recipientPhone;
  final int provinceId;
  final int cityId;
  final int subdistrictId;
  final String? postalCode;
  final String fullAddress;
  final String? handlingNotes;
  final bool? isDefault;

  static String? _nullableTrim(String? raw) {
    if (raw == null) {
      return null;
    }
    final trimmed = raw.trim();
    return trimmed.isEmpty ? null : trimmed;
  }

  Map<String, dynamic> toJson() {
    return {
      'label': _nullableTrim(label),
      'recipient_name': recipientName.trim(),
      'recipient_phone': recipientPhone.trim(),
      'province_id': provinceId,
      'city_id': cityId,
      'subdistrict_id': subdistrictId,
      'postal_code': _nullableTrim(postalCode),
      'full_address': fullAddress.trim(),
      'handling_notes': _nullableTrim(handlingNotes),
      if (isDefault != null) 'is_default': isDefault,
    };
  }

  @override
  List<Object?> get props => [
        label,
        recipientName,
        recipientPhone,
        provinceId,
        cityId,
        subdistrictId,
        postalCode,
        fullAddress,
        handlingNotes,
        isDefault,
      ];
}
