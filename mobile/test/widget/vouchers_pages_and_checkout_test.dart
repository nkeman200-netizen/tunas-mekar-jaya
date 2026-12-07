import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:tunas_mekar_jaya/core/error/api_result.dart';
import 'package:tunas_mekar_jaya/core/error/app_failure.dart';
import 'package:tunas_mekar_jaya/core/theme/app_theme.dart';
import 'package:tunas_mekar_jaya/features/addresses/domain/address_repository.dart';
import 'package:tunas_mekar_jaya/features/cart_checkout/data/cart_checkout_models.dart';
import 'package:tunas_mekar_jaya/features/cart_checkout/domain/cart_checkout_entities.dart';
import 'package:tunas_mekar_jaya/features/cart_checkout/domain/cart_checkout_repository.dart';
import 'package:tunas_mekar_jaya/features/cart_checkout/presentation/cubit/checkout_cubit.dart';
import 'package:tunas_mekar_jaya/features/cart_checkout/presentation/pages/checkout_page.dart';
import 'package:tunas_mekar_jaya/features/storefront/domain/storefront_entities.dart';
import 'package:tunas_mekar_jaya/features/storefront/domain/storefront_repository.dart';
import 'package:tunas_mekar_jaya/features/storefront/presentation/cubit/storefront_home_cubit.dart';
import 'package:tunas_mekar_jaya/features/storefront/presentation/pages/storefront_home_page.dart';
import 'package:tunas_mekar_jaya/features/storefront/presentation/widgets/storefront_product_detail_content.dart';
import 'package:tunas_mekar_jaya/features/vouchers/data/vouchers_models.dart';
import 'package:tunas_mekar_jaya/features/vouchers/domain/voucher_entities.dart';
import 'package:tunas_mekar_jaya/features/vouchers/domain/vouchers_repository.dart';
import 'package:tunas_mekar_jaya/features/vouchers/presentation/cubit/owner_vouchers_cubit.dart';
import 'package:tunas_mekar_jaya/features/vouchers/presentation/pages/admin_owner_vouchers_page.dart';

import '../fixtures/cart_checkout_fixtures.dart';
import '../fixtures/vouchers_fixtures.dart';

class _MockVouchersRepository extends Mock implements VouchersRepository {}

class _MockCartCheckoutRepository extends Mock
    implements CartCheckoutRepository {}

class _MockAddressRepository extends Mock implements AddressRepository {}

class _MockStorefrontRepository extends Mock implements StorefrontRepository {}

