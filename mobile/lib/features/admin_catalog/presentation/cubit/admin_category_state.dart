import 'package:equatable/equatable.dart';
import 'package:tunas_mekar_jaya/core/error/app_failure.dart';
import 'package:tunas_mekar_jaya/features/admin_catalog/domain/admin_category.dart';

sealed class AdminCategoryState extends Equatable {
  const AdminCategoryState();

  @override
  List<Object?> get props => [];
}

final class AdminCategoryInitial extends AdminCategoryState {
  const AdminCategoryInitial();
}

final class AdminCategoryLoading extends AdminCategoryState {
  const AdminCategoryLoading();
}

final class AdminCategoryLoaded extends AdminCategoryState {
  const AdminCategoryLoaded({
    required this.categories,
    this.isMutating = false,
    this.mutationFailure,
    this.mutationNotice,
  });

  final List<AdminCategory> categories;
  final bool isMutating;
  final AppFailure? mutationFailure;
  final String? mutationNotice;

  AdminCategoryLoaded copyWith({
    List<AdminCategory>? categories,
    bool? isMutating,
    AppFailure? mutationFailure,
    bool clearMutationFailure = false,
    String? mutationNotice,
    bool clearMutationNotice = false,
  }) {
    return AdminCategoryLoaded(
      categories: categories ?? this.categories,
      isMutating: isMutating ?? this.isMutating,
      mutationFailure: clearMutationFailure
          ? null
          : (mutationFailure ?? this.mutationFailure),
      mutationNotice: clearMutationNotice
          ? null
          : (mutationNotice ?? this.mutationNotice),
    );
  }

  @override
  List<Object?> get props => [categories, isMutating, mutationFailure, mutationNotice];
}

final class AdminCategoryFailure extends AdminCategoryState {
  const AdminCategoryFailure(this.failure);

  final AppFailure failure;

  @override
  List<Object?> get props => [failure];
}
