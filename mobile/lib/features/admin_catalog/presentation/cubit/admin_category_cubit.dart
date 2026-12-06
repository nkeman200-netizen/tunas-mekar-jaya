import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:tunas_mekar_jaya/core/error/api_result.dart';
import 'package:tunas_mekar_jaya/features/admin_catalog/domain/admin_catalog_repository.dart';
import 'package:tunas_mekar_jaya/features/admin_catalog/domain/admin_category.dart';
import 'package:tunas_mekar_jaya/features/admin_catalog/presentation/cubit/admin_category_state.dart';

class AdminCategoryCubit extends Cubit<AdminCategoryState> {
  AdminCategoryCubit(this._repository) : super(const AdminCategoryInitial());

  final AdminCatalogRepository _repository;

  Future<void> loadCategories() async {
    if (isClosed) {
      return;
    }
    emit(const AdminCategoryLoading());
    final result = await _repository.listCategories();
    if (isClosed) {
      return;
    }

    switch (result) {
      case ApiSuccess<List<AdminCategory>>(:final data):
        emit(AdminCategoryLoaded(categories: data));
      case ApiError<List<AdminCategory>>(:final failure):
        emit(AdminCategoryFailure(failure));
    }
  }

  Future<bool> createCategory({
    required String name,
    String? description,
    bool isActive = true,
  }) async {
    final current = state;
    if (isClosed || current is! AdminCategoryLoaded || current.isMutating) {
      return false;
    }

    emit(current.copyWith(
      isMutating: true,
      clearMutationFailure: true,
      clearMutationNotice: true,
    ));

    final result = await _repository.createCategory(
      name: name,
      description: description,
      isActive: isActive,
    );
    if (isClosed) {
      return false;
    }

    switch (result) {
      case ApiSuccess<AdminCategory>():
        await _reloadWithNotice('Kategori berhasil ditambahkan.');
        return true;
      case ApiError<AdminCategory>(:final failure):
        emit(
          current.copyWith(
            isMutating: false,
            mutationFailure: failure,
            clearMutationNotice: true,
          ),
        );
        return false;
    }
  }

  Future<bool> updateCategory(
    int id, {
    required String name,
    String? description,
    bool isActive = true,
  }) async {
    final current = state;
    if (isClosed || current is! AdminCategoryLoaded || current.isMutating) {
      return false;
    }

    emit(current.copyWith(
      isMutating: true,
      clearMutationFailure: true,
      clearMutationNotice: true,
    ));

    final result = await _repository.updateCategory(
      id,
      name: name,
      description: description,
      isActive: isActive,
    );
    if (isClosed) {
      return false;
    }

    switch (result) {
      case ApiSuccess<AdminCategory>():
        await _reloadWithNotice('Kategori berhasil diperbarui.');
        return true;
      case ApiError<AdminCategory>(:final failure):
        emit(
          current.copyWith(
            isMutating: false,
            mutationFailure: failure,
            clearMutationNotice: true,
          ),
        );
        return false;
    }
  }

  Future<void> deleteCategory(int id) async {
    final current = state;
    if (isClosed || current is! AdminCategoryLoaded || current.isMutating) {
      return;
    }

    emit(current.copyWith(
      isMutating: true,
      clearMutationFailure: true,
      clearMutationNotice: true,
    ));

    final result = await _repository.deleteCategory(id);
    if (isClosed) {
      return;
    }

    switch (result) {
      case ApiSuccess<void>():
        await _reloadWithNotice('Kategori berhasil dihapus.');
      case ApiError<void>(:final failure):
        emit(
          current.copyWith(
            isMutating: false,
            mutationFailure: failure,
            clearMutationNotice: true,
          ),
        );
    }
  }

  void clearMutationFeedback() {
    final current = state;
    if (isClosed || current is! AdminCategoryLoaded) {
      return;
    }
    if (current.mutationFailure == null && current.mutationNotice == null) {
      return;
    }
    emit(
      current.copyWith(
        clearMutationFailure: true,
        clearMutationNotice: true,
      ),
    );
  }

  Future<void> _reloadWithNotice(String notice) async {
    final refreshed = await _repository.listCategories();
    if (isClosed) {
      return;
    }
    switch (refreshed) {
      case ApiSuccess<List<AdminCategory>>(:final data):
        emit(AdminCategoryLoaded(categories: data, mutationNotice: notice));
      case ApiError<List<AdminCategory>>(:final failure):
        emit(AdminCategoryFailure(failure));
    }
  }
}
