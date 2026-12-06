import 'package:equatable/equatable.dart';

enum PickedImageOrigin { camera, gallery }

class PickedImageFile extends Equatable {
  const PickedImageFile({
    required this.path,
    required this.name,
    this.sizeBytes,
  });

  final String path;
  final String name;
  final int? sizeBytes;

  @override
  List<Object?> get props => [path, name, sizeBytes];
}

abstract class ProductImagePickerService {
  Future<PickedImageFile?> pickImage(PickedImageOrigin origin);
}
