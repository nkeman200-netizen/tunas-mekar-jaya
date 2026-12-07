# Rencana Implementasi: E3-S2a (Issue #47) — Backend REST API Ulasan, Foto Testimoni, Agregasi Rating, & Moderasi Owner

## Urutan Kerja Bottom-Up (Strict TDD)
1. **Migrasi & Model:** `2026-12-07-000014_CreateReviewsAndRatingColumns.php`, `ReviewModel.php`, `ReviewImageModel.php`.
2. **DTO & Service:** `ReviewDto.php`, `ReviewService.php`, `Services.php` (`reviewImageStorage`, `reviewService`).
3. **Controllers & Routing:** `ProductReviewController.php`, `OrderReviewController.php`, `AdminReviewController.php`, `Routes.php`.
4. **Enrichment Eksisting:** `StorefrontCatalogService.php`, `OrderQuerySupport.php`, `OrderDto.php`.
5. **Kontrak OpenAPI & Quality Gate:** `docs/api/openapi.json`, PHPUnit (`ReviewServiceTest.php` + `ReviewsAndModerationApiTest.php`), `php -l`, 3 skrip audit OpenAPI, & Adversarial Code Review.
