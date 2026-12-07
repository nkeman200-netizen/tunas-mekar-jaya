# Rencana Implementasi: E3-S2b (Issue #49) — Mobile Flutter Ulasan Berfoto, Rating Etalase, & Moderasi Ulasan Admin

## Urutan Kerja Bottom-Up (Strict TDD)
1. **Core & Entity Extensions (Backward-Compatible):** `AppConfig.resolveMediaUrl`, `AppRoutes` (`productReviews`, `customerWriteReview`), `StorefrontProduct`, `StorefrontProductDetail`, `OrderItemSummary`, & model parsers.
2. **Feature `reviews/` Domain & Data:** `reviews_entities.dart`, `reviews_repository.dart`, `review_photo_picker_service.dart`, `reviews_models.dart`, `reviews_remote_datasource.dart`, `reviews_repository_impl.dart`, `device_review_photo_picker_service.dart`.
3. **Cubits:** `ProductReviewsCubit`, `WriteReviewCubit`, `AdminReviewsCubit` + state files.
4. **UI Pages & Widgets + Enrichment:** `ReviewCard`, `ProductReviewsPage`, `WriteReviewPage`, `AdminReviewsPage`, serta enrichment `StorefrontProductCard`, `StorefrontProductDetailContent`, `StorefrontProductDetailPage`, `OrderDetailItemsAndCostSection`, & `CustomerOrderDetailPage`.
5. **DI & Router Wiring + Quality Gate:** `app.dart`, `main.dart`, `app_router.dart`, unit/bloc/widget/golden tests, `flutter analyze`, APK debug build, & Adversarial Code Review.
