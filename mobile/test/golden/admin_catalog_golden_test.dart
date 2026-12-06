import 'package:bloc_test/bloc_test.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:tunas_mekar_jaya/core/theme/app_theme.dart';
import 'package:tunas_mekar_jaya/features/admin_catalog/data/admin_category_model.dart';
import 'package:tunas_mekar_jaya/features/admin_catalog/data/admin_product_model.dart';
import 'package:tunas_mekar_jaya/features/admin_catalog/domain/product_image_picker_service.dart';
import 'package:tunas_mekar_jaya/features/admin_catalog/presentation/cubit/admin_catalog_list_cubit.dart';
import 'package:tunas_mekar_jaya/features/admin_catalog/presentation/cubit/admin_catalog_list_state.dart';
import 'package:tunas_mekar_jaya/features/admin_catalog/presentation/cubit/admin_category_cubit.dart';
import 'package:tunas_mekar_jaya/features/admin_catalog/presentation/cubit/admin_category_state.dart';
import 'package:tunas_mekar_jaya/features/admin_catalog/presentation/cubit/admin_product_form_cubit.dart';
import 'package:tunas_mekar_jaya/features/admin_catalog/presentation/cubit/admin_product_form_state.dart';
import 'package:tunas_mekar_jaya/features/admin_catalog/presentation/pages/admin_catalog_page.dart';
import 'package:tunas_mekar_jaya/features/admin_catalog/presentation/pages/admin_category_list_page.dart';
import 'package:tunas_mekar_jaya/features/admin_catalog/presentation/pages/admin_product_form_page.dart';

import '../fixtures/admin_catalog_fixtures.dart';
import '../helpers/golden_test_helper.dart';

class _MockCatalogListCubit extends MockCubit<AdminCatalogListState>
    implements AdminCatalogListCubit {}

class _MockCategoryCubit extends MockCubit<AdminCategoryState>
    implements AdminCategoryCubit {}

class _MockProductFormCubit extends MockCubit<AdminProductFormState>
    implements AdminProductFormCubit {}

class _MockImagePicker extends Mock implements ProductImagePickerService {}

void main() {
  late _MockCatalogListCubit catalogListCubit;
  late _MockCategoryCubit categoryCubit;
  late _MockProductFormCubit productFormCubit;
  late _MockImagePicker imagePicker;

  setUpAll(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    await loadAppFontsForGolden();
  });

  setUp(() {
    catalogListCubit = _MockCatalogListCubit();
    categoryCubit = _MockCategoryCubit();
    productFormCubit = _MockProductFormCubit();
    imagePicker = _MockImagePicker();
  });

  Widget buildGoldenApp(Widget child) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      theme: AppTheme.light,
      themeMode: ThemeMode.light,
      home: child,
    );
  }

  group('E2-S1b Admin Catalog Golden Tests (402x874 Light Mode — DESIGN.md)', () {
    testWidgets('golden: 01 AdminCatalogPage loaded', (tester) async {
      configureGoldenViewport(tester);
      final p1 = AdminProductModel.fromJson(
        AdminCatalogFixtures.productJson(id: 1, name: 'Monstera Deliciosa', stock: 3, protective: true),
      );
      final p2 = AdminProductModel.fromJson(
        AdminCatalogFixtures.productJson(id: 2, name: 'Pot Terakota 20 cm', price: 35000, stock: 18, protective: false),
      );
      final p3 = AdminProductModel.fromJson(
        AdminCatalogFixtures.productJson(id: 3, name: 'Calathea Ornata', price: 85000, stock: 0, isArchived: true, isActive: false),
      );
      final state = AdminCatalogListState(products: [p1, p2, p3], total: 3, totalPages: 1);

      whenListen(
        catalogListCubit,
        Stream<AdminCatalogListState>.fromIterable([state]),
        initialState: state,
      );

      await tester.pumpWidget(
        buildGoldenApp(
          BlocProvider<AdminCatalogListCubit>.value(
            value: catalogListCubit,
            child: AdminCatalogPage(
              onOpenCategories: () {},
              onAddProduct: () {},
              onEditProduct: (_) {},
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      await expectLater(
        find.byType(MaterialApp),
        matchesGoldenFile('goldens/admin_catalog_loaded.png'),
      );
    });

    testWidgets('golden: 02 AdminCategoryListPage loaded', (tester) async {
      configureGoldenViewport(tester);
      final c1 = AdminCategoryModel.fromJson(
        AdminCatalogFixtures.categoryJson(id: 1, name: 'Tanaman Hias Daun', productCount: 8, archivedProductCount: 2),
      );
      final c2 = AdminCategoryModel.fromJson(
        AdminCatalogFixtures.categoryJson(id: 2, name: 'Pot & Media Tanam', productCount: 5, archivedProductCount: 0),
      );
      final state = AdminCategoryLoaded(categories: [c1, c2]);

      whenListen(
        categoryCubit,
        Stream<AdminCategoryState>.fromIterable([state]),
        initialState: state,
      );

      await tester.pumpWidget(
        buildGoldenApp(
          BlocProvider<AdminCategoryCubit>.value(
            value: categoryCubit,
            child: const AdminCategoryListPage(),
          ),
        ),
      );
      await tester.pumpAndSettle();

      await expectLater(
        find.byType(MaterialApp),
        matchesGoldenFile('goldens/admin_category_list_loaded.png'),
      );
    });

    testWidgets('golden: 03 AdminProductFormPage edit', (tester) async {
      configureGoldenViewport(tester);
      final c1 = AdminCategoryModel.fromJson(AdminCatalogFixtures.categoryJson());
      final p1 = AdminProductModel.fromJson(AdminCatalogFixtures.productJson(id: 1));
      final state = AdminProductFormState(
        categories: [c1],
        selectedCategoryId: c1.id,
        editingProduct: p1,
        images: p1.images,
        butuhKemasanProtektif: true,
        isActive: true,
      );

      whenListen(
        productFormCubit,
        Stream<AdminProductFormState>.fromIterable([state]),
        initialState: state,
      );

      await tester.pumpWidget(
        buildGoldenApp(
          BlocProvider<AdminProductFormCubit>.value(
            value: productFormCubit,
            child: AdminProductFormPage(
              isEditMode: true,
              editProductId: 1,
              imagePickerService: imagePicker,
              onSaved: () {},
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      await expectLater(
        find.byType(MaterialApp),
        matchesGoldenFile('goldens/admin_product_form_edit.png'),
      );
    });
  });
}
