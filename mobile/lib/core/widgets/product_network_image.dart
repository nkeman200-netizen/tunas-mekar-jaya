import 'package:flutter/material.dart';
import 'package:tunas_mekar_jaya/core/config/app_config.dart';
import 'package:tunas_mekar_jaya/core/theme/app_colors.dart';

/// Menampilkan gambar produk jaringan dari URL ter-resolve dengan fallback ikon aman.
class ProductNetworkImage extends StatelessWidget {
  const ProductNetworkImage({
    required this.imageUrl,
    this.fallbackIcon = Icons.eco_outlined,
    this.iconSize = 24,
    this.iconColor = AppColors.stateSuccess,
    this.backgroundColor = AppColors.surfaceBotanicalTint,
    this.fit = BoxFit.cover,
    super.key,
  });

  final String? imageUrl;
  final IconData fallbackIcon;
  final double iconSize;
  final Color iconColor;
  final Color backgroundColor;
  final BoxFit fit;

  @override
  Widget build(BuildContext context) {
    final resolved = AppConfig.resolveMediaUrl(imageUrl);
    final fallback = Center(
      child: Icon(
        fallbackIcon,
        size: iconSize,
        color: iconColor,
      ),
    );

    if (resolved == null) {
      return fallback;
    }

    return Image.network(
      resolved,
      fit: fit,
      width: double.infinity,
      height: double.infinity,
      loadingBuilder: (context, child, loadingProgress) {
        if (loadingProgress == null) {
          return child;
        }
        return ColoredBox(
          color: backgroundColor,
          child: Center(
            child: Icon(
              fallbackIcon,
              size: iconSize,
              color: iconColor.withValues(alpha: 0.45),
            ),
          ),
        );
      },
      errorBuilder: (_, _, _) => fallback,
    );
  }
}
