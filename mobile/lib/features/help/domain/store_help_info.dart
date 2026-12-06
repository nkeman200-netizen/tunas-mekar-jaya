import 'package:equatable/equatable.dart';

class StoreHelpInfo extends Equatable {
  const StoreHelpInfo({
    required this.storeName,
    required this.whatsappNumber,
    required this.whatsappUrl,
    required this.storeAddress,
  });

  final String storeName;
  final String whatsappNumber;
  final String whatsappUrl;
  final String storeAddress;

  @override
  List<Object?> get props => [storeName, whatsappNumber, whatsappUrl, storeAddress];
}
