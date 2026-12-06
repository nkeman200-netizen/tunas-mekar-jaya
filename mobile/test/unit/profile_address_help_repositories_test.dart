import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:tunas_mekar_jaya/core/error/api_result.dart';
import 'package:tunas_mekar_jaya/core/error/app_failure.dart';
import 'package:tunas_mekar_jaya/features/addresses/data/address_remote_datasource.dart';
import 'package:tunas_mekar_jaya/features/addresses/data/address_repository_impl.dart';
import 'package:tunas_mekar_jaya/features/addresses/domain/address_upsert_input.dart';
import 'package:tunas_mekar_jaya/features/help/data/help_remote_datasource.dart';
import 'package:tunas_mekar_jaya/features/help/data/help_repository_impl.dart';
import 'package:tunas_mekar_jaya/features/help/data/platform_url_launcher_service.dart';
import 'package:tunas_mekar_jaya/features/profile/data/profile_remote_datasource.dart';
import 'package:tunas_mekar_jaya/features/profile/data/profile_repository_impl.dart';

import '../fixtures/profile_address_help_fixtures.dart';

class _MockDio extends Mock implements Dio {}

void main() {
  late _MockDio mockDio;

  setUp(() {
    mockDio = _MockDio();
  });

  group('ProfileRepositoryImpl', () {
    test('updateProfile mengirim phone: null eksplisit saat kosong agar server menghapus nomor', () async {
      when(
        () => mockDio.put<Map<String, dynamic>>(
          '/profile',
          data: {'name': 'Dewi Baru', 'phone': null},
        ),
      ).thenAnswer(
        (_) async => Response(
          requestOptions: RequestOptions(path: '/profile'),
          statusCode: 200,
          data: ProfileAddressHelpFixtures.profileResponse(name: 'Dewi Baru', phone: null),
        ),
      );

      final repo = ProfileRepositoryImpl(ProfileRemoteDataSource(mockDio));
      final res = await repo.updateProfile(name: 'Dewi Baru', phone: '   ');

      expect(res, isA<ApiSuccess>());
      final user = (res as ApiSuccess).data;
      expect(user.name, 'Dewi Baru');
      expect(user.phone, isNull);
    });
  });

  group('AddressRepositoryImpl', () {
    test('fetchSubdistricts mengirim query province_id opsional untuk cold-cache self-healing', () async {
      when(
        () => mockDio.get<Map<String, dynamic>>(
          '/regions/subdistricts',
          queryParameters: {'city_id': 101, 'province_id': 10},
        ),
      ).thenAnswer(
        (_) async => Response(
          requestOptions: RequestOptions(path: '/regions/subdistricts'),
          statusCode: 200,
          data: ProfileAddressHelpFixtures.subdistrictsResponse(cityId: 101),
        ),
      );

      final repo = AddressRepositoryImpl(AddressRemoteDataSource(mockDio));
      final res = await repo.fetchSubdistricts(101, provinceId: 10);

      expect(res, isA<ApiSuccess>());
      expect((res as ApiSuccess).data.first.id, 1001);
    });

    test('getAddressById memetakan 404 menjadi ServerFailure(statusCode: 404)', () async {
      final reqOpts = RequestOptions(path: '/addresses/99');
      when(() => mockDio.get<Map<String, dynamic>>('/addresses/99')).thenThrow(
        DioException(
          requestOptions: reqOpts,
          type: DioExceptionType.badResponse,
          response: Response(
            requestOptions: reqOpts,
            statusCode: 404,
            data: {'status': 'error', 'code': 'NOT_FOUND', 'message': 'Alamat tidak ditemukan.'},
          ),
        ),
      );

      final repo = AddressRepositoryImpl(AddressRemoteDataSource(mockDio));
      final res = await repo.getAddressById(99);

      expect(res, isA<ApiError>());
      final failure = (res as ApiError).failure;
      expect(failure, isA<ServerFailure>());
      expect(failure.statusCode, 404);
      expect(failure.code, 'NOT_FOUND');
    });

    test('createAddress memetakan 422 menjadi ValidationFailure dengan fieldErrors', () async {
      final reqOpts = RequestOptions(path: '/addresses');
      when(
        () => mockDio.post<Map<String, dynamic>>(
          '/addresses',
          data: any(named: 'data'),
        ),
      ).thenThrow(
        DioException(
          requestOptions: reqOpts,
          type: DioExceptionType.badResponse,
          response: Response(
            requestOptions: reqOpts,
            statusCode: 422,
            data: {
              'status': 'error',
              'code': 'VALIDATION_ERROR',
              'message': 'Maksimal 10 alamat tersimpan per akun.',
              'errors': {'addresses': 'Maksimal 10 alamat tersimpan per akun.'},
            },
          ),
        ),
      );

      final repo = AddressRepositoryImpl(AddressRemoteDataSource(mockDio));
      final res = await repo.createAddress(
        const AddressUpsertInput(
          recipientName: 'Dewi',
          recipientPhone: '08123456789',
          provinceId: 10,
          cityId: 101,
          subdistrictId: 1001,
          fullAddress: 'Jl. Anggrek No. 1',
        ),
      );

      expect(res, isA<ApiError>());
      final failure = (res as ApiError).failure;
      expect(failure, isA<ValidationFailure>());
      expect((failure as ValidationFailure).fieldErrors['addresses'], contains('10'));
    });
  });

  group('HelpRepositoryImpl & UrlLauncher Validation', () {
    test('fetchStoreHelp memakai skipAuth: true agar publik aman', () async {
      when(
        () => mockDio.get<Map<String, dynamic>>(
          '/store/help',
          options: any(named: 'options'),
        ),
      ).thenAnswer(
        (_) async => Response(
          requestOptions: RequestOptions(path: '/store/help'),
          statusCode: 200,
          data: ProfileAddressHelpFixtures.storeHelpResponse(),
        ),
      );

      final repo = HelpRepositoryImpl(HelpRemoteDataSource(mockDio));
      final res = await repo.fetchStoreHelp();

      expect(res, isA<ApiSuccess>());
      expect((res as ApiSuccess).data.whatsappNumber, '6281200000000');

      final captured = verify(
        () => mockDio.get<Map<String, dynamic>>(
          '/store/help',
          options: captureAny(named: 'options'),
        ),
      ).captured.single as Options;
      expect(captured.extra?['skipAuth'], isTrue);
    });

    test('PlatformUrlLauncherService menolak skema non-https dan host selain WhatsApp', () {
      expect(PlatformUrlLauncherService.isAllowedWhatsappUri(Uri.parse('https://wa.me/6281200000000')), isTrue);
      expect(PlatformUrlLauncherService.isAllowedWhatsappUri(Uri.parse('https://api.whatsapp.com/send?phone=62812')), isTrue);
      expect(PlatformUrlLauncherService.isAllowedWhatsappUri(Uri.parse('javascript:alert(1)')), isFalse);
      expect(PlatformUrlLauncherService.isAllowedWhatsappUri(Uri.parse('http://wa.me/62812')), isFalse);
      expect(PlatformUrlLauncherService.isAllowedWhatsappUri(Uri.parse('https://evil.example/phish')), isFalse);
    });
  });
}
