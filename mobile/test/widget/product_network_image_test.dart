import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:tunas_mekar_jaya/core/error/api_result.dart';
import 'package:tunas_mekar_jaya/core/theme/app_colors.dart';
import 'package:tunas_mekar_jaya/core/theme/app_theme.dart';
import 'package:tunas_mekar_jaya/core/widgets/product_network_image.dart';
import 'package:tunas_mekar_jaya/features/admin_catalog/domain/admin_product.dart';
import 'package:tunas_mekar_jaya/features/admin_catalog/domain/admin_product_image.dart';
import 'package:tunas_mekar_jaya/features/admin_catalog/presentation/widgets/admin_product_card.dart';
import 'package:tunas_mekar_jaya/features/cart_checkout/domain/cart_checkout_entities.dart';
import 'package:tunas_mekar_jaya/features/cart_checkout/domain/cart_checkout_repository.dart';
import 'package:tunas_mekar_jaya/features/cart_checkout/presentation/cubit/cart_cubit.dart';
import 'package:tunas_mekar_jaya/features/cart_checkout/presentation/pages/cart_page.dart';
import 'package:tunas_mekar_jaya/features/storefront/domain/storefront_entities.dart';
import 'package:tunas_mekar_jaya/features/storefront/domain/storefront_repository.dart';
import 'package:tunas_mekar_jaya/features/storefront/presentation/cubit/customer_favorites_cubit.dart';
import 'package:tunas_mekar_jaya/features/storefront/presentation/pages/customer_favorites_page.dart';
import 'package:tunas_mekar_jaya/features/storefront/presentation/widgets/storefront_product_card.dart';
import 'package:tunas_mekar_jaya/features/storefront/presentation/widgets/storefront_product_detail_content.dart';

class _MockStorefrontRepository extends Mock implements StorefrontRepository {}

class _MockCartCheckoutRepository extends Mock
    implements CartCheckoutRepository {}

