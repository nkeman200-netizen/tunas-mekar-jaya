import 'package:equatable/equatable.dart';

class StoreSettings extends Equatable {
  const StoreSettings({
    required this.id,
    required this.storeName,
    required this.originProvinceId,
    required this.originCityId,
    required this.originSubdistrictId,
    required this.originLabel,
    required this.protectivePackagingFee,
    required this.whatsappNumber,
    required this.storeAddress,
    required this.updatedAt,
  });

  final int id;
  final String storeName;
  final int? originProvinceId;
  final int? originCityId;
  final int? originSubdistrictId;
  final String? originLabel;
  final int protectivePackagingFee;
  final String whatsappNumber;
  final String storeAddress;
  final String updatedAt;

  @override
  List<Object?> get props => [
        id,
        storeName,
        originProvinceId,
        originCityId,
        originSubdistrictId,
        originLabel,
        protectivePackagingFee,
        whatsappNumber,
        storeAddress,
        updatedAt,
      ];
}

class UpdateStoreSettingsInput extends Equatable {
  const UpdateStoreSettingsInput({
    required this.storeName,
    required this.originProvinceId,
    required this.originCityId,
    required this.originSubdistrictId,
    required this.originLabel,
    required this.protectivePackagingFee,
    required this.whatsappNumber,
    required this.storeAddress,
  });

  final String storeName;
  final int? originProvinceId;
  final int? originCityId;
  final int? originSubdistrictId;
  final String? originLabel;
  final int protectivePackagingFee;
  final String whatsappNumber;
  final String storeAddress;

  Map<String, dynamic> toJson() => {
        'store_name': storeName.trim(),
        'origin_province_id': originProvinceId,
        'origin_city_id': originCityId,
        'origin_subdistrict_id': originSubdistrictId,
        'origin_label': originLabel?.trim().isEmpty ?? true ? null : originLabel!.trim(),
        'protective_packaging_fee': protectivePackagingFee,
        'whatsapp_number': whatsappNumber.trim(),
        'store_address': storeAddress.trim(),
      };

  @override
  List<Object?> get props => [
        storeName,
        originProvinceId,
        originCityId,
        originSubdistrictId,
        originLabel,
        protectivePackagingFee,
        whatsappNumber,
        storeAddress,
      ];
}
