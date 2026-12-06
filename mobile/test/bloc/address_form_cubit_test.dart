import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:tunas_mekar_jaya/core/error/api_result.dart';
import 'package:tunas_mekar_jaya/core/error/app_failure.dart';
import 'package:tunas_mekar_jaya/features/addresses/data/user_address_model.dart';
import 'package:tunas_mekar_jaya/features/addresses/domain/address_repository.dart';
import 'package:tunas_mekar_jaya/features/addresses/domain/address_upsert_input.dart';
import 'package:tunas_mekar_jaya/features/addresses/domain/region_item.dart';
import 'package:tunas_mekar_jaya/features/addresses/presentation/cubit/address_form_cubit.dart';

import '../fixtures/profile_address_help_fixtures.dart';

class _MockAddressRepository extends Mock implements AddressRepository {}

void main() {
  late _MockAddressRepository mockRepo;

  setUpAll(() {
    registerFallbackValue(
      const AddressUpsertInput(
        recipientName: 'Fallback',
        recipientPhone: '08123456789',
        provinceId: 10,
        cityId: 101,
        subdistrictId: 1001,
        fullAddress: 'Jl. Anggrek',
      ),
    );
  });

  setUp(() {
    mockRepo = _MockAddressRepository();
  });

  group('AddressFormCubit', () {
    test('selectProvince mencegah stale callback overwrite saat ganti provinsi cepat', () async {
      final slowProvinceACompleter = Completer<ApiResult<List<RegionItem>>>();
      final fastProvinceBCompleter = Completer<ApiResult<List<RegionItem>>>();

      when(() => mockRepo.fetchProvinces()).thenAnswer(
        (_) async => const ApiSuccess([
          RegionItem(id: 10, name: 'JAWA TENGAH'),
          RegionItem(id: 11, name: 'JAWA TIMUR'),
        ]),
      );
      when(() => mockRepo.fetchCities(10)).thenAnswer((_) => slowProvinceACompleter.future);
      when(() => mockRepo.fetchCities(11)).thenAnswer((_) => fastProvinceBCompleter.future);

      final cubit = AddressFormCubit(mockRepo);
      await cubit.initializeCreate(forceDefaultIfEmpty: false);

      // Pilih Provinsi A lalu segera ganti ke Provinsi B sebelum A selesai
      unawaited(cubit.selectProvince(const RegionItem(id: 10, name: 'JAWA TENGAH')));
      unawaited(cubit.selectProvince(const RegionItem(id: 11, name: 'JAWA TIMUR')));

      fastProvinceBCompleter.complete(
        const ApiSuccess([RegionItem(id: 201, name: 'KOTA SURABAYA')]),
      );
      await Future<void>.delayed(Duration.zero);

      // Response lambat Provinsi A tiba belakangan -> wajib diabaikan
      slowProvinceACompleter.complete(
        const ApiSuccess([RegionItem(id: 101, name: 'KAB. CILACAP')]),
      );
      await Future<void>.delayed(Duration.zero);

      expect(cubit.state.selectedProvince?.id, 11);
      expect(cubit.state.cities, const [RegionItem(id: 201, name: 'KOTA SURABAYA')]);
      expect(cubit.state.selectedCity, isNull);
      expect(cubit.state.selectedSubdistrict, isNull);
      await cubit.close();
    });

    test('mode Edit memuat fallback getAddressById saat initialAddress null & mengunci toggle utama', () async {
      final editingAddress = UserAddressModel.fromJson(
        ProfileAddressHelpFixtures.addressJson(id: 7, isDefault: true),
      );
      when(() => mockRepo.getAddressById(7)).thenAnswer((_) async => ApiSuccess(editingAddress));
      when(() => mockRepo.fetchProvinces()).thenAnswer(
        (_) async => const ApiSuccess([RegionItem(id: 10, name: 'JAWA TENGAH')]),
      );
      when(() => mockRepo.fetchCities(10)).thenAnswer(
        (_) async => const ApiSuccess([RegionItem(id: 101, name: 'KAB. CILACAP')]),
      );
      when(() => mockRepo.fetchSubdistricts(101, provinceId: 10)).thenAnswer(
        (_) async => const ApiSuccess([RegionItem(id: 1001, name: 'CILACAP SELATAN')]),
      );

      final cubit = AddressFormCubit(mockRepo);
      await cubit.initializeEdit(addressId: 7, initialAddress: null);

      expect(cubit.state.editingAddress?.id, 7);
      expect(cubit.state.isDefault, isTrue);
      expect(cubit.state.isDefaultLocked, isTrue);

      // Mencoba mematikan isDefault pada alamat utama wajib diabaikan
      cubit.setIsDefault(false);
      expect(cubit.state.isDefault, isTrue);

      // Saat membuka picker kecamatan di mode Edit, wajib mengirim provinceId untuk self-healing
      await cubit.loadSubdistrictsForSelectedCity();
      verify(() => mockRepo.fetchSubdistricts(101, provinceId: 10)).called(1);
      await cubit.close();
    });

    test('mode Edit memilih ulang provinsi atau kota yang sama mempertahankan pilihan turunan & memuat ulang list', () async {
      final editingAddress = UserAddressModel.fromJson(
        ProfileAddressHelpFixtures.addressJson(id: 7, isDefault: false),
      );
      when(() => mockRepo.fetchProvinces()).thenAnswer(
        (_) async => const ApiSuccess([RegionItem(id: 10, name: 'JAWA TENGAH')]),
      );
      when(() => mockRepo.fetchCities(10)).thenAnswer(
        (_) async => const ApiSuccess([RegionItem(id: 101, name: 'KAB. CILACAP')]),
      );
      when(() => mockRepo.fetchSubdistricts(101, provinceId: 10)).thenAnswer(
        (_) async => const ApiSuccess([RegionItem(id: 1001, name: 'CILACAP SELATAN')]),
      );

      final cubit = AddressFormCubit(mockRepo);
      await cubit.initializeEdit(addressId: 7, initialAddress: editingAddress);

      await cubit.selectProvince(const RegionItem(id: 10, name: 'JAWA TENGAH'));
      expect(cubit.state.selectedCity?.id, 101);
      expect(cubit.state.selectedSubdistrict?.id, 1001);
      expect(cubit.state.cities, const [RegionItem(id: 101, name: 'KAB. CILACAP')]);

      await cubit.selectCity(const RegionItem(id: 101, name: 'KAB. CILACAP'));
      expect(cubit.state.selectedSubdistrict?.id, 1001);
      expect(cubit.state.subdistricts, const [RegionItem(id: 1001, name: 'CILACAP SELATAN')]);
      await cubit.close();
    });

    test('selectCity mencegah stale callback overwrite saat ganti kota cepat', () async {
      final slowCityACompleter = Completer<ApiResult<List<RegionItem>>>();
      final fastCityBCompleter = Completer<ApiResult<List<RegionItem>>>();

      when(() => mockRepo.fetchProvinces()).thenAnswer(
        (_) async => const ApiSuccess([RegionItem(id: 10, name: 'JAWA TENGAH')]),
      );
      when(() => mockRepo.fetchCities(10)).thenAnswer(
        (_) async => const ApiSuccess([
          RegionItem(id: 101, name: 'KAB. CILACAP'),
          RegionItem(id: 102, name: 'KAB. BANYUMAS'),
        ]),
      );
      when(() => mockRepo.fetchSubdistricts(101, provinceId: 10))
          .thenAnswer((_) => slowCityACompleter.future);
      when(() => mockRepo.fetchSubdistricts(102, provinceId: 10))
          .thenAnswer((_) => fastCityBCompleter.future);

      final cubit = AddressFormCubit(mockRepo);
      await cubit.initializeCreate();
      await cubit.selectProvince(const RegionItem(id: 10, name: 'JAWA TENGAH'));

      unawaited(cubit.selectCity(const RegionItem(id: 101, name: 'KAB. CILACAP')));
      unawaited(cubit.selectCity(const RegionItem(id: 102, name: 'KAB. BANYUMAS')));

      fastCityBCompleter.complete(
        const ApiSuccess([RegionItem(id: 2001, name: 'PURWOKERTO SELATAN')]),
      );
      await Future<void>.delayed(Duration.zero);

      slowCityACompleter.complete(
        const ApiSuccess([RegionItem(id: 1001, name: 'CILACAP SELATAN')]),
      );
      await Future<void>.delayed(Duration.zero);

      expect(cubit.state.selectedCity?.id, 102);
      expect(cubit.state.subdistricts, const [RegionItem(id: 2001, name: 'PURWOKERTO SELATAN')]);
      await cubit.close();
    });

    test('initializeEdit menangani 404 isNotFound dan submit menangani 422 serta sukses', () async {
      when(() => mockRepo.getAddressById(99)).thenAnswer(
        (_) async => const ApiError(
          ServerFailure(message: 'Alamat tidak ditemukan', statusCode: 404, code: 'NOT_FOUND'),
        ),
      );
      final cubit404 = AddressFormCubit(mockRepo);
      await cubit404.initializeEdit(addressId: 99, initialAddress: null);
      expect(cubit404.state.isNotFound, isTrue);
      expect(cubit404.state.initialLoadFailure, isNotNull);
      await cubit404.close();

      final saved = UserAddressModel.fromJson(ProfileAddressHelpFixtures.addressJson(id: 5));
      when(() => mockRepo.fetchProvinces()).thenAnswer(
        (_) async => const ApiSuccess([RegionItem(id: 10, name: 'JAWA TENGAH')]),
      );
      when(() => mockRepo.fetchCities(10)).thenAnswer(
        (_) async => const ApiSuccess([RegionItem(id: 101, name: 'KAB. CILACAP')]),
      );
      when(() => mockRepo.fetchSubdistricts(101, provinceId: 10)).thenAnswer(
        (_) async => const ApiSuccess([RegionItem(id: 1001, name: 'CILACAP SELATAN')]),
      );
      var callCount = 0;
      when(() => mockRepo.createAddress(any())).thenAnswer((_) async {
        callCount++;
        if (callCount == 1) {
          return const ApiError(
            ValidationFailure(
              message: 'Validasi gagal',
              fieldErrors: {'postal_code': 'Kode pos 5 digit'},
            ),
          );
        }
        return ApiSuccess(saved);
      });

      final cubit = AddressFormCubit(mockRepo);
      await cubit.initializeCreate();
      await cubit.selectProvince(const RegionItem(id: 10, name: 'JAWA TENGAH'));
      await cubit.selectCity(const RegionItem(id: 101, name: 'KAB. CILACAP'));
      cubit.selectSubdistrict(const RegionItem(id: 1001, name: 'CILACAP SELATAN'));

      await cubit.submit(
        label: 'Rumah',
        recipientName: 'Dewi Anggrek',
        recipientPhone: '081299990001',
        postalCode: '53211',
        fullAddress: 'Jl. Anggrek No. 12, RT 02 RW 04',
        handlingNotes: null,
      );
      expect(cubit.state.submitFailure, isA<ValidationFailure>());

      await cubit.submit(
        label: 'Rumah',
        recipientName: 'Dewi Anggrek',
        recipientPhone: '081299990001',
        postalCode: '53211',
        fullAddress: 'Jl. Anggrek No. 12, RT 02 RW 04',
        handlingNotes: null,
      );
      expect(cubit.state.savedAddress?.id, 5);

      await cubit.close();
      // Guard isClosed memastikan tidak ada StateError setelah cubit ditutup
      await cubit.loadProvinces();
      await cubit.loadCitiesForSelectedProvince();
      await cubit.loadSubdistrictsForSelectedCity();
    });
  });
}