void main() {
  const sampleStorefrontProduct = StorefrontProduct(
    id: 1,
    categoryId: 1,
    categoryName: 'Tanaman Hias Daun',
    name: 'Monstera Deliciosa Pot 20cm',
    slug: 'monstera-deliciosa',
    description: 'Tanaman sehat berdaun sobek alami.',
    price: 145000,
    stock: 10,
    weightGrams: 1200,
    potSize: 'Pot 20 cm',
    leafCondition: 'Segar',
    growingMedium: 'Sekam bakar',
    careTips: 'Siram 2x seminggu.',
    butuhKemasanProtektif: true,
    primaryImageUrl: '/uploads/products/monstera-real.jpg',
    images: [
      StorefrontProductImage(
        id: 10,
        productId: 1,
        imageUrl: '/uploads/products/monstera-real.jpg',
        isPrimary: true,
        sortOrder: 0,
      ),
    ],
    isFavorited: false,
  );

  group('ProductNetworkImage', () {
    testWidgets('merender Image.network dengan URL ter-resolve saat path relatif valid',
        (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light,
          home: const Scaffold(
            body: SizedBox(
              width: 120,
              height: 90,
              child: ProductNetworkImage(
                imageUrl: '/uploads/products/monstera-real.jpg',
              ),
            ),
          ),
        ),
      );

      final imageFinder = find.byType(Image);
      expect(imageFinder, findsOneWidget);
      final widget = tester.widget<Image>(imageFinder);
      expect(
        (widget.image as NetworkImage).url,
        'http://10.0.2.2:8080/uploads/products/monstera-real.jpg',
      );
    });

    testWidgets('menampilkan ikon fallback ketika imageUrl null atau tidak valid',
        (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light,
          home: const Scaffold(
            body: Column(
              children: [
                SizedBox(
                  width: 60,
                  height: 60,
                  child: ProductNetworkImage(imageUrl: null),
                ),
                SizedBox(
                  width: 60,
                  height: 60,
                  child: ProductNetworkImage(imageUrl: '//evil.example/a.jpg'),
                ),
              ],
            ),
          ),
        ),
      );

      expect(find.byType(Image), findsNothing);
      expect(find.byIcon(Icons.eco_outlined), findsNWidgets(2));
    });
  });

  group('Integrasi Foto Produk pada Layar Utama', () {
    testWidgets('StorefrontProductCard merender Image.network dari primaryImageUrl',
        (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light,
          home: Scaffold(
            body: SizedBox(
              width: 180,
              height: 240,
              child: StorefrontProductCard(
                product: sampleStorefrontProduct,
                onTap: () {},
              ),
            ),
          ),
        ),
      );

      expect(find.byType(Image), findsOneWidget);
      final img = tester.widget<Image>(find.byType(Image));
      expect(
        (img.image as NetworkImage).url,
        'http://10.0.2.2:8080/uploads/products/monstera-real.jpg',
      );
    });

    testWidgets(
        'StorefrontProductDetailContent merender Image.network dari primaryImageUrl',
        (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light,
          home: Scaffold(
            body: StorefrontProductDetailContent(
              detail: const StorefrontProductDetail(
                product: sampleStorefrontProduct,
                favoriteCount: 3,
                relatedProducts: [],
                ratingBreakdown: {5: 0, 4: 0, 3: 0, 2: 0, 1: 0},
                recentReviews: [],
              ),
              onOpenProduct: (_) {},
            ),
          ),
        ),
      );

      expect(find.byType(Image), findsOneWidget);
    });

    testWidgets('CustomerFavoritesPage merender Image.network pada item favorit',
        (tester) async {
      final repo = _MockStorefrontRepository();
      when(() => repo.listFavorites()).thenAnswer(
        (_) async => const ApiSuccess(
          StorefrontPaginatedProducts(
            items: [sampleStorefrontProduct],
            page: 1,
            perPage: 20,
            total: 1,
            totalPages: 1,
          ),
        ),
      );

      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light,
          home: Scaffold(
            body: BlocProvider<CustomerFavoritesCubit>(
              create: (_) => CustomerFavoritesCubit(repo)..loadFavorites(),
              child: CustomerFavoritesPage(
                onOpenProduct: (_) {},
                onExplore: () {},
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.byType(Image), findsOneWidget);
    });

    testWidgets('AdminProductCard merender Image.network dari primaryImageUrl',
        (tester) async {
      const adminProduct = AdminProduct(
        id: 1,
        categoryId: 1,
        categoryName: 'Tanaman Hias Daun',
        name: 'Monstera Deliciosa Pot 20cm',
        slug: 'monstera-deliciosa',
        description: 'Deskripsi lengkap tanaman.',
        price: 145000,
        stock: 10,
        weightGrams: 1200,
        butuhKemasanProtektif: true,
        isActive: true,
        isArchived: false,
        images: [
          AdminProductImage(
            id: 1,
            productId: 1,
            imageUrl: '/uploads/products/monstera-real.jpg',
            isPrimary: true,
            sortOrder: 0,
          ),
        ],
      );

      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light,
          home: Scaffold(
            body: AdminProductCard(
              product: adminProduct,
              isMutating: false,
              actionsLocked: false,
              onAdjustStock: () {},
              onEdit: () {},
              onArchive: () {},
              onRestore: () {},
            ),
          ),
        ),
      );

      expect(find.byType(Image), findsOneWidget);
    });

    testWidgets('CartPage merender Image.network dari productImageUrl item',
        (tester) async {
      final repo = _MockCartCheckoutRepository();
      when(() => repo.getCart()).thenAnswer(
        (_) async => const ApiSuccess(
          CartSummary(
            items: [
              CartItem(
                id: 10,
                productId: 1,
                productName: 'Monstera Deliciosa Pot 20cm',
                productSlug: 'monstera-deliciosa',
                productImageUrl: '/uploads/products/monstera-real.jpg',
                unitPrice: 145000,
                stock: 10,
                weightGrams: 1200,
                butuhKemasanProtektif: true,
                quantity: 1,
                lineSubtotal: 145000,
                isAvailable: true,
              ),
            ],
            totalItems: 1,
            totalQuantity: 1,
            subtotal: 145000,
          ),
        ),
      );

      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light,
          home: BlocProvider<CartCubit>(
            create: (_) => CartCubit(repo)..loadCart(),
            child: CartPage(
              onBack: () {},
              onExplore: () {},
              onCheckout: (_) {},
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.byType(Image), findsOneWidget);
      expect(AppColors.surfaceBotanicalTint, isNotNull);
    });
  });
}
