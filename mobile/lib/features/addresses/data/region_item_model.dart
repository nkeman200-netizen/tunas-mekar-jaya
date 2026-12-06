import 'package:tunas_mekar_jaya/features/addresses/domain/region_item.dart';

class RegionItemModel extends RegionItem {
  const RegionItemModel({
    required super.id,
    required super.name,
  });

  factory RegionItemModel.fromJson(Map<String, dynamic> json) {
    final id = json['id'];
    final name = json['name'];
    if (id is! int || name is! String) {
      throw const FormatException('Payload RegionItem tidak sesuai skema OpenAPI.');
    }
    return RegionItemModel(id: id, name: name);
  }
}
