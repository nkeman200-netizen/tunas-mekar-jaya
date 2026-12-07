import 'package:equatable/equatable.dart';

enum ReviewPhotoOrigin { gallery, camera }

class PickedReviewPhoto extends Equatable {
  const PickedReviewPhoto({
    required this.path,
    required this.name,
    required this.sizeBytes,
  });

  final String path;
  final String name;
  final int sizeBytes;

  @override
  List<Object?> get props => [path, name, sizeBytes];
}

abstract class ReviewPhotoPickerService {
  Future<PickedReviewPhoto?> pickPhoto(ReviewPhotoOrigin origin);
}
