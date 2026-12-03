import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../models/character.dart';
import '../models/anime_entry.dart';
import '../models/featured_slide.dart';
import '../theme/app_colors.dart';
import '../services/anilist_service.dart';
import '../services/collection_service.dart';
import '../services/firestore_character_service.dart';
import '../services/like_service.dart';
import '../services/storage_service.dart';
import 'otadex_providers.dart';

// ── Firestore character service singleton ────────────────────────────────────
final firestoreCharacterServiceProvider = Provider<FirestoreCharacterService>(
  (_) => FirestoreCharacterService(),
);

// ── JJK characters from Firestore ────────────────────────────────────────────
final jjkCharactersProvider = FutureProvider<List<Character>>((ref) {
  return ref
      .watch(firestoreCharacterServiceProvider)
      .getCharactersByAnime('jujutsu-kaisen');
});

// ── CLK characters from Firestore ────────────────────────────────────────────
final clkCharactersProvider = FutureProvider<List<Character>>((ref) {
  return ref
      .watch(firestoreCharacterServiceProvider)
      .getCharactersByAnime('classroom-of-elite');
});

// ── At characters from Firestore ────────────────────────────────────────────
final atCharactersProvider = FutureProvider<List<Character>>((ref) {
  return ref
      .watch(firestoreCharacterServiceProvider)
      .getCharactersByAnime('attack-on-titan');
});

// ── Personnages d'un animé (par animeId, jamais en filtrant un catalogue
//    plafonné) — cf. `getCharactersByIds` pour la collection ─────────────────
final charactersByAnimeProvider = FutureProvider.autoDispose
    .family<List<Character>, String>((ref, animeId) {
  if (animeId.isEmpty) return Future.value(const <Character>[]);
  return ref
      .watch(firestoreCharacterServiceProvider)
      .getCharactersByAnime(animeId);
});

// ── Commentaires temps réel pour un personnage ───────────────────────────────
final commentsForCharacterProvider = StreamProvider.autoDispose
    .family<List<Map<String, dynamic>>, String>((ref, charId) {
  return ref
      .watch(firestoreCharacterServiceProvider)
      .streamComments(charId);
});

// ── Quiz Firestore pour un personnage ────────────────────────────────────────
final firestoreQuizProvider =
    FutureProvider.autoDispose.family<List<QuizQuestion>, String>((ref, id) {
  return ref.watch(firestoreCharacterServiceProvider).getQuizForCharacter(id);
});

// ── AniList service singleton ────────────────────────────────────────────────
final anilistServiceProvider =
    Provider<AniListService>((_) => AniListService());

// ── Trending characters (live AniList — fallback carousel héro) ─────────────
final anilistTrendingCharactersProvider =
    FutureProvider.autoDispose<List<Character>>((ref) {
  return ref.watch(anilistServiceProvider).getTrendingCharacters(perPage: 20);
});

// ── Trending animes (live AniList) ───────────────────────────────────────────
final trendingAnimesProvider =
    FutureProvider.autoDispose<List<AnimeEntry>>((ref) {
  return ref.watch(anilistServiceProvider).getTrendingAnimes(perPage: 5);
});

// ── Hero carousel slides depuis Firestore (allAnimesProvider) ────────────────
final featuredSlidesProvider =
    FutureProvider.autoDispose<List<FeaturedSlide>>((ref) async {
  final animes = await ref.watch(allAnimesProvider.future);
  if (animes.isEmpty) return _kFallbackSlides;
  final featured = animes.where((a) => a.isFeatured).take(5).toList();
  if (featured.isEmpty) return _kFallbackSlides;

  // Les animés n'ont pas d'image propre : on emprunte celle d'un de leurs
  // personnages. Si le chargement échoue, les cartes gardent leur dégradé.
  List<Character> characters = const [];
  try {
    characters = await ref.watch(allCharactersProvider.future);
  } catch (_) {}
  String? imageFor(AnimeEntry a) {
    for (final c in characters) {
      if (c.animeName == a.name && c.images.isNotEmpty) return c.images.first;
    }
    return null;
  }

  return featured.map((a) {
    final subtitle = [
      if (a.year > 0) '${a.year}',
      if (a.studio.isNotEmpty) a.studio,
    ].join(' · ');
    return FeaturedSlide(
      id: a.id,
      title: a.name,
      subtitle: subtitle.isNotEmpty ? subtitle : a.category,
      tag: 'VEDETTE',
      primaryColor: a.cardColor,
      secondaryColor: a.accentColor,
      category: a.category,
      imageUrl: imageFor(a),
      animeId: a.id,
    );
  }).toList();
});

// ── Real-time search ─────────────────────────────────────────────────────────
final searchQueryProvider = StateProvider<String>((_) => '');

/// Compteur incrémenté quand l'utilisateur touche la barre de recherche de
/// l'Accueil : l'écran Recherche le surveille et active aussitôt la saisie
/// (clavier ouvert), au lieu d'obliger à toucher le champ une 2e fois.
final searchFocusRequestProvider = StateProvider<int>((_) => 0);

final searchCharactersProvider = FutureProvider.autoDispose
    .family<List<Character>, String>((ref, query) async {
  if (query.trim().length < 2) return [];
  final firestoreService = ref.watch(firestoreCharacterServiceProvider);
  return firestoreService.searchCharacters(query);
});

final searchAnimesProvider = FutureProvider.autoDispose
    .family<List<AnimeEntry>, String>((ref, query) async {
  if (query.trim().length < 2) return [];
  final firestoreService = ref.watch(firestoreCharacterServiceProvider);
  return firestoreService.searchAnimes(query);
});

