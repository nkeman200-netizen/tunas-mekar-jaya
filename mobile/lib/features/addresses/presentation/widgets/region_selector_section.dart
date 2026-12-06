import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:tunas_mekar_jaya/core/theme/app_colors.dart';
import 'package:tunas_mekar_jaya/core/theme/app_spacing.dart';
import 'package:tunas_mekar_jaya/core/theme/app_typography.dart';
import 'package:tunas_mekar_jaya/features/addresses/domain/region_item.dart';
import 'package:tunas_mekar_jaya/features/addresses/presentation/cubit/address_form_cubit.dart';
import 'package:tunas_mekar_jaya/features/addresses/presentation/cubit/address_form_state.dart';
import 'package:tunas_mekar_jaya/features/addresses/presentation/widgets/region_picker_sheet.dart';

class RegionSelectorSection extends StatelessWidget {
  const RegionSelectorSection({
    required this.state,
    required this.fieldErrors,
    required this.enabled,
    required this.showMissingSelectionErrors,
    super.key,
  });

  final AddressFormState state;
  final Map<String, String> fieldErrors;
  final bool enabled;
  final bool showMissingSelectionErrors;

  Future<void> _pickProvince(BuildContext context) async {
    final cubit = context.read<AddressFormCubit>();
    if (cubit.state.provinces.isEmpty && !cubit.state.isLoadingProvinces) {
      cubit.loadProvinces();
    }
    final picked = await showModalBottomSheet<RegionItem>(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppColors.canvasBg,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(AppSpacing.radiusModal)),
      ),
      builder: (_) => BlocProvider.value(
        value: cubit,
        child: BlocBuilder<AddressFormCubit, AddressFormState>(
          builder: (ctx, s) => RegionPickerSheet(
            title: 'Pilih Provinsi',
            items: s.provinces,
            isLoading: s.isLoadingProvinces,
            failure: s.provincesFailure,
            selectedId: s.selectedProvince?.id,
            onRetry: () => ctx.read<AddressFormCubit>().loadProvinces(),
          ),
        ),
      ),
    );
    if (picked != null && context.mounted) {
      await cubit.selectProvince(picked);
    }
  }

  Future<void> _pickCity(BuildContext context) async {
    final cubit = context.read<AddressFormCubit>();
    if (cubit.state.cities.isEmpty && !cubit.state.isLoadingCities) {
      cubit.loadCitiesForSelectedProvince();
    }
    final picked = await showModalBottomSheet<RegionItem>(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppColors.canvasBg,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(AppSpacing.radiusModal)),
      ),
      builder: (_) => BlocProvider.value(
        value: cubit,
        child: BlocBuilder<AddressFormCubit, AddressFormState>(
          builder: (ctx, s) => RegionPickerSheet(
            title: 'Pilih Kota / Kabupaten',
            items: s.cities,
            isLoading: s.isLoadingCities,
            failure: s.citiesFailure,
            selectedId: s.selectedCity?.id,
            onRetry: () => ctx.read<AddressFormCubit>().loadCitiesForSelectedProvince(),
          ),
        ),
      ),
    );
    if (picked != null && context.mounted) {
      await cubit.selectCity(picked);
    }
  }

  Future<void> _pickSubdistrict(BuildContext context) async {
    final cubit = context.read<AddressFormCubit>();
    if (cubit.state.subdistricts.isEmpty && !cubit.state.isLoadingSubdistricts) {
      cubit.loadSubdistrictsForSelectedCity();
    }
    final picked = await showModalBottomSheet<RegionItem>(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppColors.canvasBg,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(AppSpacing.radiusModal)),
      ),
      builder: (_) => BlocProvider.value(
        value: cubit,
        child: BlocBuilder<AddressFormCubit, AddressFormState>(
          builder: (ctx, s) => RegionPickerSheet(
            title: 'Pilih Kecamatan',
            items: s.subdistricts,
            isLoading: s.isLoadingSubdistricts,
            failure: s.subdistrictsFailure,
            selectedId: s.selectedSubdistrict?.id,
            onRetry: () => ctx.read<AddressFormCubit>().loadSubdistrictsForSelectedCity(),
          ),
        ),
      ),
    );
    if (picked != null && context.mounted) {
      cubit.selectSubdistrict(picked);
    }
  }

  @override
  Widget build(BuildContext context) {
    final provErr = fieldErrors['province_id'] ??
        (showMissingSelectionErrors && state.selectedProvince == null
            ? 'Provinsi wajib dipilih.'
            : null);
    final cityErr = fieldErrors['city_id'] ??
        (showMissingSelectionErrors && state.selectedCity == null
            ? 'Kota/Kabupaten wajib dipilih.'
            : null);
    final subErr = fieldErrors['subdistrict_id'] ??
        (showMissingSelectionErrors && state.selectedSubdistrict == null
            ? 'Kecamatan wajib dipilih.'
            : null);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _RegionFieldTile(
          key: const Key('address_form_province_picker'),
          label: 'Provinsi',
          value: state.selectedProvince?.name,
          placeholder: 'Pilih provinsi',
          errorText: provErr,
          onTap: enabled ? () => _pickProvince(context) : null,
        ),
        const SizedBox(height: AppSpacing.md),
        _RegionFieldTile(
          key: const Key('address_form_city_picker'),
          label: 'Kota / Kabupaten',
          value: state.selectedCity?.name,
          placeholder: state.selectedProvince == null
              ? 'Pilih provinsi terlebih dahulu'
              : 'Pilih kota/kabupaten',
          errorText: cityErr,
          onTap: (enabled && state.selectedProvince != null)
              ? () => _pickCity(context)
              : null,
        ),
        const SizedBox(height: AppSpacing.md),
        _RegionFieldTile(
          key: const Key('address_form_subdistrict_picker'),
          label: 'Kecamatan',
          value: state.selectedSubdistrict?.name,
          placeholder: state.selectedCity == null
              ? 'Pilih kota/kabupaten terlebih dahulu'
              : 'Pilih kecamatan',
          errorText: subErr,
          onTap: (enabled && state.selectedCity != null)
              ? () => _pickSubdistrict(context)
              : null,
        ),
      ],
    );
  }
}

