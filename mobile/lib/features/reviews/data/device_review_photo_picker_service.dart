import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';
import 'package:tunas_mekar_jaya/features/reviews/domain/review_photo_picker_service.dart';

class DeviceReviewPhotoPickerService implements ReviewPhotoPickerService {
  DeviceReviewPhotoPickerService({ImagePicker? picker})
      : _picker = picker ?? ImagePicker();

  final ImagePicker _picker;

  @override
  Future<PickedReviewPhoto?> pickPhoto(ReviewPhotoOrigin origin) async {
    try {
      final source = origin == ReviewPhotoOrigin.camera
          ? ImageSource.camera
          : ImageSource.gallery;
      final picked = await _picker.pickImage(
        source: source,
        maxWidth: 1600,
        maxHeight: 1600,
        imageQuality: 82,
      );
      if (picked == null) {
        return null;
      }
      final sizeBytes = await picked.length();
      return PickedReviewPhoto(
        path: picked.path,
        name: picked.name,
        sizeBytes: sizeBytes,
      );
    } on PlatformException {
      return null;
    } catch (_) {
      return null;
    }
  }
}
