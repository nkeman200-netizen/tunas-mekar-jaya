import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:tunas_mekar_jaya/core/error/api_result.dart';
import 'package:tunas_mekar_jaya/core/error/app_failure.dart';
import 'package:tunas_mekar_jaya/features/admin_catalog/domain/admin_catalog_repository.dart';
import 'package:tunas_mekar_jaya/features/admin_catalog/domain/admin_category.dart';
import 'package:tunas_mekar_jaya/features/admin_catalog/domain/admin_product.dart';
import 'package:tunas_mekar_jaya/features/admin_catalog/domain/admin_product_image.dart';
import 'package:tunas_mekar_jaya/features/admin_catalog/domain/admin_product_upsert_input.dart';
import 'package:tunas_mekar_jaya/features/admin_catalog/presentation/cubit/admin_product_form_state.dart';

class AdminProductFormCubit extends Cubit<AdminProductFormState> {
  AdminProductFormCubit(this._repository) : super(const AdminProductFormState());

  static const int maxImageSizeBytes = 2 * 1024 * 1024;
  static const Set<String> _allowedExtensions = {'jpg', 'jpeg', 'png', 'webp'};

  final AdminCatalogRepository _repository;

  Future<void> initializeCreate() async {
    if (isClosed) {
      return;
    }
    emit(const AdminProductFormState(isLoadingInitial: true));

    final catResult = await _repository.listCategories();
    if (isClosed) {
      return;
    }

    switch (catResult) {
      case ApiSuccess<List<AdminCategory>>(:final data):
        emit(
          AdminProductFormState(
            categories: data,
            selectedCategoryId: data.isNotEmpty ? data.first.id : null,
          ),
        );
      case ApiError<List<AdminCategory>>(:final failure):
        emit(AdminProductFormState(initialFailure: failure));
    }
  }

  Future<void> initializeEdit(int productId) async {
    if (isClosed) {
      return;
    }
    emit(const AdminProductFormState(isLoadingInitial: true));

    final catFuture = _repository.listCategories();
    final prodFuture = _repository.getProductById(productId);
    final catResult = await catFuture;
    final prodResult = await prodFuture;
    if (isClosed) {
      return;
    }

    if (catResult is ApiError<List<AdminCategory>>) {
      emit(AdminProductFormState(initialFailure: catResult.failure));
      return;
    }
    if (prodResult is ApiError<AdminProduct>) {
      emit(AdminProductFormState(initialFailure: prodResult.failure));
      return;
    }

    final categories = (catResult as ApiSuccess<List<AdminCategory>>).data;
    final product = (prodResult as ApiSuccess<AdminProduct>).data;

    emit(
      AdminProductFormState(
        categories: categories,
        selectedCategoryId: product.categoryId,
        editingProduct: product,
        images: product.images,
        butuhKemasanProtektif: product.butuhKemasanProtektif,
        isActive: product.isActive,
      ),
    );
  }

  void setCategoryId(int? id) {
    if (isClosed) {
      return;
    }
    emit(state.copyWith(selectedCategoryId: id, clearSubmitFailure: true));
  }

  void setProtective(bool value) {
    if (isClosed) {
      return;
    }
    emit(state.copyWith(butuhKemasanProtektif: value, clearSubmitFailure: true));
  }

  void setActive(bool value) {
    if (isClosed) {
      return;
    }
    emit(state.copyWith(isActive: value, clearSubmitFailure: true));
  }

  Future<void> submit({
    required String name,
    required String description,
    required int price,
    required int stock,
    required int weightGrams,
    String? potSize,
    String? leafCondition,
    String? growingMedium,
    String? careTips,
  }) async {
    if (isClosed || state.isSubmitting || state.isArchived) {
      return;
    }
    final categoryId = state.selectedCategoryId;
    if (categoryId == null) {
      return;
    }

    emit(state.copyWith(isSubmitting: true, clearSubmitFailure: true));

    final input = AdminProductUpsertInput(
      categoryId: categoryId,
      name: name,
      description: description,
      price: price,
      stock: stock,
      weightGrams: weightGrams,
      potSize: potSize,
      leafCondition: leafCondition,
      growingMedium: growingMedium,
      careTips: careTips,
      butuhKemasanProtektif: state.butuhKemasanProtektif,
      isActive: state.isActive,
    );

    final editing = state.editingProduct;
    final result = editing == null
        ? await _repository.createProduct(input)
        : await _repository.updateProduct(editing.id, input);

    if (isClosed) {
      return;
    }

    switch (result) {
      case ApiSuccess<AdminProduct>(:final data):
        emit(state.copyWith(
          isSubmitting: false,
          editingProduct: data,
          images: data.images,
          savedProduct: data,
        ));
      case ApiError<AdminProduct>(:final failure):
        emit(state.copyWith(isSubmitting: false, submitFailure: failure));
    }
  }