class _RegionFieldTile extends StatelessWidget {
  const _RegionFieldTile({
    required this.label,
    required this.value,
    required this.placeholder,
    required this.errorText,
    required this.onTap,
    super.key,
  });

  final String label;
  final String? value;
  final String placeholder;
  final String? errorText;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final hasValue = value != null && value!.isNotEmpty;
    final disabled = onTap == null;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label, style: AppTypography.caption.copyWith(fontWeight: FontWeight.w500)),
        const SizedBox(height: AppSpacing.xs),
        InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(AppSpacing.radiusButton),
          child: Container(
            constraints: const BoxConstraints(minHeight: AppSpacing.minTapTarget),
            padding: const EdgeInsets.symmetric(
              horizontal: AppSpacing.smMd,
              vertical: AppSpacing.smMd,
            ),
            decoration: BoxDecoration(
              color: disabled ? AppColors.surfaceWarmPaper : AppColors.canvasBg,
              borderRadius: BorderRadius.circular(AppSpacing.radiusButton),
              border: Border.all(
                color: errorText != null ? AppColors.stateDanger : AppColors.borderSubtle,
              ),
            ),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    hasValue ? value! : placeholder,
                    style: AppTypography.body.copyWith(
                      color: hasValue ? AppColors.inkPrimary : AppColors.inkSecondary,
                    ),
                  ),
                ),
                const Icon(Icons.keyboard_arrow_down, color: AppColors.inkSecondary),
              ],
            ),
          ),
        ),
        if (errorText != null) ...[
          const SizedBox(height: AppSpacing.xs),
          Text(
            errorText!,
            style: AppTypography.caption.copyWith(color: AppColors.stateDanger),
          ),
        ],
      ],
    );
  }
}