void main() {
  late OwnerVoucher sampleFixed;
  late CheckoutVoucherValidation sampleValidation;
  late CartSummary sampleCart;
  late ShippingRatesResponse sampleRates;

  setUpAll(() {
    registerFallbackValue(OwnerVoucherFilter.all);
    registerFallbackValue(
      VoucherUpsertInput(
        code: 'FALLBACK',
        name: 'Fallback',
        discountType: VoucherDiscountType.fixed,
        discountValue: 10000,
        minPurchase: 0,
        quota: 10,
        startsAt: DateTime.utc(2026, 12, 1),
        expiresAt: DateTime.utc(2026, 12, 31),
        isActive: true,
      ),
    );
    registerFallbackValue(
      const ShippingRatesQuery(
        addressId: 1,
        mode: CheckoutMode.cart,
        cartItemIds: [101],
      ),
    );
    registerFallbackValue(
      const CheckoutSubmitInput(
        mode: CheckoutMode.cart,
        fulfillmentMethod: FulfillmentMethod.pickup,
        cartItemIds: [101],
      ),
    );
  });

  setUp(() {
    sampleFixed = OwnerVoucherModel.fromJson(VouchersFixtures.ownerVoucherFixedJson);
    sampleValidation = CheckoutVoucherValidationModel.fromJson(
      VouchersFixtures.checkoutValidationEnvelope['data'] as Map<String, dynamic>,
    );
    sampleCart = CartModel.fromJson(CartCheckoutFixtures.cartLoadedJson);
    sampleRates = ShippingRatesResponseModel.fromJson(
      CartCheckoutFixtures.shippingRatesJson,
    );
  });

  group('AdminOwnerVouchersPage & VoucherFormDialog', () {
    testWidgets('menampilkan daftar voucher, membuka dialog create & menjaga server error 409 di dialog', (tester) async {
      final repo = _MockVouchersRepository();
      when(
        () => repo.listOwnerVouchers(
          status: any(named: 'status'),
          search: any(named: 'search'),
          page: any(named: 'page'),
        ),
      ).thenAnswer(
        (_) async => ApiSuccess(
          PaginatedOwnerVouchers(
            items: [sampleFixed],
            page: 1,
            perPage: 20,
            total: 1,
            totalPages: 1,
          ),
        ),
      );
      when(() => repo.createVoucher(any())).thenAnswer(
        (_) async => const ApiError(
          ServerFailure(
            message: 'Kode voucher sudah terdaftar.',
            code: 'VOUCHER_CODE_EXISTS',
            statusCode: 409,
          ),
        ),
      );

      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light,
          home: BlocProvider<OwnerVouchersCubit>(
            create: (_) => OwnerVouchersCubit(repository: repo)..loadVouchers(),
            child: AdminOwnerVouchersPage(onBack: () {}),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('PANEN20K'), findsOneWidget);
      expect(find.text('12 / 50'), findsOneWidget);

      await tester.tap(find.byKey(const Key('owner_vouchers_add_btn')));
      await tester.pumpAndSettle();

      expect(find.byType(AlertDialog), findsOneWidget);
      await tester.enterText(find.byKey(const Key('voucher_form_code_field')), 'PANEN20K');
      await tester.enterText(find.byKey(const Key('voucher_form_name_field')), 'Duplikat');
      await tester.enterText(find.byKey(const Key('voucher_form_value_field')), '20000');
      await tester.enterText(find.byKey(const Key('voucher_form_quota_field')), '10');

      await tester.tap(find.byKey(const Key('voucher_form_submit_btn')));
      await tester.pumpAndSettle();

      // Dialog tetap terbuka dan menampilkan error server 409 agar input tidak hilang
      expect(find.byType(AlertDialog), findsOneWidget);
      expect(find.text('Kode voucher sudah terdaftar.'), findsOneWidget);
    });

    testWidgets('mode Edit mengunci kode saat usedCount > 0, validasi quota/name, & tombol toggle berfungsi', (tester) async {
      final repo = _MockVouchersRepository();
      when(
        () => repo.listOwnerVouchers(
          status: any(named: 'status'),
          search: any(named: 'search'),
          page: any(named: 'page'),
        ),
      ).thenAnswer(
        (_) async => ApiSuccess(
          PaginatedOwnerVouchers(
            items: [sampleFixed],
            page: 1,
            perPage: 20,
            total: 1,
            totalPages: 1,
          ),
        ),
      );
      when(() => repo.toggleVoucher(id: 10, isActive: false)).thenAnswer(
        (_) async => ApiSuccess(
          OwnerVoucherModel.fromJson({
            ...VouchersFixtures.ownerVoucherFixedJson,
            'is_active': false,
          }),
        ),
      );

      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light,
          home: BlocProvider<OwnerVouchersCubit>(
            create: (_) => OwnerVouchersCubit(repository: repo)..loadVouchers(),
            child: AdminOwnerVouchersPage(onBack: () {}),
          ),
        ),
      );
      await tester.pumpAndSettle();

      // Test tombol Nonaktifkan
      await tester.tap(find.byKey(const Key('voucher_toggle_btn_10')));
      await tester.pumpAndSettle();
      verify(() => repo.toggleVoucher(id: 10, isActive: false)).called(1);
      expect(find.text('Aktifkan'), findsOneWidget);

      // Buka dialog Edit
      await tester.tap(find.byKey(const Key('voucher_edit_btn_10')));
      await tester.pumpAndSettle();

      final codeField = tester.widget<TextFormField>(
        find.byKey(const Key('voucher_form_code_field')),
      );
      expect(codeField.enabled, false);

      await tester.enterText(find.byKey(const Key('voucher_form_name_field')), 'AB');
      await tester.enterText(find.byKey(const Key('voucher_form_quota_field')), '5');
      await tester.tap(find.byKey(const Key('voucher_form_submit_btn')));
      await tester.pumpAndSettle();

      expect(find.text('Nama voucher minimal 3 karakter.'), findsOneWidget);
      expect(find.text('Kuota harus antara 12 dan 1.000.000.'), findsOneWidget);
    });
  });

  group('CheckoutPage Voucher Section', () {
    testWidgets('memvalidasi voucher, menolak submit jika teks belum diterapkan, & menampilkan diskon di summary', (tester) async {
      final cartRepo = _MockCartCheckoutRepository();
      final addrRepo = _MockAddressRepository();

      when(() => addrRepo.listAddresses()).thenAnswer(
        (_) async => const ApiSuccess([CartCheckoutFixtures.addressPrimary]),
      );
      when(() => cartRepo.calculateShippingRates(any()))
          .thenAnswer((_) async => ApiSuccess(sampleRates));
      when(
        () => cartRepo.validateVoucher(
          code: 'PANEN20K',
          subtotal: any(named: 'subtotal'),
          shippingCost: any(named: 'shippingCost'),
          protectivePackagingFee: any(named: 'protectivePackagingFee'),
        ),
      ).thenAnswer((_) async => ApiSuccess(sampleValidation));

      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light,
          home: BlocProvider<CheckoutCubit>(
            create: (_) => CheckoutCubit(
              cartCheckoutRepository: cartRepo,
              addressRepository: addrRepo,
              args: CheckoutArgs.cart(items: [sampleCart.items.first]),
            )..initialize(),
            child: CheckoutPage(
              onBack: () {},
              onAddAddress: () async => false,
              onOrderCreated: (_) {},
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      // Scroll ke bagian Kode Voucher karena ListView bersifat lazy-built
      final voucherField = find.byKey(const Key('checkout_voucher_field'));
      await tester.scrollUntilVisible(
        voucherField,
        250,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.pumpAndSettle();

      // Ketik kode tapi langsung tekan Buat Pesanan tanpa Terapkan
      await tester.enterText(voucherField, 'PANEN20K');
      await tester.tap(find.byKey(const Key('checkout_submit_btn')));
      await tester.pumpAndSettle();

      verifyNever(() => cartRepo.checkout(any()));
      expect(
        find.textContaining('Klik "Terapkan" untuk memakai kode voucher'),
        findsOneWidget,
      );

      // Klik Terapkan
      final applyBtn = find.byKey(const Key('checkout_apply_voucher_btn'));
      await tester.ensureVisible(applyBtn);
      await tester.tap(applyBtn);
      await tester.pumpAndSettle();

      final discountRow = find.text('Diskon Voucher (PANEN20K)');
      await tester.scrollUntilVisible(
        discountRow,
        200,
        scrollable: find.byType(Scrollable).first,
      );
      expect(discountRow, findsOneWidget);
      expect(find.byKey(const Key('checkout_remove_voucher_btn')), findsOneWidget);
    });
  });

  group('Rekomendasi Produk Pelengkap Navigation', () {
    testWidgets('StorefrontProductDetailContent menavigasikan tap produk pelengkap ke onOpenProduct', (tester) async {
      const product = StorefrontProduct(
        id: 10,
        categoryId: 1,
        categoryName: 'Tanaman Hias Daun',
        name: 'Monstera Deliciosa',
        slug: 'monstera-deliciosa',
        description: 'Tanaman hias tropis.',
        price: 185000,
        stock: 8,
        weightGrams: 800,
        potSize: 'Pot 20 cm',
        leafCondition: 'Rimbun segar',
        growingMedium: 'Sekam Bakar',
        careTips: 'Siram rutin',
        butuhKemasanProtektif: true,
        primaryImageUrl: null,
        images: [],
        isFavorited: false,
      );
      const complementary = StorefrontProduct(
        id: 12,
        categoryId: 3,
        categoryName: 'Pupuk & Media',
        name: 'Pupuk Organik Cair 500ml',
        slug: 'pupuk-organik-cair',
        description: 'Pupuk nutrisi daun.',
        price: 35000,
        stock: 20,
        weightGrams: 500,
        potSize: null,
        leafCondition: null,
        growingMedium: null,
        careTips: null,
        butuhKemasanProtektif: false,
        primaryImageUrl: null,
        images: [],
        isFavorited: false,
      );
      StorefrontProduct? tapped;

      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light,
          home: Scaffold(
            body: StorefrontProductDetailContent(
              detail: const StorefrontProductDetail(
                product: product,
                favoriteCount: 2,
                relatedProducts: [complementary],
              ),
              onOpenProduct: (p) => tapped = p,
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      final card = find.text(complementary.name);
      await tester.drag(find.byType(ListView).first, const Offset(0, -800));
      await tester.pumpAndSettle();
      await tester.ensureVisible(card);
      await tester.pumpAndSettle();
      await tester.tap(card);
      expect(tapped?.id, complementary.id);
    });

    testWidgets('StorefrontHomePage menavigasikan tap blok Rekomendasi Produk Pelengkap ke onOpenProduct', (tester) async {
      final sfRepo = _MockStorefrontRepository();
      const complementary = StorefrontProduct(
        id: 21,
        categoryId: 3,
        categoryName: 'Media Tanam',
        name: 'Sekam Bakar Fermentasi',
        slug: 'sekam-bakar',
        description: 'Media tanam porositas tinggi.',
        price: 25000,
        stock: 15,
        weightGrams: 1000,
        potSize: null,
        leafCondition: null,
        growingMedium: 'Sekam Bakar',
        careTips: null,
        butuhKemasanProtektif: false,
        primaryImageUrl: null,
        images: [],
        isFavorited: false,
      );
      when(() => sfRepo.getHighlights()).thenAnswer(
        (_) async => const ApiSuccess(
          StorefrontHighlights(
            categories: [],
            popularProducts: [],
            latestProducts: [],
            complementaryProducts: [complementary],
            popularKeywords: [],
            growingMediumOptions: [],
          ),
        ),
      );

      StorefrontProduct? tapped;
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light,
          home: Scaffold(
            body: BlocProvider<StorefrontHomeCubit>(
              create: (_) => StorefrontHomeCubit(sfRepo)..loadHighlights(),
              child: StorefrontHomePage(
                onOpenExplore: () {},
                onSelectCategory: (_) {},
                onOpenProduct: (p) => tapped = p,
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      final card = find.text(complementary.name);
      await tester.ensureVisible(card);
      await tester.tap(card);
      expect(tapped?.id, complementary.id);
    });
  });
}
