import 'package:flutter/material.dart';
import 'package:tunas_mekar_jaya/core/config/app_config.dart';
import 'package:tunas_mekar_jaya/core/theme/app_colors.dart';
import 'package:tunas_mekar_jaya/core/theme/app_spacing.dart';
import 'package:tunas_mekar_jaya/core/theme/app_typography.dart';
import 'package:tunas_mekar_jaya/features/orders/presentation/widgets/order_status_badge.dart';
import 'package:tunas_mekar_jaya/features/reviews/domain/reviews_entities.dart';

class StarRatingRow extends StatelessWidget {
  const StarRatingRow({
    required this.rating,
    this.size = 16,
    super.key,
  });

  final int rating;
  final double size;

  @override
  Widget build(BuildContext context) {
    final safe = rating.clamp(0, 5);
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: List.generate(5, (idx) {
        final filled = idx < safe;
        return Icon(
          filled ? Icons.star_rounded : Icons.star_border_rounded,
          size: size,
          color: filled ? AppColors.stateWarning : AppColors.borderSubtle,
        );
      }),
    );
  }
}

Future<void> showReviewPhotoLightbox(
  BuildContext context, {
  required String rawUrl,
}) {
  final resolved = AppConfig.resolveMediaUrl(rawUrl);
  return showDialog<void>(
    context: context,
    builder: (ctx) => Dialog(
      backgroundColor: AppColors.surfaceCard,
      insetPadding: const EdgeInsets.all(AppSpacing.md),
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.smMd),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Align(
              alignment: Alignment.centerRight,
              child: IconButton(
                tooltip: 'Tutup Pratinjau',
                onPressed: () => Navigator.of(ctx).pop(),
                icon: const Icon(Icons.close),
              ),
            ),
            ConstrainedBox(
              constraints: const BoxConstraints(maxHeight: 420),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(AppSpacing.radiusButton),
                child: resolved == null
                    ? const _PhotoFallbackBox(size: 160)
                    : Image.network(
                        resolved,
                        fit: BoxFit.contain,
                        errorBuilder: (_, _, _) =>
                            const _PhotoFallbackBox(size: 160),
                      ),
              ),
            ),
          ],
        ),
      ),
    ),
  );
}

class ReviewPhotoThumbnailRow extends StatelessWidget {
  const ReviewPhotoThumbnailRow({
    required this.images,
    this.thumbSize = 64,
    super.key,
  });

  final List<ReviewImageItem> images;
  final double thumbSize;

  @override
  Widget build(BuildContext context) {
    if (images.isEmpty) {
      return const SizedBox.shrink();
    }

    return Wrap(
      spacing: AppSpacing.sm,
      runSpacing: AppSpacing.sm,
      children: [
        for (final img in images)
          _ReviewPhotoThumb(
            image: img,
            size: thumbSize,
            onTap: () => showReviewPhotoLightbox(context, rawUrl: img.imageUrl),
          ),
      ],
    );
  }
}

class _ReviewPhotoThumb extends StatelessWidget {
  const _ReviewPhotoThumb({
    required this.image,
    required this.size,
    required this.onTap,
  });

  final ReviewImageItem image;
  final double size;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final resolved = AppConfig.resolveMediaUrl(image.imageUrl);
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(AppSpacing.radiusButton),
      child: Container(
        width: size,
        height: size,
        decoration: BoxDecoration(
          color: AppColors.surfaceBotanicalTint,
          borderRadius: BorderRadius.circular(AppSpacing.radiusButton),
          border: Border.all(color: AppColors.borderSubtle),
        ),
        clipBehavior: Clip.antiAlias,
        child: resolved == null
            ? _PhotoFallbackBox(size: size)
            : Image.network(
                resolved,
                width: size,
                height: size,
                fit: BoxFit.cover,
                errorBuilder: (_, _, _) => _PhotoFallbackBox(size: size),
              ),
      ),
    );
  }
}

class _PhotoFallbackBox extends StatelessWidget {
  const _PhotoFallbackBox({required this.size});

  final double size;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      color: AppColors.surfaceBotanicalTint,
      alignment: Alignment.center,
      child: const Icon(
        Icons.broken_image_outlined,
        color: AppColors.inkSecondary,
      ),
    );
  }
}

class PublicReviewCard extends StatelessWidget {
  const PublicReviewCard({required this.review, super.key});

  final PublicReviewItem review;

  @override
  Widget build(BuildContext context) {
    final dateText = OrderStatusHelper.formatShortDate(review.createdAt);
    final comment = review.comment?.trim();

    return Container(
      padding: const EdgeInsets.all(AppSpacing.md),
      decoration: BoxDecoration(
        color: AppColors.surfaceCard,
        borderRadius: BorderRadius.circular(AppSpacing.radiusCard),
        border: Border.all(color: AppColors.borderSubtle),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  review.reviewerName,
                  style: AppTypography.body.copyWith(fontWeight: FontWeight.w600),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              if (dateText.isNotEmpty)
                Text(dateText, style: AppTypography.caption),
            ],
          ),
          const SizedBox(height: 4),
          StarRatingRow(rating: review.rating),
          if (comment != null && comment.isNotEmpty) ...[
            const SizedBox(height: AppSpacing.sm),
            Text(comment, style: AppTypography.body),
          ],
          if (review.images.isNotEmpty) ...[
            const SizedBox(height: AppSpacing.sm),
            ReviewPhotoThumbnailRow(images: review.images),
          ],
        ],
      ),
    );
  }
}

