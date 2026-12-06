import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:tunas_mekar_jaya/core/error/api_result.dart';
import 'package:tunas_mekar_jaya/features/addresses/domain/address_repository.dart';
import 'package:tunas_mekar_jaya/features/addresses/domain/address_upsert_input.dart';
import 'package:tunas_mekar_jaya/features/addresses/domain/region_item.dart';
import 'package:tunas_mekar_jaya/features/addresses/domain/user_address.dart';
import 'package:tunas_mekar_jaya/features/addresses/presentation/cubit/address_form_state.dart';

class AddressFormCubit extends Cubit<AddressFormState> {
  AddressFormCubit(this._repository) : super(const AddressFormState());

  final AddressRepository _repository;

  int _provincesSeq = 0;
  int _citiesSeq = 0;
  int _subdistrictsSeq = 0;

  Future<void> initializeCreate({bool forceDefaultIfEmpty = false}) async {
    if (isClosed) {
      return;
    }
    emit(
      AddressFormState(
        isDefault: forceDefaultIfEmpty,
        isDefaultLocked: forceDefaultIfEmpty,
      ),
    );
    await loadProvinces();
  }

  Future<void> initializeEdit({
    required int addressId,
    UserAddress? initialAddress,
  }) async {
    if (isClosed) {
      return;
    }
    if (initialAddress != null) {
      _applyEditingAddress(initialAddress);
      await loadProvinces();
      return;
    }

    emit(const AddressFormState(isLoadingInitial: true));

    final result = await _repository.getAddressById(addressId);
    if (isClosed) {
      return;
    }

    switch (result) {
      case ApiSuccess<UserAddress>(:final data):
        _applyEditingAddress(data);
        await loadProvinces();
      case ApiError<UserAddress>(:final failure):
        final is404 = failure.statusCode == 404 || failure.code == 'NOT_FOUND';
        emit(
          state.copyWith(
            isLoadingInitial: false,
            isNotFound: is404,
            initialLoadFailure: failure,
          ),
        );
    }
  }

  void _applyEditingAddress(UserAddress addr) {
    emit(
      AddressFormState(
        isLoadingInitial: false,
        editingAddress: addr,
        selectedProvince: RegionItem(id: addr.provinceId, name: addr.provinceName),
        selectedCity: RegionItem(id: addr.cityId, name: addr.cityName),
        selectedSubdistrict:
            RegionItem(id: addr.subdistrictId, name: addr.subdistrictName),
        isDefault: addr.isDefault,
        isDefaultLocked: addr.isDefault,
      ),
    );
  }

  Future<void> loadProvinces() async {
    if (isClosed) {
      return;
    }
    final seq = ++_provincesSeq;
    emit(
      state.copyWith(
        isLoadingProvinces: true,
        clearProvincesFailure: true,
      ),
    );

    final result = await _repository.fetchProvinces();
    if (isClosed || seq != _provincesSeq) {
      return;
    }

    switch (result) {
      case ApiSuccess<List<RegionItem>>(:final data):
        emit(state.copyWith(isLoadingProvinces: false, provinces: data));
      case ApiError<List<RegionItem>>(:final failure):
        emit(
          state.copyWith(
            isLoadingProvinces: false,
            provincesFailure: failure,
          ),
        );
    }
  }

  Future<void> selectProvince(RegionItem province) async {
    if (isClosed) {
      return;
    }
    if (state.selectedProvince?.id == province.id) {
      if (state.cities.isEmpty && !state.isLoadingCities) {
        await loadCitiesForSelectedProvince();
      }
      return;
    }

    ++_subdistrictsSeq;
    emit(
      state.copyWith(
        selectedProvince: province,
        clearSelectedCity: true,
        clearSelectedSubdistrict: true,
        cities: const [],
        subdistricts: const [],
        clearCitiesFailure: true,
        clearSubdistrictsFailure: true,
        clearSubmitFailure: true,
      ),
    );

    await loadCitiesForSelectedProvince();
  }

