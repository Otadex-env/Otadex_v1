import 'package:flutter/material.dart';
import '../constants/anime_cover_faces.dart';
import '../models/anime_entry.dart';
import 'otadex_image.dart';

/// Couverture d'un animé, sans case vide :
/// 1. l'affiche `coverUrl` si elle existe ;
/// 2. sinon une mosaïque des personnages principaux (images connues de l'app,
///    aucune lecture Firestore) ;
/// 3. sinon le dégradé aux couleurs de l'animé.
///
/// [maxFaces] limite la mosaïque (2 pour une vignette étroite).
class AnimeCover extends StatelessWidget {
  final AnimeEntry anime;
  final int maxFaces;
  final BorderRadius borderRadius;

  /// Affiché par-dessus le dégradé quand aucune image n'existe.
  final Widget? fallback;

  const AnimeCover({
    super.key,
    required this.anime,
    this.maxFaces = 3,
    this.borderRadius = BorderRadius.zero,
    this.fallback,
  });

  @override
  Widget build(BuildContext context) {
    final gradient = DecoratedBox(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [anime.cardColor, anime.accentColor],
        ),
      ),
      child: fallback == null ? null : Center(child: fallback),
    );

    final Widget content;
    final cover = anime.coverUrl;
    final faces =
        (kAnimeCoverFaces[anime.id] ?? const <String>[]).take(maxFaces).toList();
    if (cover != null) {
      content = OtadexImage(imagePath: cover, fit: BoxFit.cover);
    } else if (faces.isNotEmpty) {
      content = Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (var i = 0; i < faces.length; i++) ...[
            if (i > 0) const SizedBox(width: 1.5),
            Expanded(
              child: OtadexImage(
                imagePath: faces[i],
                fit: BoxFit.cover,
                alignment: Alignment.topCenter,
              ),
            ),
          ],
        ],
      );
    } else {
      content = gradient;
    }

    return ClipRRect(
      borderRadius: borderRadius,
      child: Stack(
        fit: StackFit.expand,
        children: [gradient, content],
      ),
    );
  }
}
