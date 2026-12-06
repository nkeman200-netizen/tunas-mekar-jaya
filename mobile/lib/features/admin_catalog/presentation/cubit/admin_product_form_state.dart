import 'package:equatable/equatable.dart';
import 'package:tunas_mekar_jaya/core/error/app_failure.dart';
import 'package:tunas_mekar_jaya/features/admin_catalog/domain/admin_category.dart';
import 'package:tunas_mekar_jaya/features/admin_catalog/domain/admin_product.dart';
import 'package:tunas_mekar_jaya/features/admin_catalog/domain/admin_product_image.dart';

class AdminProductFormState extends Equatable {
  const AdminProductFormState({
    this.isLoadingInitial = false,
    this.initialFailure,
    this.categories = const [],
    this.selectedCategoryId,
    this.editingProduct,
    this.images = const [],
    this.butuhKemasanProtektif = false,
    this.isActive = true,
    this.isSubmitting = false,
    this.isMutatingImage = false,
    this.submitFailure,
    this.imageFailure,
    this.savedProduct,
    this.hasImageMutation = false,
  });

  final bool isLoadingInitial;
  final AppFailure? initialFailure;
  final List<AdminCategory> categories;
  final int? selectedCategoryId;
  final AdminProduct? editingProduct;
  final List<AdminProductImage> images;
  final bool butuhKemasanProtektif;
  final bool isActive;
  final bool isSubmitting;
  final bool isMutatingImage;
  final AppFailure? submitFailure;
  final AppFailure? imageFailure;
  final AdminProduct? savedProduct;
  final bool hasImageMutation;

  bool get isArchived => editingProduct?.isArchived ?? false;
  bool get isAtMaxImages => images.length >= 5;

  AdminProductFormState copyWith({
    bool? isLoadingInitial,
    AppFailure? initialFailure,
    bool clearInitialFailure = false,
    List<AdminCategory>? categories,
    int? selectedCategoryId,
    AdminProduct? editingProduct,
    List<AdminProductImage>? images,
    bool? butuhKemasanProtektif,
    bool? isActive,
    bool? isSubmitting,
    bool? isMutatingImage,
    AppFailure? submitFailure,
    bool clearSubmitFailure = false,
    AppFailure? imageFailure,
    bool clearImageFailure = false,
    AdminProduct? savedProduct,
    bool? hasImageMutation,
  }) {
    return AdminProductFormState(
      isLoadingInitial: isLoadingInitial ?? this.isLoadingInitial,
      initialFailure:
          clearInitialFailure ? null : (initialFailure ?? this.initialFailure),
      categories: categories ?? this.categories,
      selectedCategoryId: selectedCategoryId ?? this.selectedCategoryId,
      editingProduct: editingProduct ?? this.editingProduct,
      images: images ?? this.images,
      butuhKemasanProtektif:
          butuhKemasanProtektif ?? this.butuhKemasanProtektif,
      isActive: isActive ?? this.isActive,
      isSubmitting: isSubmitting ?? this.isSubmitting,
      isMutatingImage: isMutatingImage ?? this.isMutatingImage,
      submitFailure:
          clearSubmitFailure ? null : (submitFailure ?? this.submitFailure),
      imageFailure:
          clearImageFailure ? null : (imageFailure ?? this.imageFailure),
      savedProduct: savedProduct ?? this.savedProduct,
      hasImageMutation: hasImageMutation ?? this.hasImageMutation,
    );
  }

  @override
  List<Object?> get props => [
        isLoadingInitial,
        initialFailure,
        categories,
        selectedCategoryId,
        editingProduct,
        images,
        butuhKemasanProtektif,
        isActive,
        isSubmitting,
        isMutatingImage,
        submitFailure,
        imageFailure,
        savedProduct,
        hasImageMutation,
      ];
}
