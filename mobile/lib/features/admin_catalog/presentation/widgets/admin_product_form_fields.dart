import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:tunas_mekar_jaya/core/error/app_failure.dart';
import 'package:tunas_mekar_jaya/core/theme/app_colors.dart';
import 'package:tunas_mekar_jaya/core/theme/app_spacing.dart';
import 'package:tunas_mekar_jaya/core/theme/app_typography.dart';
import 'package:tunas_mekar_jaya/features/admin_catalog/domain/product_image_picker_service.dart';
import 'package:tunas_mekar_jaya/features/admin_catalog/presentation/cubit/admin_product_form_cubit.dart';
import 'package:tunas_mekar_jaya/features/admin_catalog/presentation/cubit/admin_product_form_state.dart';
import 'package:tunas_mekar_jaya/features/admin_catalog/presentation/widgets/admin_product_bio_specs_section.dart';
import 'package:tunas_mekar_jaya/features/admin_catalog/presentation/widgets/admin_product_gallery_section.dart';
import 'package:tunas_mekar_jaya/features/admin_catalog/presentation/widgets/admin_product_validators.dart';

class AdminProductFormFields extends StatelessWidget {
  const AdminProductFormFields({
    required this.formKey,
    required this.state,
    required this.isEditMode,
    required this.nameCtrl,
    required this.descCtrl,
    required this.priceCtrl,
    required this.stockCtrl,
    required this.weightCtrl,
    required this.potSizeCtrl,
    required this.leafCtrl,
    required this.mediumCtrl,
    required this.careCtrl,
    required this.onPickImage,
    required this.onSubmit,
    super.key,
  });

  final GlobalKey<FormState> formKey;
  final AdminProductFormState state;
  final bool isEditMode;
  final TextEditingController nameCtrl;
  final TextEditingController descCtrl;
  final TextEditingController priceCtrl;
  final TextEditingController stockCtrl;
  final TextEditingController weightCtrl;
  final TextEditingController potSizeCtrl;
  final TextEditingController leafCtrl;
  final TextEditingController mediumCtrl;
  final TextEditingController careCtrl;
  final ValueChanged<PickedImageOrigin> onPickImage;
  final VoidCallback onSubmit;

  @override
  Widget build(BuildContext context) {
    final failure = state.submitFailure;
    final fieldErrors = failure is ValidationFailure
        ? failure.fieldErrors
        : const <String, String>{};
    final enabled = !state.isSubmitting && !state.isArchived;
    final validCategoryId = state.categories.any((c) => c.id == state.selectedCategoryId)
        ? state.selectedCategoryId
        : null;

    return SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(AppSpacing.screenMargin),
        child: Form(
          key: formKey,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (state.isArchived) ...[
                _BannerBox(
                  message:
                      'Produk ini sedang diarsipkan. Pulihkan dari daftar katalog untuk mengubah data.',
                  color: AppColors.stateWarning,
                ),
                const SizedBox(height: AppSpacing.md),
              ] else if (failure != null && fieldErrors.isEmpty) ...[
                _BannerBox(message: failure.message, color: AppColors.stateDanger),
                const SizedBox(height: AppSpacing.md),
              ],
              AdminProductGallerySection(
                isEditMode: isEditMode || state.editingProduct != null,
                images: state.images,
                isMutating: state.isMutatingImage,
                isDisabled: !enabled,
                errorMessage: state.imageFailure?.message,
                onPickImage: onPickImage,
                onSetPrimary: (id) =>
                    context.read<AdminProductFormCubit>().setPrimaryImage(id),
                onDeleteImage: (id) =>
                    context.read<AdminProductFormCubit>().deleteImage(id),
              ),
              const SizedBox(height: AppSpacing.lg),
              DropdownButtonFormField<int>(
                key: const Key('admin_product_category_dropdown'),
                initialValue: validCategoryId,
                decoration: InputDecoration(
                  labelText: 'Kategori Produk',
                  errorText: fieldErrors['category_id'],
                ),
                items: [
                  for (final cat in state.categories)
                    DropdownMenuItem<int>(value: cat.id, child: Text(cat.name)),
                ],
                onChanged: enabled
                    ? (val) => context.read<AdminProductFormCubit>().setCategoryId(val)
                    : null,
                validator: (v) => v == null ? 'Kategori wajib dipilih.' : null,
              ),
              const SizedBox(height: AppSpacing.md),
              TextFormField(
                controller: nameCtrl,
                enabled: enabled,
                decoration: InputDecoration(
                  labelText: 'Nama Produk',
                  errorText: fieldErrors['name'],
                ),
                validator: AdminProductValidators.name,
              ),
              const SizedBox(height: AppSpacing.md),
              Row(
                children: [
                  Expanded(
                    child: TextFormField(
                      controller: priceCtrl,
                      enabled: enabled,
                      keyboardType: TextInputType.number,
                      decoration: InputDecoration(
                        labelText: 'Harga (Rp)',
                        errorText: fieldErrors['price'],
                      ),
                      validator: AdminProductValidators.price,
                    ),
                  ),
                  const SizedBox(width: AppSpacing.smMd),
                  Expanded(
                    child: TextFormField(
                      controller: stockCtrl,
                      enabled: enabled,
                      keyboardType: TextInputType.number,
                      decoration: InputDecoration(
                        labelText: 'Stok',
                        errorText: fieldErrors['stock'],
                      ),
                      validator: AdminProductValidators.stock,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: AppSpacing.md),
              TextFormField(
                controller: weightCtrl,
                enabled: enabled,
                keyboardType: TextInputType.number,
                decoration: InputDecoration(
                  labelText: 'Berat Pengiriman (gram)',
                  errorText: fieldErrors['weight_grams'],
                ),
                validator: AdminProductValidators.weightGrams,
              ),
              const SizedBox(height: AppSpacing.md),
              TextFormField(
                controller: descCtrl,
                enabled: enabled,
                maxLines: 3,
                decoration: InputDecoration(
                  labelText: 'Deskripsi Produk',
                  errorText: fieldErrors['description'],
                ),
                validator: AdminProductValidators.description,
              ),
              const SizedBox(height: AppSpacing.lg),
              AdminProductBioSpecsSection(
                enabled: enabled,
                fieldErrors: fieldErrors,
                potSizeCtrl: potSizeCtrl,
                leafCtrl: leafCtrl,
                mediumCtrl: mediumCtrl,
                careCtrl: careCtrl,
                butuhKemasanProtektif: state.butuhKemasanProtektif,
                isActive: state.isActive,
                onProtectiveChanged: (v) =>
                    context.read<AdminProductFormCubit>().setProtective(v),
                onActiveChanged: (v) =>
                    context.read<AdminProductFormCubit>().setActive(v),
              ),
              const SizedBox(height: AppSpacing.lg),
              SizedBox(
                width: double.infinity,
                child: ElevatedButton(
                  key: const Key('admin_product_submit_btn'),
                  onPressed: enabled ? onSubmit : null,
                  child: state.isSubmitting
                      ? const SizedBox(
                          width: 20,
                          height: 20,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: AppColors.canvasBg,
                          ),
                        )
                      : Text(isEditMode ? 'Simpan Perubahan' : 'Simpan Produk'),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _BannerBox extends StatelessWidget {
  const _BannerBox({required this.message, required this.color});

  final String message;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(AppSpacing.smMd),
      decoration: BoxDecoration(
        color: AppColors.surfaceWarmPaper,
        borderRadius: BorderRadius.circular(AppSpacing.radiusButton),
        border: Border.all(color: color),
      ),
      child: Text(message, style: AppTypography.body.copyWith(color: color)),
    );
  }
}