  Future<void> uploadImage({
    required String filePath,
    required String fileName,
    int? sizeBytes,
  }) async {
    final productId = state.editingProduct?.id;
    if (isClosed ||
        productId == null ||
        state.isMutatingImage ||
        state.isArchived ||
        state.isAtMaxImages) {
      return;
    }

    final ext = _extractExtension(fileName);
    if (!_allowedExtensions.contains(ext)) {
      emit(
        state.copyWith(
          imageFailure: const ValidationFailure(
            message: 'Format foto harus JPG, JPEG, PNG, atau WebP.',
            fieldErrors: {'image': 'Format foto harus JPG, JPEG, PNG, atau WebP.'},
          ),
        ),
      );
      return;
    }
    if (sizeBytes != null && sizeBytes > maxImageSizeBytes) {
      emit(
        state.copyWith(
          imageFailure: const ValidationFailure(
            message: 'Ukuran foto maksimal 2 MB.',
            fieldErrors: {'image': 'Ukuran foto maksimal 2 MB.'},
          ),
        ),
      );
      return;
    }

    emit(state.copyWith(isMutatingImage: true, clearImageFailure: true));
    final result = await _repository.uploadProductImage(
      productId,
      filePath: filePath,
      fileName: fileName,
      isPrimary: state.images.isEmpty,
    );
    if (isClosed) {
      return;
    }

    switch (result) {
      case ApiSuccess<AdminProductImage>(:final data):
        emit(state.copyWith(
          isMutatingImage: false,
          images: [...state.images, data],
          hasImageMutation: true,
        ));
      case ApiError<AdminProductImage>(:final failure):
        emit(state.copyWith(isMutatingImage: false, imageFailure: failure));
    }
  }

  Future<void> setPrimaryImage(int imageId) async {
    final productId = state.editingProduct?.id;
    if (isClosed || productId == null || state.isMutatingImage || state.isArchived) {
      return;
    }

    emit(state.copyWith(isMutatingImage: true, clearImageFailure: true));
    final result = await _repository.setPrimaryProductImage(productId, imageId);
    if (isClosed) {
      return;
    }

    switch (result) {
      case ApiSuccess<AdminProductImage>():
        final updated = state.images
            .map(
              (img) => AdminProductImage(
                id: img.id,
                productId: img.productId,
                imageUrl: img.imageUrl,
                isPrimary: img.id == imageId,
                sortOrder: img.sortOrder,
              ),
            )
            .toList(growable: false);
        emit(
          state.copyWith(
            isMutatingImage: false,
            images: updated,
            hasImageMutation: true,
          ),
        );
      case ApiError<AdminProductImage>(:final failure):
        emit(state.copyWith(isMutatingImage: false, imageFailure: failure));
    }
  }

  Future<void> deleteImage(int imageId) async {
    final productId = state.editingProduct?.id;
    if (isClosed || productId == null || state.isMutatingImage || state.isArchived) {
      return;
    }

    emit(state.copyWith(isMutatingImage: true, clearImageFailure: true));
    final result = await _repository.deleteProductImage(productId, imageId);
    if (isClosed) {
      return;
    }

    switch (result) {
      case ApiSuccess<void>():
        final remaining = state.images
            .where((img) => img.id != imageId)
            .toList(growable: false);
        final hasPrimary = remaining.any((img) => img.isPrimary);
        final normalized = (!hasPrimary && remaining.isNotEmpty)
            ? [
                AdminProductImage(
                  id: remaining.first.id,
                  productId: remaining.first.productId,
                  imageUrl: remaining.first.imageUrl,
                  isPrimary: true,
                  sortOrder: remaining.first.sortOrder,
                ),
                ...remaining.skip(1),
              ]
            : remaining;
        emit(
          state.copyWith(
            isMutatingImage: false,
            images: normalized,
            hasImageMutation: true,
          ),
        );
      case ApiError<void>(:final failure):
        emit(state.copyWith(isMutatingImage: false, imageFailure: failure));
    }
  }

  String _extractExtension(String fileName) {
    final dotIndex = fileName.lastIndexOf('.');
    if (dotIndex < 0 || dotIndex == fileName.length - 1) {
      return '';
    }
    return fileName.substring(dotIndex + 1).toLowerCase();
  }
}