  Future<void> loadCitiesForSelectedProvince() async {
    if (isClosed) {
      return;
    }
    final province = state.selectedProvince;
    if (province == null) {
      return;
    }

    final seq = ++_citiesSeq;
    emit(
      state.copyWith(
        isLoadingCities: true,
        clearCitiesFailure: true,
      ),
    );

    final result = await _repository.fetchCities(province.id);
    if (isClosed ||
        seq != _citiesSeq ||
        state.selectedProvince?.id != province.id) {
      return;
    }

    switch (result) {
      case ApiSuccess<List<RegionItem>>(:final data):
        emit(state.copyWith(isLoadingCities: false, cities: data));
      case ApiError<List<RegionItem>>(:final failure):
        emit(
          state.copyWith(
            isLoadingCities: false,
            citiesFailure: failure,
          ),
        );
    }
  }

  Future<void> selectCity(RegionItem city) async {
    if (isClosed) {
      return;
    }
    if (state.selectedCity?.id == city.id) {
      if (state.subdistricts.isEmpty && !state.isLoadingSubdistricts) {
        await loadSubdistrictsForSelectedCity();
      }
      return;
    }

    emit(
      state.copyWith(
        selectedCity: city,
        clearSelectedSubdistrict: true,
        subdistricts: const [],
        clearSubdistrictsFailure: true,
        clearSubmitFailure: true,
      ),
    );

    await loadSubdistrictsForSelectedCity();
  }

  Future<void> loadSubdistrictsForSelectedCity() async {
    if (isClosed) {
      return;
    }
    final city = state.selectedCity;
    if (city == null) {
      return;
    }

    final provinceId = state.selectedProvince?.id;
    final seq = ++_subdistrictsSeq;
    emit(
      state.copyWith(
        isLoadingSubdistricts: true,
        clearSubdistrictsFailure: true,
      ),
    );

    // Kirim provinceId opsional untuk cold-cache self-healing saat mode Edit
    final result = await _repository.fetchSubdistricts(
      city.id,
      provinceId: provinceId,
    );
    if (isClosed ||
        seq != _subdistrictsSeq ||
        state.selectedCity?.id != city.id) {
      return;
    }

    switch (result) {
      case ApiSuccess<List<RegionItem>>(:final data):
        emit(state.copyWith(isLoadingSubdistricts: false, subdistricts: data));
      case ApiError<List<RegionItem>>(:final failure):
        emit(
          state.copyWith(
            isLoadingSubdistricts: false,
            subdistrictsFailure: failure,
          ),
        );
    }
  }

  void selectSubdistrict(RegionItem subdistrict) {
    if (isClosed) {
      return;
    }
    emit(
      state.copyWith(
        selectedSubdistrict: subdistrict,
        clearSubmitFailure: true,
      ),
    );
  }

  void setIsDefault(bool value) {
    if (isClosed || state.isDefaultLocked) {
      return;
    }
    emit(state.copyWith(isDefault: value, clearSubmitFailure: true));
  }

  Future<void> submit({
    required String? label,
    required String recipientName,
    required String recipientPhone,
    required String? postalCode,
    required String fullAddress,
    required String? handlingNotes,
  }) async {
    if (isClosed || state.isSubmitting) {
      return;
    }

    final province = state.selectedProvince;
    final city = state.selectedCity;
    final subdistrict = state.selectedSubdistrict;
    if (province == null || city == null || subdistrict == null) {
      return;
    }

    emit(
      state.copyWith(
        isSubmitting: true,
        clearSubmitFailure: true,
      ),
    );

    final editing = state.editingAddress;
    final input = AddressUpsertInput(
      label: label,
      recipientName: recipientName,
      recipientPhone: recipientPhone,
      provinceId: province.id,
      cityId: city.id,
      subdistrictId: subdistrict.id,
      postalCode: postalCode,
      fullAddress: fullAddress,
      handlingNotes: handlingNotes,
      // Saat edit alamat utama yang terkunci, jangan kirim is_default false; cukup null (pertahankan server)
      isDefault: (editing != null && state.isDefaultLocked)
          ? null
          : state.isDefault,
    );

    final result = editing == null
        ? await _repository.createAddress(input)
        : await _repository.updateAddress(editing.id, input);

    if (isClosed) {
      return;
    }

    switch (result) {
      case ApiSuccess<UserAddress>(:final data):
        emit(
          state.copyWith(
            isSubmitting: false,
            savedAddress: data,
          ),
        );
      case ApiError<UserAddress>(:final failure):
        emit(
          state.copyWith(
            isSubmitting: false,
            submitFailure: failure,
          ),
        );
    }
  }
}
