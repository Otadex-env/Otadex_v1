import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:google_fonts/google_fonts.dart';
import '../../../../core/l10n/app_strings.dart';
import '../../../../core/models/anime_entry.dart';
import '../../../../core/models/weekly_trends.dart';
import '../../../../core/providers/otadex_providers.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/otadex_theme.dart';
import '../../../../core/widgets/anime_cover.dart';
import 'section_header.dart';

/// « Cette saison » (animés du catalogue en diffusion) puis « Animés du
/// moment » (classés par consultations Wikipédia de la semaine). Chaque rangée
/// est masquée tant qu'elle n'a rien de vrai à montrer.
class AnimeTrendsSection extends ConsumerWidget {
  const AnimeTrendsSection({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = AppStrings.of(context);
    final airing = ref.watch(airingAnimesProvider).valueOrNull ?? const [];
    final trending =
        ref.watch(trendingAnimesOfWeekProvider).valueOrNull ?? const [];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (airing.isNotEmpty) ...[
          SectionHeader(title: s.thisSeason),
          _AnimeRow(items: [for (final a in airing) (a, null)]),
        ],
        if (trending.isNotEmpty) ...[
          SectionHeader(title: s.animesOfTheMoment),
          const TrendsSourceNote(),
          _AnimeRow(items: trending),
        ],
      ],
    );
  }
}

/// Mention de la source sous un titre de tendances mesurées.
class TrendsSourceNote extends StatelessWidget {
  const TrendsSourceNote({super.key});

  @override
  Widget build(BuildContext context) {
    final theme = OtadexTheme.of(context);
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 10),
      child: Text(
        AppStrings.of(context).trendsSource,
        style: GoogleFonts.nunitoSans(
          fontSize: 12,
          color: theme.textSecondary,
        ),
      ),
    );
  }
}

class _AnimeRow extends StatelessWidget {
  final List<(AnimeEntry, TrendItem?)> items;
  const _AnimeRow({required this.items});

  @override
  Widget build(BuildContext context) {
    final scale = MediaQuery.textScalerOf(context).scale(1.0).clamp(1.0, 1.3);
    return SizedBox(
      height: 100 * scale,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 16),
        itemCount: items.length,
        separatorBuilder: (_, __) => const SizedBox(width: 12),
        itemBuilder: (context, i) {
          final (anime, trend) = items[i];
          return _AnimeTrendCard(anime: anime, trend: trend);
        },
      ),
    );
  }
}

class _AnimeTrendCard extends StatelessWidget {
  final AnimeEntry anime;
  final TrendItem? trend;
  const _AnimeTrendCard({required this.anime, this.trend});

  @override
  Widget build(BuildContext context) {
    final s = AppStrings.of(context);
    final radius = BorderRadius.circular(12);
    final String? badge;
    final Color badgeColor;
    if (isAiring(anime)) {
      badge = s.airing;
      badgeColor = AppColors.success;
    } else if (trend?.isRising ?? false) {
      badge = '↑ +${trend!.growthPercent} %';
      badgeColor = AppColors.accent;
    } else {
      badge = null;
      badgeColor = Colors.transparent;
    }

    return Semantics(
      button: true,
      label: [anime.name, if (badge != null) badge].join(', '),
      excludeSemantics: true,
      child: GestureDetector(
        onTap: () => context.push('/anime/${anime.id}'),
        child: SizedBox(
          width: 150,
          child: ClipRRect(
            borderRadius: radius,
            child: Stack(
              fit: StackFit.expand,
              children: [
                AnimeCover(anime: anime, borderRadius: radius),
                // Voile bas pour lire le titre sur n'importe quelle image.
                DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      stops: const [0.35, 1],
                      colors: [
                        AppColors.backgroundDeep.withValues(alpha: 0),
                        AppColors.backgroundDeep.withValues(alpha: 0.9),
                      ],
                    ),
                  ),
                ),
                if (badge != null)
                  Positioned(
                    top: 6,
                    left: 6,
                    child: Container(
                      padding:
                          const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                      decoration: BoxDecoration(
                        color: badgeColor,
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Text(
                        badge,
                        style: GoogleFonts.nunitoSans(
                          fontSize: 10.5,
                          fontWeight: FontWeight.w800,
                          color: Colors.white,
                        ),
                      ),
                    ),
                  ),
                Positioned(
                  left: 8,
                  right: 8,
                  bottom: 7,
                  child: Text(
                    anime.name,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: GoogleFonts.rajdhani(
                      fontSize: 15,
                      height: 1.05,
                      fontWeight: FontWeight.w700,
                      color: Colors.white,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