class AdminReviewCard extends StatelessWidget {
  const AdminReviewCard({
    required this.review,
    required this.isOwner,
    required this.isMutating,
    required this.onHidePressed,
    required this.onUnhidePressed,
    super.key,
  });

  final AdminReviewItem review;
  final bool isOwner;
  final bool isMutating;
  final VoidCallback onHidePressed;
  final VoidCallback onUnhidePressed;

  @override
  Widget build(BuildContext context) {
    final dateText = OrderStatusHelper.formatShortDate(review.createdAt);
    final comment = review.comment?.trim();

    return Container(
      padding: const EdgeInsets.all(AppSpacing.md),
      decoration: BoxDecoration(
        color: review.isHidden
            ? AppColors.surfaceWarmPaper
            : AppColors.surfaceCard,
        borderRadius: BorderRadius.circular(AppSpacing.radiusCard),
        border: Border.all(
          color: review.isHidden
              ? AppColors.stateWarning
              : AppColors.borderSubtle,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      review.productName.isNotEmpty
                          ? review.productName
                          : 'Produk #${review.productId}',
                      style: AppTypography.cardTitle.copyWith(fontSize: 15),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      review.orderCode.isNotEmpty
                          ? review.orderCode
                          : 'Pesanan #${review.orderId}',
                      style: AppTypography.tabularMeta.copyWith(
                        fontSize: 12,
                        color: AppColors.inkSecondary,
                      ),
                    ),
                  ],
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: AppSpacing.sm,
                  vertical: 4,
                ),
                decoration: BoxDecoration(
                  color: AppColors.surfaceBotanicalTint,
                  borderRadius: BorderRadius.circular(AppSpacing.radiusStatus),
                  border: Border.all(
                    color: review.isHidden
                        ? AppColors.stateWarning
                        : AppColors.stateSuccess,
                  ),
                ),
                child: Text(
                  review.isHidden ? 'Disembunyikan' : 'Tampil',
                  style: AppTypography.caption.copyWith(
                    color: review.isHidden
                        ? AppColors.stateWarning
                        : AppColors.stateSuccess,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.sm),
          Row(
            children: [
              StarRatingRow(rating: review.rating),
              const SizedBox(width: AppSpacing.sm),
              Expanded(
                child: Text(
                  review.customer.name,
                  style: AppTypography.caption.copyWith(
                    color: AppColors.inkPrimary,
                    fontWeight: FontWeight.w500,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              if (dateText.isNotEmpty)
                Text(dateText, style: AppTypography.caption),
            ],
          ),
          if (comment != null && comment.isNotEmpty) ...[
            const SizedBox(height: AppSpacing.sm),
            Text(comment, style: AppTypography.body),
          ] else ...[
            const SizedBox(height: AppSpacing.xs),
            Text(
              '(Tanpa komentar tertulis)',
              style: AppTypography.caption,
            ),
          ],
          if (review.images.isNotEmpty) ...[
            const SizedBox(height: AppSpacing.sm),
            ReviewPhotoThumbnailRow(images: review.images),
          ],
          if (review.isHidden &&
              review.hiddenReason != null &&
              review.hiddenReason!.trim().isNotEmpty) ...[
            const SizedBox(height: AppSpacing.sm),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(AppSpacing.sm),
              decoration: BoxDecoration(
                color: AppColors.surfaceCard,
                borderRadius: BorderRadius.circular(AppSpacing.radiusButton),
                border: Border.all(color: AppColors.borderSubtle),
              ),
              child: Text(
                'Alasan moderasi: ${review.hiddenReason}',
                style: AppTypography.caption.copyWith(
                  color: AppColors.stateWarning,
                ),
              ),
            ),
          ],
          if (isOwner) ...[
            const SizedBox(height: AppSpacing.smMd),
            Align(
              alignment: Alignment.centerRight,
              child: review.isHidden
                  ? OutlinedButton(
                      key: Key('admin_review_unhide_${review.id}'),
                      style: OutlinedButton.styleFrom(
                        minimumSize: const Size(44, 48),
                        foregroundColor: AppColors.stateSuccess,
                        side: const BorderSide(color: AppColors.stateSuccess),
                      ),
                      onPressed: isMutating ? null : onUnhidePressed,
                      child: isMutating
                          ? const SizedBox(
                              width: 16,
                              height: 16,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            )
                          : const Text('Tampilkan Lagi'),
                    )
                  : OutlinedButton(
                      key: Key('admin_review_hide_${review.id}'),
                      style: OutlinedButton.styleFrom(
                        minimumSize: const Size(44, 48),
                        foregroundColor: AppColors.stateWarning,
                        side: const BorderSide(color: AppColors.stateWarning),
                      ),
                      onPressed: isMutating ? null : onHidePressed,
                      child: isMutating
                          ? const SizedBox(
                              width: 16,
                              height: 16,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            )
                          : const Text('Sembunyikan'),
                    ),
            ),
          ],
        ],
      ),
    );
  }
}