/// Clé en record (comparé par valeur) : avec une Map, chaque reconstruction de
/// l'écran créait une nouvelle clé, donc une nouvelle requête Firestore.
final sameAnimeCharactersProvider = FutureProvider.autoDispose
    .family<List<Character>, ({String animeId, String excludeId})>(
        (ref, params) async {
  final animeId = params.animeId;
  final excludeId = params.excludeId;
  if (animeId.isEmpty) return [];
  final firestoreService = ref.watch(firestoreCharacterServiceProvider);
  final firestoreChars = await firestoreService.getSameAnimeCharacters(
    animeId: animeId,
    excludeCharacterId: excludeId,
    limit: 5,
  );
  if (firestoreChars.isNotEmpty) return firestoreChars;
  return [];
});

// ── Full AniList character data (tabs détail : doubleurs, relations, médias) ──
final charFullDataProvider = FutureProvider.autoDispose
    .family<Map<String, dynamic>?, int>((ref, id) async {
  return ref.read(anilistServiceProvider).getFullCharacterData(id);
});

// ── Character detail : Firestore en priorité pour tout ID, fallback mock ─────
final characterDetailProvider =
    FutureProvider.autoDispose.family<Character?, String>((ref, id) async {
  final fsChar =
      await ref.watch(firestoreCharacterServiceProvider).getCharacterById(id);
  if (fsChar != null) return fsChar;
  final service = await ref.read(otadexServiceProvider.future);
  return service.characterById(id);
});

// ── Firebase Storage ─────────────────────────────────────────────────────────
final storageServiceProvider = Provider<StorageService>(
  (ref) => StorageService(),
);

// ── Collection Firestore ──────────────────────────────────────────────────────
final collectionServiceProvider = Provider<CollectionService>(
  (ref) => CollectionService(),
);

final collectionStreamProvider = StreamProvider.autoDispose<List<String>>((ref) {
  final service = ref.watch(collectionServiceProvider);
  return service.collectionStream();
});

/// SOURCE UNIQUE du nombre d'éléments en collection — même principe
/// qu'`effectiveRankProvider` pour le rang. Dérive du tableau Firestore
/// `users/{uid}.collection`. TOUT affichage de compteur de collection (titre,
/// bandeau, stat profil, FAB…) DOIT lire ceci — jamais `.where()` sur un
/// catalogue plafonné, jamais un compteur local.
final collectionCountProvider = Provider.autoDispose<int>((ref) {
  return ref.watch(collectionStreamProvider).maybeWhen(
        data: (ids) => ids.length,
        orElse: () => 0,
      );
});

/// Personnages en collection, résolus PAR ID via `whereIn` (jamais en filtrant
/// un catalogue plafonné). Par construction `length == collectionCountProvider`
/// dès que les données sont chargées.
final collectedCharactersProvider =
    FutureProvider.autoDispose<List<Character>>((ref) async {
  final ids = ref.watch(collectionStreamProvider).valueOrNull ?? const [];
  if (ids.isEmpty) return const [];
  final service = ref.watch(firestoreCharacterServiceProvider);
  return service.getCharactersByIds(ids);
});

final isCollectedProvider = Provider.autoDispose.family<bool, String>((ref, charId) {
  final collection = ref.watch(collectionStreamProvider);
  return collection.maybeWhen(
    data: (list) => list.contains(charId),
    orElse: () => false,
  );
});

// ── Likes Firestore (collection `likes`, agrégation — cf. like_service.dart) ──
final likeServiceProvider = Provider<LikeService>((ref) => LikeService());

/// SOURCE UNIQUE du nombre de likes d'un personnage — agrégation
/// `likes.where(character_id == id).count()`. `characters/{id}.likesCount`
/// n'est PAS la source : ce champ est figé à 0 depuis l'import (écriture
/// bloquée par les règles Firestore sur `characters`), ne jamais l'afficher.
final likeCountProvider =
    FutureProvider.autoDispose.family<int, String>((ref, characterId) {
  return ref.watch(likeServiceProvider).getLikeCount(characterId);
});

/// État "j'ai liké ce personnage", lu depuis l'existence de
/// `likes/{uid}_{characterId}`. Jamais de state local parallèle.
final isLikedProvider =
    FutureProvider.autoDispose.family<bool, String>((ref, characterId) {
  return ref.watch(likeServiceProvider).isLiked(characterId);
});

final characterImagesProvider = FutureProvider.autoDispose
    .family<List<String>, Map<String, String>>((ref, params) async {
  final service = ref.watch(storageServiceProvider);
  return service.getCharacterImages(
    anime: params['anime']!,
    character: params['character']!,
  );
});

// ── Fallback slides when AniList is unreachable ──────────────────────────────
const _kFallbackSlides = [
  FeaturedSlide(
    id: 'f-anilist-1',
    title: 'Jujutsu Kaisen',
    subtitle: 'Tendance — Saison 2',
    tag: 'TENDANCE',
    primaryColor: AppColors.backgroundCard,
    secondaryColor: AppColors.rankKage,
    category: 'Shōnen',
  ),
  FeaturedSlide(
    id: 'f-anilist-2',
    title: 'Solo Leveling',
    subtitle: 'Saison 2 — Arise from the Shadow',
    tag: 'NOUVEAU',
    primaryColor: AppColors.backgroundDeep,
    secondaryColor: AppColors.rankJonin,
    category: 'Manhwa',
  ),
];
