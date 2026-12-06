import 'package:equatable/equatable.dart';
import 'package:tunas_mekar_jaya/core/error/app_failure.dart';
import 'package:tunas_mekar_jaya/features/addresses/domain/region_item.dart';
import 'package:tunas_mekar_jaya/features/addresses/domain/user_address.dart';

class AddressFormState extends Equatable {
  const AddressFormState({
    this.isLoadingInitial = false,
    this.isNotFound = false,
    this.initialLoadFailure,
    this.editingAddress,
    this.provinces = const [],
    this.isLoadingProvinces = false,
    this.provincesFailure,
    this.cities = const [],
    this.isLoadingCities = false,
    this.citiesFailure,
    this.subdistricts = const [],
    this.isLoadingSubdistricts = false,
    this.subdistrictsFailure,
    this.selectedProvince,
    this.selectedCity,
    this.selectedSubdistrict,
    this.isDefault = false,
    this.isDefaultLocked = false,
    this.isSubmitting = false,
    this.submitFailure,
    this.savedAddress,
  });

  final bool isLoadingInitial;
  final bool isNotFound;
  final AppFailure? initialLoadFailure;
  final UserAddress? editingAddress;

  final List<RegionItem> provinces;
  final bool isLoadingProvinces;
  final AppFailure? provincesFailure;

  final List<RegionItem> cities;
  final bool isLoadingCities;
  final AppFailure? citiesFailure;

  final List<RegionItem> subdistricts;
  final bool isLoadingSubdistricts;
  final AppFailure? subdistrictsFailure;

  final RegionItem? selectedProvince;
  final RegionItem? selectedCity;
  final RegionItem? selectedSubdistrict;

  final bool isDefault;
  final bool isDefaultLocked;

  final bool isSubmitting;
  final AppFailure? submitFailure;
  final UserAddress? savedAddress;

  AddressFormState copyWith({
    bool? isLoadingInitial,
    bool? isNotFound,
    AppFailure? initialLoadFailure,
    bool clearInitialLoadFailure = false,
    UserAddress? editingAddress,
    List<RegionItem>? provinces,
    bool? isLoadingProvinces,
    AppFailure? provincesFailure,
    bool clearProvincesFailure = false,
    List<RegionItem>? cities,
    bool? isLoadingCities,
    AppFailure? citiesFailure,
    bool clearCitiesFailure = false,
    List<RegionItem>? subdistricts,
    bool? isLoadingSubdistricts,
    AppFailure? subdistrictsFailure,
    bool clearSubdistrictsFailure = false,
    RegionItem? selectedProvince,
    RegionItem? selectedCity,
    bool clearSelectedCity = false,
    RegionItem? selectedSubdistrict,
    bool clearSelectedSubdistrict = false,
    bool? isDefault,
    bool? isDefaultLocked,
    bool? isSubmitting,
    AppFailure? submitFailure,
    bool clearSubmitFailure = false,
    UserAddress? savedAddress,
  }) {
    return AddressFormState(
      isLoadingInitial: isLoadingInitial ?? this.isLoadingInitial,
      isNotFound: isNotFound ?? this.isNotFound,
      initialLoadFailure: clearInitialLoadFailure
          ? null
          : (initialLoadFailure ?? this.initialLoadFailure),
      editingAddress: editingAddress ?? this.editingAddress,
      provinces: provinces ?? this.provinces,
      isLoadingProvinces: isLoadingProvinces ?? this.isLoadingProvinces,
      provincesFailure: clearProvincesFailure
          ? null
          : (provincesFailure ?? this.provincesFailure),
      cities: cities ?? this.cities,
      isLoadingCities: isLoadingCities ?? this.isLoadingCities,
      citiesFailure:
          clearCitiesFailure ? null : (citiesFailure ?? this.citiesFailure),
      subdistricts: subdistricts ?? this.subdistricts,
      isLoadingSubdistricts:
          isLoadingSubdistricts ?? this.isLoadingSubdistricts,
      subdistrictsFailure: clearSubdistrictsFailure
          ? null
          : (subdistrictsFailure ?? this.subdistrictsFailure),
      selectedProvince: selectedProvince ?? this.selectedProvince,
      selectedCity:
          clearSelectedCity ? null : (selectedCity ?? this.selectedCity),
      selectedSubdistrict: clearSelectedSubdistrict
          ? null
          : (selectedSubdistrict ?? this.selectedSubdistrict),
      isDefault: isDefault ?? this.isDefault,
      isDefaultLocked: isDefaultLocked ?? this.isDefaultLocked,
      isSubmitting: isSubmitting ?? this.isSubmitting,
      submitFailure:
          clearSubmitFailure ? null : (submitFailure ?? this.submitFailure),
      savedAddress: savedAddress ?? this.savedAddress,
    );
  }

  @override
  List<Object?> get props => [
        isLoadingInitial,
        isNotFound,
        initialLoadFailure,
        editingAddress,
        provinces,
        isLoadingProvinces,
        provincesFailure,
        cities,
        isLoadingCities,
        citiesFailure,
        subdistricts,
        isLoadingSubdistricts,
        subdistrictsFailure,
        selectedProvince,
        selectedCity,
        selectedSubdistrict,
        isDefault,
        isDefaultLocked,
        isSubmitting,
        submitFailure,
        savedAddress,
      ];
}
