import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:tunas_mekar_jaya/core/error/api_result.dart';
import 'package:tunas_mekar_jaya/core/theme/app_colors.dart';
import 'package:tunas_mekar_jaya/core/theme/app_spacing.dart';
import 'package:tunas_mekar_jaya/core/theme/app_typography.dart';
import 'package:tunas_mekar_jaya/features/cart_checkout/domain/cart_checkout_entities.dart';
import 'package:tunas_mekar_jaya/features/orders/domain/orders_repository.dart';
import 'package:tunas_mekar_jaya/features/reviews/domain/review_photo_picker_service.dart';
import 'package:tunas_mekar_jaya/features/reviews/domain/reviews_entities.dart';
import 'package:tunas_mekar_jaya/features/reviews/presentation/cubit/write_review_cubit.dart';

class WriteReviewPage extends StatefulWidget {
  const WriteReviewPage({
    required this.orderId,
    required this.orderItemId,
    this.itemSummary,
    this.ordersRepository,
    this.onBack,
    this.onSubmitted,
    super.key,
  });

  final int orderId;
  final int orderItemId;
  final OrderItemSummary? itemSummary;
  final OrdersRepository? ordersRepository;
  final VoidCallback? onBack;
  final ValueChanged<OrderItemReview>? onSubmitted;

  @override
  State<WriteReviewPage> createState() => _WriteReviewPageState();
}

class _WriteReviewPageState extends State<WriteReviewPage> {
  late final TextEditingController _commentController;
  OrderItemSummary? _resolvedItem;

  @override
  void initState() {
    super.initState();
    _commentController = TextEditingController(
      text: context.read<WriteReviewCubit>().state.comment,
    );
    _resolvedItem = widget.itemSummary;
    if (_resolvedItem == null && widget.ordersRepository != null) {
      _hydrateItemFromOrder();
    }
  }

  Future<void> _hydrateItemFromOrder() async {
    final res = await widget.ordersRepository!.fetchCustomerOrderDetail(
      widget.orderId,
    );
    if (!mounted) return;
    if (res is ApiSuccess<OrderSummary>) {
      for (final item in res.data.items) {
        if (item.id == widget.orderItemId) {
          setState(() {
            _resolvedItem = item;
          });
          break;
        }
      }
    }
  }

