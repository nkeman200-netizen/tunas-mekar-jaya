import 'package:equatable/equatable.dart';

class RegionItem extends Equatable {
  const RegionItem({
    required this.id,
    required this.name,
  });

  final int id;
  final String name;

  @override
  List<Object?> get props => [id, name];
}
