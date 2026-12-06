import 'package:bloc_test/bloc_test.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:tunas_mekar_jaya/core/error/api_result.dart';
import 'package:tunas_mekar_jaya/core/error/app_failure.dart';
import 'package:tunas_mekar_jaya/features/addresses/data/user_address_model.dart';
import 'package:tunas_mekar_jaya/features/addresses/domain/address_repository.dart';
import 'package:tunas_mekar_jaya/features/addresses/domain/user_address.dart';
import 'package:tunas_mekar_jaya/features/addresses/presentation/cubit/address_list_cubit.dart';
import 'package:tunas_mekar_jaya/features/addresses/presentation/cubit/address_list_state.dart';

import '../fixtures/profile_address_help_fixtures.dart';

class _MockAddressRepository extends Mock implements AddressRepository {}

void main() {
  late _MockAddressRepository mockRepo;
  late List<UserAddress> twoAddresses;

  setUp(() {
    mockRepo = _MockAddressRepository();
    twoAddresses = [
      UserAddressModel.fromJson(ProfileAddressHelpFixtures.addressJson(id: 1, isDefault: true)),
      UserAddressModel.fromJson(ProfileAddressHelpFixtures.addressJson(id: 2, label: 'Kantor', isDefault: false)),
    ];
  });

  group('AddressListCubit', () {
    blocTest<AddressListCubit, AddressListState>(
      'loadAddresses emits [Loading, Loaded]',
      build: () {
        when(() => mockRepo.listAddresses()).thenAnswer((_) async => ApiSuccess(twoAddresses));
        return AddressListCubit(mockRepo);
      },
      act: (cubit) => cubit.loadAddresses(),
      expect: () => [
        const AddressListLoading(),
        AddressListLoaded(addresses: twoAddresses),
      ],
    );

    blocTest<AddressListCubit, AddressListState>(
      'deleteAddress memuat ulang daftar dari server setelah hapus agar auto-promote sinkron',
      build: () {
        final promotedRemaining = [
          UserAddressModel.fromJson(ProfileAddressHelpFixtures.addressJson(id: 2, label: 'Kantor', isDefault: true)),
        ];
        when(() => mockRepo.deleteAddress(1)).thenAnswer((_) async => const ApiSuccess<void>(null));
        when(() => mockRepo.listAddresses()).thenAnswer((_) async => ApiSuccess(promotedRemaining));
        return AddressListCubit(mockRepo)..emitForTest(AddressListLoaded(addresses: twoAddresses));
      },
      act: (cubit) => cubit.deleteAddress(1),
      verify: (_) {
        verify(() => mockRepo.deleteAddress(1)).called(1);
        verify(() => mockRepo.listAddresses()).called(1);
      },
      expect: () => [
        AddressListLoaded(addresses: twoAddresses, mutatingAddressId: 1),
        AddressListLoaded(
          addresses: [
            UserAddressModel.fromJson(ProfileAddressHelpFixtures.addressJson(id: 2, label: 'Kantor', isDefault: true)),
          ],
        ),
      ],
    );

    blocTest<AddressListCubit, AddressListState>(
      'setDefaultAddress menangani 404 dengan memuat ulang daftar dan memberi mutationFailure',
      build: () {
        when(() => mockRepo.setDefaultAddress(99)).thenAnswer(
          (_) async => const ApiError(
            ServerFailure(message: 'Alamat tidak ditemukan.', code: 'NOT_FOUND', statusCode: 404),
          ),
        );
        when(() => mockRepo.listAddresses()).thenAnswer((_) async => ApiSuccess([twoAddresses.first]));
        return AddressListCubit(mockRepo)..emitForTest(AddressListLoaded(addresses: twoAddresses));
      },
      act: (cubit) => cubit.setDefaultAddress(99),
      verify: (_) {
        verify(() => mockRepo.listAddresses()).called(1);
      },
    );
  });
}