  @override
  void dispose() {
    _commentController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final titleText = _resolvedItem?.productName ??
        'Item Pesanan #${widget.orderItemId}';

    return Scaffold(
      appBar: AppBar(
        leading: widget.onBack == null
            ? null
            : IconButton(
                tooltip: 'Kembali',
                onPressed: widget.onBack,
                icon: const Icon(Icons.arrow_back),
              ),
        title: const Text('Tulis Ulasan'),
        bottom: const PreferredSize(
          preferredSize: Size.fromHeight(1),
          child: Divider(height: 1, color: AppColors.borderSubtle),
        ),
      ),
      body: BlocConsumer<WriteReviewCubit, WriteReviewState>(
        listener: (context, state) {
          if (state.submittedReview != null) {
            widget.onSubmitted?.call(state.submittedReview!);
          }
        },
        builder: (context, state) {
          final cubit = context.read<WriteReviewCubit>();

          return ListView(
            padding: const EdgeInsets.all(AppSpacing.screenMargin),
            children: [
              Container(
                padding: const EdgeInsets.all(AppSpacing.md),
                decoration: BoxDecoration(
                  color: AppColors.surfaceBotanicalTint,
                  borderRadius: BorderRadius.circular(AppSpacing.radiusCard),
                  border: Border.all(color: AppColors.borderSubtle),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Produk yang Diulas', style: AppTypography.caption),
                    const SizedBox(height: 4),
                    Text(titleText, style: AppTypography.cardTitle),
                  ],
                ),
              ),
              const SizedBox(height: AppSpacing.md),
              const Text('Beri Penilaian Bintang', style: AppTypography.cardTitle),
              const SizedBox(height: AppSpacing.sm),
              Row(
                mainAxisAlignment: MainAxisAlignment.start,
                children: List.generate(5, (idx) {
                  final star = idx + 1;
                  final active = star <= state.rating;
                  return IconButton(
                    key: Key('write_review_star_$star'),
                    tooltip: 'Bintang $star',
                    constraints: const BoxConstraints(
                      minWidth: 48,
                      minHeight: 48,
                    ),
                    onPressed: state.isSubmitting
                        ? null
                        : () => cubit.setRating(star),
                    icon: Icon(
                      active ? Icons.star_rounded : Icons.star_border_rounded,
                      size: 36,
                      color: active
                          ? AppColors.stateWarning
                          : AppColors.inkSecondary,
                    ),
                  );
                }),
              ),
              const SizedBox(height: AppSpacing.md),
              const Text('Komentar (Opsional)', style: AppTypography.cardTitle),
              const SizedBox(height: AppSpacing.sm),
              TextField(
                key: const Key('write_review_comment_field'),
                controller: _commentController,
                enabled: !state.isSubmitting,
                maxLines: 4,
                maxLength: WriteReviewCubit.maxCommentLength,
                onChanged: cubit.setComment,
                decoration: const InputDecoration(
                  hintText:
                      'Ceritakan kesegaran tanaman, kemasan, atau pengalaman belanja kamu...',
                ),
              ),
              const SizedBox(height: AppSpacing.md),
              Row(
                children: [
                  const Expanded(
                    child: Text(
                      'Foto Testimoni (Maks. 3 Foto, <= 2 MB)',
                      style: AppTypography.cardTitle,
                    ),
                  ),
                  Text(
                    '${state.photos.length}/3 foto terpilih',
                    style: AppTypography.caption,
                  ),
                ],
              ),
              const SizedBox(height: AppSpacing.sm),
              Wrap(
                spacing: AppSpacing.sm,
                runSpacing: AppSpacing.sm,
                children: [
                  OutlinedButton.icon(
                    style: OutlinedButton.styleFrom(
                      minimumSize: const Size(44, 48),
                    ),
                    onPressed: state.isSubmitting ||
                            state.isPickingPhoto ||
                            state.photos.length >= WriteReviewCubit.maxPhotos
                        ? null
                        : () => cubit.pickPhoto(ReviewPhotoOrigin.gallery),
                    icon: const Icon(Icons.photo_library_outlined),
                    label: const Text('+ Galeri'),
                  ),
                  OutlinedButton.icon(
                    style: OutlinedButton.styleFrom(
                      minimumSize: const Size(44, 48),
                    ),
                    onPressed: state.isSubmitting ||
                            state.isPickingPhoto ||
                            state.photos.length >= WriteReviewCubit.maxPhotos
                        ? null
                        : () => cubit.pickPhoto(ReviewPhotoOrigin.camera),
                    icon: const Icon(Icons.photo_camera_outlined),
                    label: const Text('+ Kamera'),
                  ),
                ],
              ),
              if (state.photos.isNotEmpty) ...[
                const SizedBox(height: AppSpacing.smMd),
                Wrap(
                  spacing: AppSpacing.smMd,
                  runSpacing: AppSpacing.smMd,
                  children: [
                    for (var i = 0; i < state.photos.length; i++)
                      _PickedPhotoTile(
                        photo: state.photos[i],
                        onRemove: state.isSubmitting
                            ? null
                            : () => cubit.removePhotoAt(i),
                      ),
                  ],
                ),
              ],
              if (state.validationError != null) ...[
                const SizedBox(height: AppSpacing.smMd),
                Text(
                  state.validationError!,
                  style: AppTypography.body.copyWith(
                    color: AppColors.stateDanger,
                  ),
                ),
              ],
              if (state.submitFailure != null) ...[
                const SizedBox(height: AppSpacing.smMd),
                Text(
                  state.submitFailure!.message,
                  style: AppTypography.body.copyWith(
                    color: AppColors.stateDanger,
                  ),
                ),
              ],
              const SizedBox(height: AppSpacing.lg),
              SizedBox(
                width: double.infinity,
                child: ElevatedButton(
                  style: ElevatedButton.styleFrom(
                    minimumSize: const Size(44, 48),
                  ),
                  onPressed: state.isSubmitting ? null : () => cubit.submit(),
                  child: state.isSubmitting
                      ? const SizedBox(
                          width: 20,
                          height: 20,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : const Text('Kirim Ulasan'),
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}

class _PickedPhotoTile extends StatelessWidget {
  const _PickedPhotoTile({
    required this.photo,
    required this.onRemove,
  });

  final PickedReviewPhoto photo;
  final VoidCallback? onRemove;

  @override
  Widget build(BuildContext context) {
    return Stack(
      clipBehavior: Clip.none,
      children: [
        Container(
          width: 84,
          height: 84,
          decoration: BoxDecoration(
            color: AppColors.surfaceBotanicalTint,
            borderRadius: BorderRadius.circular(AppSpacing.radiusButton),
            border: Border.all(color: AppColors.borderSubtle),
          ),
          clipBehavior: Clip.antiAlias,
          child: Image.file(
            File(photo.path),
            width: 84,
            height: 84,
            fit: BoxFit.cover,
            errorBuilder: (_, _, _) => const Center(
              child: Icon(
                Icons.image_outlined,
                color: AppColors.stateSuccess,
              ),
            ),
          ),
        ),
        Positioned(
          top: -8,
          right: -8,
          child: Material(
            color: AppColors.surfaceCard,
            shape: const CircleBorder(
              side: BorderSide(color: AppColors.borderSubtle),
            ),
            child: InkWell(
              customBorder: const CircleBorder(),
              onTap: onRemove,
              child: const SizedBox(
                width: 44,
                height: 44,
                child: Icon(
                  Icons.close,
                  size: 18,
                  color: AppColors.stateDanger,
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}
