import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:google_fonts/google_fonts.dart';
import '../../../../core/constants/app_assets.dart';
import '../../../../core/models/character.dart';
import '../../../../core/utils/image_prefetcher.dart';
import '../../../../core/providers/anilist_providers.dart';
import '../../../../core/providers/otadex_providers.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/widgets/otadex_image.dart';
import 'char_section_header.dart';

class CharDiscoverSection extends ConsumerWidget {
  final String currentCharId;
  final String? animeId;

  const CharDiscoverSection({
    super.key,
    required this.currentCharId,
    this.animeId,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final allAsync = ref.watch(allCharactersProvider);
    // Personnages du même animé d'abord (même requête et même cache que
    // l'onglet Médias), complétés par ceux de l'Accueil.
    final sameAnime = (animeId == null || animeId!.isEmpty)
        ? const <Character>[]
        : ref
                .watch(sameAnimeCharactersProvider(
                    (animeId: animeId!, excludeId: currentCharId)))
                .valueOrNull ??
            const <Character>[];
    return allAsync.when(
      loading: () => const SizedBox.shrink(),
      error: (_, __) => const SizedBox.shrink(),
      data: (all) {
        final seen = <String>{currentCharId};
        final others = [
          ...sameAnime,
          ...all.where((ch) => ch.animeId != animeId),
        ].where((ch) => seen.add(ch.id)).take(6).toList();
        if (others.isEmpty) return const SizedBox.shrink();
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Padding(
              padding: EdgeInsets.fromLTRB(16, 26, 16, 4),
              child: CharSectionHeader(
                icon: Icons.groups_rounded,
                title: 'Découvrir d\'autres personnages',
                accent: AppColors.accent,
              ),
            ),
            const SizedBox(height: 6),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Text(
                'Touche un portrait pour ouvrir sa fiche',
                style: GoogleFonts.nunitoSans(
                  fontSize: 12,
                  color: AppColors.textSecondary,
                ),
              ),
            ),
            const SizedBox(height: 12),
            SizedBox(
              height: 168,
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.symmetric(horizontal: 16),
                separatorBuilder: (_, __) => const SizedBox(width: 10),
                itemCount: others.length + 1,
                itemBuilder: (ctx, index) {
                  if (index == others.length) {
                    return _VoirToutTile(total: all.length);
                  }
                  return _PortraitCard(character: others[index]);
                },
              ),
            ),
            const SizedBox(height: 16),
          ],
        );
      },
    );
  }
}

class _PortraitCard extends StatelessWidget {
  final Character character;
  const _PortraitCard({required this.character});

  @override
  Widget build(BuildContext context) {
    final char = character;
    final localImgs = AppAssets.getByCharacterId(char.id);
    final imgPath = localImgs.isNotEmpty
        ? localImgs.first
        : char.images.isNotEmpty
            ? char.images.first
            : char.imagePath ?? '';

    return GestureDetector(
      onTap: () {
        ImagePrefetcher.prefetchCharacterImages(context, char);
        context.push('/character/${char.id}', extra: char);
      },
      child: Container(
        width: 124,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(14),
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [char.cardColor, AppColors.backgroundDeep],
          ),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.35),
              blurRadius: 12,
              offset: const Offset(0, 4),
            ),
          ],
        ),
        clipBehavior: Clip.antiAlias,
        child: Stack(
          fit: StackFit.expand,
          children: [
            if (imgPath.isNotEmpty)
              OtadexImage(imagePath: imgPath, fit: BoxFit.cover),
            const DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  stops: [0.4, 1.0],
                  colors: [Colors.transparent, Color(0xD9000000)],
                ),
              ),
            ),
            Positioned(
              left: 10,
              right: 10,
              bottom: 10,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    char.name,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: GoogleFonts.nunitoSans(
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                      color: Colors.white,
                      height: 1.2,
                    ),
                  ),
                  if (char.animeName.isNotEmpty) ...[
                    const SizedBox(height: 2),
                    Text(
                      char.animeName,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: GoogleFonts.nunitoSans(
                          fontSize: 9, color: Colors.white60),
                    ),
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _VoirToutTile extends StatelessWidget {
  final int total;
  const _VoirToutTile({required this.total});

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: () => context.push('/search'),
      child: Container(
        width: 124,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(14),
          color: AppColors.backgroundElevated,
          border: Border.all(color: AppColors.borderSubtle),
        ),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Container(
              width: 36,
              height: 36,
              decoration: BoxDecoration(
                color: AppColors.accent.withValues(alpha: 0.15),
                shape: BoxShape.circle,
              ),
              child: const Center(
                child: Text(
                  '→',
                  style: TextStyle(
                    color: AppColors.accent,
                    fontSize: 18,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ),
            const SizedBox(height: 8),
            Text(
              'Voir tout',
              style: GoogleFonts.nunitoSans(
                fontSize: 12,
                fontWeight: FontWeight.w600,
                color: AppColors.accent,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              '$total personnages',
              style: GoogleFonts.nunitoSans(
                  fontSize: 10, color: AppColors.textSecondary),
            ),
          ],
        ),
      ),
    );
  }
}
