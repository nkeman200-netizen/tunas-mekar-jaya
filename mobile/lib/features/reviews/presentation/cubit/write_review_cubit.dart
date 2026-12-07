import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:tunas_mekar_jaya/core/error/api_result.dart';
import 'package:tunas_mekar_jaya/core/error/app_failure.dart';
import 'package:tunas_mekar_jaya/features/reviews/domain/review_photo_picker_service.dart';
import 'package:tunas_mekar_jaya/features/reviews/domain/reviews_entities.dart';
import 'package:tunas_mekar_jaya/features/reviews/domain/reviews_repository.dart';

class WriteReviewState extends Equatable {
  const WriteReviewState({
    this.rating = 0,
    this.comment = '',
    this.photos = const [],
    this.isPickingPhoto = false,
    this.isSubmitting = false,
    this.validationError,
    this.submitFailure,
    this.submittedReview,
  });

  final int rating;
  final String comment;
  final List<PickedReviewPhoto> photos;
  final bool isPickingPhoto;
  final bool isSubmitting;
  final String? validationError;
  final AppFailure? submitFailure;
  final OrderItemReview? submittedReview;

  WriteReviewState copyWith({
    int? rating,
    String? comment,
    List<PickedReviewPhoto>? photos,
    bool? isPickingPhoto,
    bool? isSubmitting,
    String? validationError,
    bool clearValidationError = false,
    AppFailure? submitFailure,
    bool clearSubmitFailure = false,
    OrderItemReview? submittedReview,
  }) {
    return WriteReviewState(
      rating: rating ?? this.rating,
      comment: comment ?? this.comment,
      photos: photos ?? this.photos,
      isPickingPhoto: isPickingPhoto ?? this.isPickingPhoto,
      isSubmitting: isSubmitting ?? this.isSubmitting,
      validationError: clearValidationError
          ? null
          : (validationError ?? this.validationError),
      submitFailure:
          clearSubmitFailure ? null : (submitFailure ?? this.submitFailure),
      submittedReview: submittedReview ?? this.submittedReview,
    );
  }

  @override
  List<Object?> get props => [
        rating,
        comment,
        photos,
        isPickingPhoto,
        isSubmitting,
        validationError,
        submitFailure,
        submittedReview,
      ];
}

class WriteReviewCubit extends Cubit<WriteReviewState> {
  WriteReviewCubit({
    required this.repository,
    required this.photoPicker,
    required this.orderId,
    required this.orderItemId,
  }) : super(const WriteReviewState());

  static const int maxPhotos = 3;
  static const int maxPhotoBytes = 2097152; // 2 MB
  static const int maxCommentLength = 1000;
  static const Set<String> _allowedExtensions = {'jpg', 'jpeg', 'png', 'webp'};

  final ReviewsRepository repository;
  final ReviewPhotoPickerService photoPicker;
  final int orderId;
  final int orderItemId;

  void setRating(int rating) {
    if (isClosed || state.isSubmitting) return;
    final clamped = rating.clamp(1, 5);
    emit(
      state.copyWith(
        rating: clamped,
        clearValidationError: true,
        clearSubmitFailure: true,
      ),
    );
  }

  void setComment(String value) {
    if (isClosed || state.isSubmitting) return;
    emit(
      state.copyWith(
        comment: value,
        clearValidationError: true,
        clearSubmitFailure: true,
      ),
    );
  }

  Future<void> pickPhoto(ReviewPhotoOrigin origin) async {
    if (isClosed || state.isPickingPhoto || state.isSubmitting) return;
    if (state.photos.length >= maxPhotos) {
      emit(
        state.copyWith(
          validationError: 'Maksimal 3 foto testimoni per ulasan.',
        ),
      );
      return;
    }

    emit(
      state.copyWith(
        isPickingPhoto: true,
        clearValidationError: true,
        clearSubmitFailure: true,
      ),
    );

    final picked = await photoPicker.pickPhoto(origin);
    if (isClosed) return;
    if (picked == null) {
      emit(state.copyWith(isPickingPhoto: false));
      return;
    }

    final dotIdx = picked.name.lastIndexOf('.');
    final ext = dotIdx >= 0 ? picked.name.substring(dotIdx + 1).toLowerCase() : '';
    if (!_allowedExtensions.contains(ext)) {
      emit(
        state.copyWith(
          isPickingPhoto: false,
          validationError: 'Format foto harus JPG, PNG, atau WebP.',
        ),
      );
      return;
    }

    if (picked.sizeBytes <= 0 || picked.sizeBytes > maxPhotoBytes) {
      emit(
        state.copyWith(
          isPickingPhoto: false,
          validationError: 'Ukuran foto harus antara 1 byte hingga 2 MB.',
        ),
      );
      return;
    }

    emit(
      state.copyWith(
        isPickingPhoto: false,
        photos: [...state.photos, picked],
      ),
    );
  }

  void removePhotoAt(int index) {
    if (isClosed || state.isSubmitting) return;
    if (index < 0 || index >= state.photos.length) return;
    final updated = List<PickedReviewPhoto>.from(state.photos)..removeAt(index);
    emit(
      state.copyWith(
        photos: updated,
        clearValidationError: true,
      ),
    );
  }

  Future<void> submit() async {
    if (isClosed || state.isSubmitting) return;
    if (state.rating < 1 || state.rating > 5) {
      emit(
        state.copyWith(
          validationError: 'Pilih rating bintang 1 hingga 5 terlebih dahulu.',
        ),
      );
      return;
    }

    final trimmedComment = state.comment.trim();
    if (trimmedComment.length > maxCommentLength) {
      emit(
        state.copyWith(
          validationError: 'Komentar maksimal $maxCommentLength karakter.',
        ),
      );
      return;
    }

    if (state.photos.length > maxPhotos) {
      emit(
        state.copyWith(
          validationError: 'Maksimal $maxPhotos foto testimoni per ulasan.',
        ),
      );
      return;
    }

    emit(
      state.copyWith(
        isSubmitting: true,
        clearValidationError: true,
        clearSubmitFailure: true,
      ),
    );

    final res = await repository.submitOrderItemReview(
      orderId: orderId,
      orderItemId: orderItemId,
      rating: state.rating,
      comment: trimmedComment.isEmpty ? null : trimmedComment,
      photos: state.photos,
    );
    if (isClosed) return;

    switch (res) {
      case ApiSuccess<OrderItemReview>(:final data):
        emit(
          state.copyWith(
            isSubmitting: false,
            submittedReview: data,
          ),
        );
      case ApiError<OrderItemReview>(:final failure):
        emit(
          state.copyWith(
            isSubmitting: false,
            submitFailure: failure,
          ),
        );
    }
  }
}
