import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:youtube_player_iframe/youtube_player_iframe.dart';

import '../../../../core/theme/app_colors.dart';

/// Générique d'un animé (`animes/{id}.generique` dans Firestore) : la vidéo
/// officielle sur YouTube (chaîne de l'éditeur ou de l'artiste). OTADEX
/// n'héberge aucun son : il est joué par le lecteur YouTube intégré.
class AnimeTheme {
  final String title;
  final String artist;
  final String youtubeId;
  final String? source;

  const AnimeTheme({
    required this.title,
    required this.artist,
    required this.youtubeId,
    this.source,
  });

  static AnimeTheme? fromMap(Object? raw) {
    if (raw is! Map) return null;
    final id = raw['youtubeId'];
    final title = raw['titre'];
    if (id is! String || id.isEmpty || title is! String) return null;
    return AnimeTheme(
      title: title,
      artist: (raw['artiste'] as String?) ?? '',
      youtubeId: id,
      source: raw['source'] as String?,
    );
  }
}

final animeThemeProvider =
    FutureProvider.family<AnimeTheme?, String>((ref, animeId) async {
  final doc = await FirebaseFirestore.instance
      .collection('animes')
      .doc(animeId)
      .get();
  return AnimeTheme.fromMap(doc.data()?['generique']);
});

/// Pastille « ♪ Titre — Artiste » de la fiche personnage. Rien ne joue tout
/// seul : un toucher ouvre le lecteur.
class AnimeThemeButton extends ConsumerWidget {
  final String? animeId;
  final Color accent;

  const AnimeThemeButton({super.key, required this.animeId, required this.accent});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final id = animeId;
    if (id == null || id.isEmpty) return const SizedBox.shrink();
    final theme = ref.watch(animeThemeProvider(id)).valueOrNull;
    if (theme == null) return const SizedBox.shrink();

    return Semantics(
      button: true,
      label: 'Écouter le générique : ${theme.title}, ${theme.artist}',
      child: GestureDetector(
        onTap: () {
          HapticFeedback.lightImpact();
          showAnimeThemePlayer(context, theme, accent);
        },
        child: Container(
          constraints: const BoxConstraints(maxWidth: 230),
          padding: const EdgeInsets.fromLTRB(6, 5, 12, 5),
          decoration: BoxDecoration(
            color: Colors.white.withValues(alpha: 0.10),
            borderRadius: BorderRadius.circular(22),
            border: Border.all(color: Colors.white.withValues(alpha: 0.20)),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 24,
                height: 24,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: accent,
                ),
                child: const Icon(Icons.play_arrow_rounded,
                    size: 17, color: Colors.white),
              ),
              const SizedBox(width: 7),
              Flexible(
                child: ExcludeSemantics(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        '♪ ${theme.title}',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: GoogleFonts.nunitoSans(
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                          color: Colors.white,
                          height: 1.1,
                        ),
                      ),
                      Text(
                        'Générique · ${theme.artist}',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: GoogleFonts.nunitoSans(
                          fontSize: 10,
                          color: Colors.white60,
                          height: 1.2,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

Future<void> showAnimeThemePlayer(
    BuildContext context, AnimeTheme theme, Color accent) {
  return showModalBottomSheet(
    context: context,
    backgroundColor: Colors.transparent,
    isScrollControlled: true,
    builder: (_) => _ThemePlayerSheet(theme: theme, accent: accent),
  );
}

class _ThemePlayerSheet extends StatefulWidget {
  final AnimeTheme theme;
  final Color accent;
  const _ThemePlayerSheet({required this.theme, required this.accent});

  @override
  State<_ThemePlayerSheet> createState() => _ThemePlayerSheetState();
}

class _ThemePlayerSheetState extends State<_ThemePlayerSheet> {
  late final YoutubePlayerController _ctrl = YoutubePlayerController.fromVideoId(
    videoId: widget.theme.youtubeId,
    autoPlay: true,
    params: const YoutubePlayerParams(
      showFullscreenButton: false,
      strictRelatedVideos: true,
      playsInline: true,
    ),
  );

  @override
  void dispose() {
    _ctrl.close();
    super.dispose();
  }

  Future<void> _openOnYoutube() async {
    final uri =
        Uri.parse('https://www.youtube.com/watch?v=${widget.theme.youtubeId}');
    await launchUrl(uri, mode: LaunchMode.externalApplication);
  }

  @override
  Widget build(BuildContext context) {
    final t = widget.theme;
    return SafeArea(
      top: false,
      child: Container(
        margin: const EdgeInsets.fromLTRB(12, 0, 12, 12),
        padding: const EdgeInsets.fromLTRB(16, 10, 16, 14),
        decoration: BoxDecoration(
          color: AppColors.backgroundCard,
          borderRadius: BorderRadius.circular(22),
          border: Border.all(color: widget.accent.withValues(alpha: 0.4)),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Center(
              child: Container(
                width: 36,
                height: 4,
                decoration: BoxDecoration(
                  color: AppColors.borderSubtle,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
            ),
            const SizedBox(height: 12),
            ClipRRect(
              borderRadius: BorderRadius.circular(14),
              child: YoutubePlayer(controller: _ctrl, aspectRatio: 16 / 9),
            ),
            const SizedBox(height: 12),
            Text(
              t.title,
              style: GoogleFonts.rajdhani(
                fontSize: 22,
                fontWeight: FontWeight.w700,
                color: AppColors.textPrimary,
                height: 1.1,
              ),
            ),
            Text(
              t.artist,
              style: GoogleFonts.nunitoSans(
                fontSize: 14,
                color: AppColors.textSecondary,
              ),
            ),
            if (t.source != null) ...[
              const SizedBox(height: 6),
              Text(
                'Vidéo officielle · ${t.source}',
                style: GoogleFonts.nunitoSans(
                  fontSize: 11,
                  color: AppColors.textSecondary,
                ),
              ),
            ],
            const SizedBox(height: 10),
            Align(
              alignment: Alignment.centerLeft,
              child: TextButton.icon(
                onPressed: _openOnYoutube,
                icon: const Icon(Icons.open_in_new_rounded, size: 16),
                label: const Text('Ouvrir sur YouTube'),
                style: TextButton.styleFrom(foregroundColor: widget.accent),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
