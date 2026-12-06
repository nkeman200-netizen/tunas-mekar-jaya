import 'package:bloc_test/bloc_test.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:tunas_mekar_jaya/core/error/api_result.dart';
import 'package:tunas_mekar_jaya/core/error/app_failure.dart';
import 'package:tunas_mekar_jaya/features/help/domain/help_repository.dart';
import 'package:tunas_mekar_jaya/features/help/domain/store_help_info.dart';
import 'package:tunas_mekar_jaya/features/help/presentation/cubit/help_cubit.dart';
import 'package:tunas_mekar_jaya/features/help/presentation/cubit/help_state.dart';

class _MockHelpRepository extends Mock implements HelpRepository {}

void main() {
  late _MockHelpRepository mockRepo;

  const sampleInfo = StoreHelpInfo(
    storeName: 'Tunas Mekar Jaya',
    whatsappNumber: '6281200000000',
    whatsappUrl: 'https://wa.me/6281200000000',
    storeAddress: 'Cilacap, Jawa Tengah',
  );

  setUp(() {
    mockRepo = _MockHelpRepository();
  });

  group('HelpCubit', () {
    blocTest<HelpCubit, HelpState>(
      'loadStoreHelp emits [Loading, Loaded] saat sukses',
      build: () {
        when(() => mockRepo.fetchStoreHelp()).thenAnswer((_) async => const ApiSuccess(sampleInfo));
        return HelpCubit(mockRepo);
      },
      act: (cubit) => cubit.loadStoreHelp(),
      expect: () => [
        const HelpLoading(),
        const HelpLoaded(sampleInfo),
      ],
    );

    blocTest<HelpCubit, HelpState>(
      'loadStoreHelp emits [Loading, Failure] saat 503 atau offline',
      build: () {
        when(() => mockRepo.fetchStoreHelp()).thenAnswer(
          (_) async => const ApiError(
            NetworkFailure(message: 'Tidak dapat terhubung ke server.'),
          ),
        );
        return HelpCubit(mockRepo);
      },
      act: (cubit) => cubit.loadStoreHelp(),
      expect: () => [
        const HelpLoading(),
        const HelpFailure(NetworkFailure(message: 'Tidak dapat terhubung ke server.')),
      ],
    );
  });
}
