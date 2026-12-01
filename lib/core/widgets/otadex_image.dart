import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:shimmer/shimmer.dart';
import '../theme/app_colors.dart';
import '../utils/image_url.dart';

class OtadexImage extends StatelessWidget {
  final String imagePath;
  final double? width;
  final double? height;
  final BoxFit fit;

  /// Partie de l'image conservée quand elle est rognée par `BoxFit.cover`
  /// (ex. `Alignment.topCenter` pour garder le visage d'un personnage).
  final Alignment alignment;
  final BorderRadius? borderRadius;

  const OtadexImage({
    super.key,
    required this.imagePath,
    this.width,
    this.height,
    this.fit = BoxFit.cover,
    this.alignment = Alignment.center,
    this.borderRadius,
  });

  bool get _isAsset =>
      imagePath.startsWith('assets/');

  bool get _isNetwork =>
      imagePath.startsWith('http://') || imagePath.startsWith('https://');

  static String _normalizeUrl(String url) => resolveImageUrl(url);

  @override
  Widget build(BuildContext context) {
    if (imagePath.isEmpty) return _placeholder();

    if (_isAsset) {
      return ClipRRect(
        borderRadius: borderRadius ?? BorderRadius.zero,
        child: Image.asset(
          imagePath,
          width: width,
          height: height,
          fit: fit,
          alignment: alignment,
          errorBuilder: (_, __, ___) => _placeholder(),
        ),
      );
    }

    if (_isNetwork) {
      return ClipRRect(
        borderRadius: borderRadius ?? BorderRadius.zero,
        child: CachedNetworkImage(
          imageUrl: _normalizeUrl(imagePath),
          width: width,
          height: height,
          fit: fit,
          alignment: alignment,
          placeholder: (_, __) => _shimmer(),
          fadeInDuration: const Duration(milliseconds: 250),
          errorWidget: (_, __, ___) => _placeholder(),
        ),
      );
    }

    return _placeholder();
  }

  // Reflet plus marqué qu'avant : les testeurs prenaient l'ancien, presque
  // invisible, pour une case vide.
  Widget _shimmer() => Shimmer.fromColors(
        baseColor: AppColors.backgroundElevated,
        highlightColor:
            Color.lerp(AppColors.backgroundElevated, Colors.white, 0.10)!,
        child: Container(
          width: width,
          height: height,
          color: AppColors.backgroundCard,
        ),
      );

  Widget _placeholder() => Container(
    width: width,
    height: height,
    decoration: BoxDecoration(
      color: AppColors.backgroundElevated,
      borderRadius: borderRadius,
    ),
    child: Icon(
      Icons.person_rounded,
      color: AppColors.textSecondary.withValues(alpha: 0.4),
      size: 40,
    ),
  );
}
