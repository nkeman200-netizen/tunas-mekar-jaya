import 'package:tunas_mekar_jaya/features/help/domain/store_help_info.dart';

class StoreHelpModel extends StoreHelpInfo {
  const StoreHelpModel({
    required super.storeName,
    required super.whatsappNumber,
    required super.whatsappUrl,
    required super.storeAddress,
  });

  factory StoreHelpModel.fromJson(Map<String, dynamic> json) {
    final storeName = json['store_name'];
    final whatsappNumber = json['whatsapp_number'];
    final whatsappUrl = json['whatsapp_url'];
    final storeAddress = json['store_address'];

    if (storeName is! String ||
        whatsappNumber is! String ||
        whatsappUrl is! String ||
        storeAddress is! String) {
      throw const FormatException('Payload StoreHelpData tidak sesuai skema OpenAPI.');
    }

    return StoreHelpModel(
      storeName: storeName,
      whatsappNumber: whatsappNumber,
      whatsappUrl: whatsappUrl,
      storeAddress: storeAddress,
    );
  }
}
