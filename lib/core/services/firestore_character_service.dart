import 'dart:convert';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import '../models/character.dart';
import '../models/anime_entry.dart';
import '../models/creator_entry.dart';
import '../models/weekly_trends.dart';
import '../theme/app_colors.dart';
import '../constants/app_assets.dart';

/// Titres des œuvres d'un créateur. Firestore contient deux formats selon
/// l'import : `["Bleach", …]` ou `[{titre: "Bleach", …}, …]`.
List<String> parseCreatorWorks(dynamic raw) {
  if (raw is! List) return const [];
  return raw
      .map((o) => switch (o) {
            String s => s,
            Map m => (m['titre'] ?? m['title'] ?? '').toString(),
            _ => '',
          })
      .map((t) => t.trim())
      .where((t) => t.isNotEmpty)
      .toList();
}

String? _nonEmpty(dynamic v) {
  if (v is! String) return null;
  final t = v.trim();
  return t.isEmpty ? null : t;
}

/// Liste de textes, en ignorant ce qui n'est pas une chaîne non vide.
List<String> parseStringList(dynamic raw) => raw is List
    ? raw.map(_nonEmpty).whereType<String>().toList()
    : const [];

/// `pouvoirsDetail` : `[{nom, description, limite, source}]`. Un pouvoir sans
/// nom est ignoré.
List<PowerDetail> parsePowerDetails(dynamic raw) {
  if (raw is! List) return const [];
  return [
    for (final p in raw)
      if (p is Map && _nonEmpty(p['nom']) != null)
        PowerDetail(
          name: _nonEmpty(p['nom'])!,
          description: _nonEmpty(p['description']),
          limit: _nonEmpty(p['limite']),
          source: _nonEmpty(p['source']),
        ),
  ];
}

/// `repliques` : `[{texte, source}]`. Sans source, pas de réplique (règle
/// « vérifié ou absent »).
List<SourcedQuote> parseSourcedQuotes(dynamic raw) {
  if (raw is! List) return const [];
  return [
    for (final q in raw)
      if (q is Map &&
          _nonEmpty(q['texte']) != null &&
          _nonEmpty(q['source']) != null)
        SourcedQuote(
            text: _nonEmpty(q['texte'])!, source: _nonEmpty(q['source'])!),
  ];
}

class FirestoreCharacterService {
  final FirebaseFirestore _db = FirebaseFirestore.instance;

  // ── Characters ───────────────────────────────────────────────────────────────
  Future<List<Character>> getCharactersByAnime(String animeId) async {
    try {
      final snap = await _db
          .collection('characters')
          .where('animeId', isEqualTo: animeId)
          .orderBy('popularityRank')
          .get();
      return snap.docs.map((d) => _characterFromFirestore(d.id, d.data())).toList();
    } catch (_) {
      return [];
    }
  }

  Future<List<Character>> getAllCharacters({int limit = 100}) async {
    try {
      final snap = await _db
          .collection('characters')
          .orderBy('popularityRank')
          .limit(limit)
          .get();
      return snap.docs.map((d) => _characterFromFirestore(d.id, d.data())).toList();
    } catch (e) {
      debugPrint('⚠️ Firestore getAllCharacters error: $e');
      return [];
    }
  }

  // v2 : la v1 ne gardait que 300 personnages (voir getSearchPool) ; changer
  // de clé force les appareils à recharger le catalogue complet.
  static const _poolKey = 'search_pool_v2';
  static const _poolTtl = Duration(hours: 24);

  /// Catalogue élargi pour la recherche, mis en cache 24 h sur le téléphone.
  ///
  /// Le plan Firestore gratuit plafonne à 50 000 lectures/jour pour tout le
  /// projet : relire 300 documents à chaque session de recherche coûtait ~300
  /// lectures par utilisateur. Ici, on les lit une fois par jour et par
  /// appareil ; seuls les champs utiles à la recherche sont conservés (la fiche
  /// complète d'un personnage est relue à l'ouverture, document par document).
  /// Si Firestore refuse (quota dépassé, hors ligne), on retombe sur la copie
  /// périmée plutôt que sur une liste vide.
  ///
  /// Tout le catalogue est lu, sans tri ni limite : `popularityRank` est un
  /// rang à l'intérieur de chaque animé, et l'ancienne limite à 300 écartait
  /// les 2 ou 3 personnages les moins connus de chaque animé (Orochimaru,
  /// Konan, Videl…), justement ceux qu'on vient chercher.
  ///
  /// Une seule lecture à la fois, et le résultat complet est gardé en mémoire
  /// pour la session : sans cela, chaque frappe dans la recherche relancerait
  /// la lecture des ~330 documents tant que le cache n'est pas rempli.
  Future<List<Character>> getSearchPool() {
    final memo = _poolMemo;
    if (memo != null) return Future.value(memo);
    return _poolInFlight ??=
        _loadSearchPool().whenComplete(() => _poolInFlight = null);
  }

  static List<Character>? _poolMemo;
  static Future<List<Character>>? _poolInFlight;

  Future<List<Character>> _loadSearchPool() async {
    final prefs = await SharedPreferences.getInstance();
    List<Map<String, dynamic>>? cached;
    DateTime? cachedAt;
    try {
      final raw = prefs.getString(_poolKey);
      if (raw != null) {
        final m = jsonDecode(raw) as Map<String, dynamic>;
        cachedAt = DateTime.fromMillisecondsSinceEpoch(m['ts'] as int);
        cached = (m['docs'] as List<dynamic>).cast<Map<String, dynamic>>();
      }
    } catch (_) {
      cached = null; // cache illisible : on l'ignore
    }

    final fresh = cached != null &&
        cached.isNotEmpty &&
        cachedAt != null &&
        DateTime.now().difference(cachedAt) < _poolTtl;
    if (fresh) return _poolMemo = _poolToCharacters(cached);

    try {
      // Serveur uniquement : hors ligne, un get() ordinaire renverrait sans
      // erreur le cache local du SDK (souvent quelques personnages), qui
      // serait alors gardé 24 h comme s'il s'agissait du catalogue.
      final snap = await _db
          .collection('characters')
          .get(const GetOptions(source: Source.server));
      if (snap.docs.isEmpty) {
        return cached == null ? [] : _poolToCharacters(cached);
      }
      final slim = snap.docs.map((d) {
        final m = d.data();
        final images = (m['images'] as List<dynamic>?)?.cast<String>() ?? [];
        return <String, dynamic>{
          'id': d.id,
          'nom': m['nom'],
          'animeName': m['animeName'],
          'animeId': m['animeId'],
          'rang': m['rang'],
          'likesCount': m['likesCount'],
          'popularityRank': m['popularityRank'],
          'imagePath': m['imagePath'],
          'auteurId': m['auteurId'],
          'images': images.take(3).toList(),
        };
      }).toList();
      await prefs.setString(
        _poolKey,
        jsonEncode({'ts': DateTime.now().millisecondsSinceEpoch, 'docs': slim}),
      );
      return _poolMemo = _poolToCharacters(slim);
    } catch (e) {
      // Copie périmée ou liste vide, non mémorisée : la prochaine demande
      // retentera Firestore.
      debugPrint('⚠️ Firestore getSearchPool error: $e');
      return cached == null ? [] : _poolToCharacters(cached);
    }
  }

  List<Character> _poolToCharacters(List<Map<String, dynamic>> docs) => docs
      .map((m) => _characterFromFirestore(m['id'] as String, m))
      .toList();

  // ── Tendances de la semaine (trends/weekly) ─────────────────────────────────
  static const _trendsKey = 'weekly_trends_v1';
  static const _trendsTtl = Duration(hours: 24);

  /// Document `trends/weekly`, mis à jour une fois par semaine : gardé 24 h
  /// sur l'appareil, soit au plus une lecture Firestore par jour. Null si le
  /// document n'existe pas encore ou est illisible.
  Future<WeeklyTrends?> getWeeklyTrends() async {
    final prefs = await SharedPreferences.getInstance();
    WeeklyTrends? cached;
    DateTime? cachedAt;
    try {
      final raw = prefs.getString(_trendsKey);
      if (raw != null) {
        final m = jsonDecode(raw) as Map<String, dynamic>;
        cachedAt = DateTime.fromMillisecondsSinceEpoch(m['ts'] as int);
        cached = WeeklyTrends.fromMap(m['data'] as Map<String, dynamic>?);
      }
    } catch (_) {
      cached = null; // cache illisible : on l'ignore
    }
    if (cached != null &&
        cachedAt != null &&
        DateTime.now().difference(cachedAt) < _trendsTtl) {
      return cached;
    }

    try {
      final doc = await _db.collection('trends').doc('weekly').get();
      final trends = WeeklyTrends.fromMap(doc.data());
      if (trends == null) return cached;
      await prefs.setString(
        _trendsKey,
        jsonEncode({
          'ts': DateTime.now().millisecondsSinceEpoch,
          'data': trends.toMap(),
        }),
      );
      return trends;
    } catch (e) {
      debugPrint('⚠️ Firestore getWeeklyTrends error: $e');
      return cached;
    }
  }

  Future<(List<Character>, DocumentSnapshot?)> getCharactersPaginated({
    int limit = 20,
    DocumentSnapshot? lastDocument,
  }) async {
    try {
      Query<Map<String, dynamic>> query = _db
          .collection('characters')
          .orderBy('popularityRank')
          .limit(limit + 1);

      if (lastDocument != null) {
        query = query.startAfterDocument(lastDocument);
      }

      final snap = await query.get();
      final hasMore = snap.docs.length > limit;
      final docs = hasMore ? snap.docs.sublist(0, limit) : snap.docs;
      final characters =
          docs.map((d) => _characterFromFirestore(d.id, d.data())).toList();

      return (characters, hasMore && docs.isNotEmpty ? docs.last : null);
    } catch (e) {
      debugPrint('⚠️ Firestore getCharactersPaginated error: $e');
      return (<Character>[], null);
    }
  }

  Future<List<Character>> searchCharacters(String query) async {
    if (query.trim().length < 2) return [];
    final q = query.toLowerCase().trim();
    try {
      // Filtre le catalogue de recherche (cache 24 h) : l'ancienne version
      // relisait 20 documents quelconques à chaque frappe, sans garantie d'y
      // trouver le personnage cherché.
      final pool = await getSearchPool();
      return pool
          .where((c) =>
              c.name.toLowerCase().contains(q) ||
              c.animeName.toLowerCase().contains(q) ||
              (c.role?.toLowerCase().contains(q) ?? false) ||
              c.powers.any((p) => p.toLowerCase().contains(q)))
          .toList();
    } catch (_) {
      return [];
    }
  }

  Future<List<AnimeEntry>> searchAnimes(String query) async {
    if (query.trim().length < 2) return [];
    final q = query.toLowerCase().trim();
    try {
      final snap = await _db.collection('animes').get();
      return snap.docs
          .map((d) => _animeFromFirestore(d.id, d.data()))
          .where((a) =>
              a.name.toLowerCase().contains(q) ||
              a.genres.any((g) => g.toLowerCase().contains(q)))
          .toList();
    } catch (_) {
      return [];
    }
  }

  Future<List<Character>> getSameAnimeCharacters({
    required String animeId,
    required String excludeCharacterId,
    int limit = 5,
  }) async {
    try {
      final snap = await _db
          .collection('characters')
          .where('animeId', isEqualTo: animeId)
          .orderBy('popularityRank')
          .limit(limit + 1)
          .get();
      return snap.docs
          .map((d) => _characterFromFirestore(d.id, d.data()))
          .where((c) => c.id != excludeCharacterId)
          .take(limit)
          .toList();
    } catch (_) {
      return [];
    }
  }

  Future<List<AnimeEntry>> getAllAnimesWithCharacterCount() =>
      getAllAnimes();

  Future<Character?> getCharacterById(String id) async {
    try {
      final doc = await _db.collection('characters').doc(id).get();
      if (!doc.exists || doc.data() == null) return null;
      return _characterFromFirestore(doc.id, doc.data()!);
    } catch (_) {
      return null;
    }
  }

  /// Résout une liste d'IDs personnage en objets [Character], PAR ID
  /// (`whereIn` par lots de 10) — jamais en filtrant un catalogue plafonné.
  /// L'ordre de sortie suit celui de [ids] ; les IDs introuvables sont ignorés.
  Future<List<Character>> getCharactersByIds(List<String> ids) async {
    if (ids.isEmpty) return const [];
    try {
      final chunks = <List<String>>[];
      for (var i = 0; i < ids.length; i += 10) {
        chunks.add(ids.sublist(i, i + 10 > ids.length ? ids.length : i + 10));
      }
      final snaps = await Future.wait(chunks.map((chunk) => _db
          .collection('characters')
          .where(FieldPath.documentId, whereIn: chunk)
          .get()));
      final byId = <String, Character>{};
      for (final snap in snaps) {
        for (final d in snap.docs) {
          byId[d.id] = _characterFromFirestore(d.id, d.data());
        }
      }
      return [
        for (final id in ids)
          if (byId[id] != null) byId[id]!,
      ];
    } catch (e) {
      debugPrint('⚠️ Firestore getCharactersByIds error: $e');
      return const [];
    }
  }

  // ── Quizzes ──────────────────────────────────────────────────────────────────
  Future<List<QuizQuestion>> getQuizForCharacter(String characterId) async {
    try {
      final doc = await _db.collection('quizzes').doc(characterId).get();
      if (!doc.exists || doc.data() == null) return [];
      final questions = doc.data()!['questions'] as List<dynamic>? ?? [];
      return questions.map((q) {
        final m = q as Map<String, dynamic>;
        return QuizQuestion(
          question: m['question'] as String? ?? '',
          options: (m['options'] as List<dynamic>).cast<String>(),
          correctIndex: (m['correctIndex'] as num).toInt(),
        );
      }).toList();
    } catch (_) {
      return [];
    }
  }

  // ── Animes ───────────────────────────────────────────────────────────────────
  Future<List<AnimeEntry>> getAllAnimes() async {
    try {
      final snap = await _db.collection('animes').get();
      return snap.docs
          .map((d) => _animeFromFirestore(d.id, d.data()))
          .toList();
    } catch (_) {
      return [];
    }
  }

  Future<AnimeEntry?> getAnimeById(String id) async {
    try {
      final doc = await _db.collection('animes').doc(id).get();
      if (!doc.exists || doc.data() == null) return null;
      return _animeFromFirestore(doc.id, doc.data()!);
    } catch (_) {
      return null;
    }
  }

  // ── Creators ─────────────────────────────────────────────────────────────────
  Future<List<CreatorEntry>> getAllCreators() async {
    try {
      final snap = await _db.collection('creators').get();
      // Un document mal formé est ignoré seul : avant, il faisait échouer
      // toute la liste et la section « Créateur » disparaissait partout.
      final out = <CreatorEntry>[];
      for (final d in snap.docs) {
        try {
          out.add(_creatorFromFirestore(d.id, d.data()));
        } catch (_) {}
      }
      return out;
    } catch (_) {
      return [];
    }
  }

  Future<CreatorEntry?> getCreatorById(String id) async {
    try {
      final doc = await _db.collection('creators').doc(id).get();
      if (!doc.exists || doc.data() == null) return null;
      return _creatorFromFirestore(doc.id, doc.data()!);
    } catch (_) {
      return null;
    }
  }

  // ── Mapping Firestore → Character ────────────────────────────────────────────
  Character _characterFromFirestore(String id, Map<String, dynamic> d) {
    final rang = d['rang'] as String? ?? '';
    final animeId = d['animeId'] as String? ?? '';
    final pouvoirs = parseStringList(d['pouvoirs']);
    final citations = parseStringList(d['citations']);
    final trivia = parseStringList(d['trivia']);
    final popularityRank = (d['popularityRank'] as num?)?.toInt() ?? 99;

    final animePrefix = _assetPrefixForAnime(animeId);
    final relations = (d['relations'] as List<dynamic>? ?? []).map((r) {
      final rm = r as Map<String, dynamic>;
      final type = rm['type'] as String? ?? '';
      final nom = rm['nomPersonnage'] as String? ?? '';
      final derivedId = animePrefix.isNotEmpty && nom.isNotEmpty
          ? '$animePrefix-${nom.toLowerCase().replaceAll(' ', '-')}'
          : '';
      return CharacterRelation(
        id: rm['characterId'] as String? ?? derivedId,
        nom: nom,
        imageUrl: _safeImageUrl(rm['imageUrl'] as String? ?? ''),
        relationType: type,
        relationColor: _relationColor(type),
      );
    }).toList();

    final voixJP = d['voixJaponaise'] as String?;
    final voixEN = d['voixAnglaise'] as String?;
    final voiceActors = <VoiceActorMock>[
      if (voixJP != null && voixJP.isNotEmpty)
        VoiceActorMock(nom: voixJP, langue: 'Japonais', imageUrl: ''),
      if (voixEN != null && voixEN.isNotEmpty)
        VoiceActorMock(nom: voixEN, langue: 'Anglais', imageUrl: ''),
    ];

    return Character(
      id: id,
      name: d['nom'] as String? ?? '',
      animeName: d['animeName'] as String? ?? '',
      cardColor: _cardColorForAnime(animeId),
      accentColor: _accentColorForAnime(animeId),
      tier: _rankToTier(rang),
      likes: (d['likesCount'] as num?)?.toInt() ?? 0,
      imagePath: (d['imagePath'] as String?)?.isNotEmpty == true
          ? d['imagePath'] as String
          : null,
      images: () {
        final fsImages = (d['images'] as List<dynamic>?)?.cast<String>() ?? [];
        if (fsImages.isNotEmpty) return fsImages;
        return AppAssets.getByCharacterId(id);
      }(),
      category: _categoryForAnime(animeId),
      popularityRank: popularityRank,
      isTrending: popularityRank <= 3,
      isNew: false,
      isRecommended: popularityRank <= 10,
      isFeatured: popularityRank == 1,
      bio: d['description'] as String?,
      quote: citations.isNotEmpty ? citations.first : null,
      powers: pouvoirs,
      stats: const {},
      aliases: [],
      gender: d['sexe'] as String?,
      nationality: d['nationalite'] as String?,
      age: d['age'] as String?,
      birthday: d['dateNaissance'] as String?,
      status: d['statut'] as String?,
      role: rang,
      creatorId: d['auteurId'] as String?,
      animeId: animeId.isNotEmpty ? animeId : null,
      dateOfBirth: d['dateNaissance'] as String?,
      quotes: citations,
      trivia: trivia,
      aiPersonality: null,
      voiceActorIds: [],
      createdAt: (d['created_at'] as Timestamp?)?.toDate(),
      relations: relations,
      voiceActors: voiceActors,
      mediaAppearances: [],
      quizQuestions: [],
      narrativeRole: _nonEmpty(d['role']),
      hiddenRole: _nonEmpty(d['role_masque']),
      affiliation: _nonEmpty(d['affiliation']),
      lifeState: _nonEmpty(d['etat']),
      powerDetails: parsePowerDetails(d['pouvoirsDetail']),
      sourcedQuotes: parseSourcedQuotes(d['repliques']),
      revelations: parseStringList(d['revelations']),
    );
  }

  // ── Mapping Firestore → AnimeEntry ───────────────────────────────────────────
  AnimeEntry _animeFromFirestore(String id, Map<String, dynamic> d) {
    final episodes = d['episodes'];
    int totalEpisodes = 0;
    if (episodes is Map) {
      totalEpisodes = (episodes.values
          .whereType<num>()
          .fold<num>(0, (a, b) => a + b))
          .toInt();
    } else if (episodes is num) {
      totalEpisodes = episodes.toInt();
    }

    final genres = (d['genres'] as List<dynamic>?)?.cast<String>() ?? [];

    return AnimeEntry(
      id: id,
      name: d['titre'] as String? ?? '',
      originalTitle: d['titreJaponais'] as String? ?? '',
      category: genres.isNotEmpty ? genres.first : 'Shōnen',
      genres: genres,
      year: (d['annee'] as num?)?.toInt() ?? 0,
      seasons: 1,
      episodes: totalEpisodes,
      status: d['statut'] as String? ?? '',
      studio: d['studio'] as String? ?? '',
      creatorId: d['auteurId'] as String?,
      synopsis: d['synopsis'] as String? ?? '',
      cardColor: _cardColorForAnime(id),
      accentColor: _accentColorForAnime(id),
      isFeatured: true,
      tags: genres,
      animeStatus: _nonEmpty(d['statutAnime']),
      mangaStatus: _nonEmpty(d['statutManga']),
      coverUrl: _nonEmpty(d['coverUrl']),
    );
  }

  // ── Mapping Firestore → CreatorEntry ─────────────────────────────────────────
  CreatorEntry _creatorFromFirestore(String id, Map<String, dynamic> d) {
    final oeuvres = parseCreatorWorks(d['oeuvres']);

    final nom = d['nom'] as String? ?? '';
    final initials = nom.trim().split(' ').where((p) => p.isNotEmpty).take(2)
        .map((p) => p[0].toUpperCase())
        .join();

    return CreatorEntry(
      id: id,
      name: nom,
      role: d['occupation'] as String? ?? 'Mangaka',
      nationality: d['nationalite'] as String?,
      works: oeuvres,
      initials: initials,
      bio: d['bio'] as String?,
      tags: (d['influences'] as List<dynamic>?)
              ?.whereType<String>()
              .toList() ??
          [],
    );
  }

  /// Publie un commentaire et ajoute +3 au score fan de l'utilisateur.
  ///
  /// Retourne `true` si l'écriture a réussi, `false` sinon (non connecté,
  /// texte vide, réseau coupé, règle Firestore refusée…). L'écran s'appuie
  /// sur ce booléen pour afficher le bon message à l'utilisateur.
  Future<bool> submitComment(String charId, String text) async {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null || text.trim().isEmpty) return false;
    try {
      final pseudo = user.displayName ?? 'Fan OTADEX';
      final batch = _db.batch();
      final commentRef = _db.collection('comments').doc();
      batch.set(commentRef, {
        'user_id': user.uid,
        'pseudo': pseudo,
        'character_id': charId,
        'texte': text.trim(),
        'likes': 0,
        'created_at': FieldValue.serverTimestamp(),
      });
      batch.update(_db.collection('users').doc(user.uid), {
        'score_fan': FieldValue.increment(3),
      });
      await batch.commit();
      return true;
    } catch (_) {
      return false;
    }
  }

  Stream<List<Map<String, dynamic>>> streamComments(String charId) {
    return _db
        .collection('comments')
        .where('character_id', isEqualTo: charId)
        .orderBy('created_at', descending: true)
        .limit(10)
        .snapshots()
        // `id` : nécessaire pour signaler ou supprimer un commentaire.
        .map((snap) =>
            snap.docs.map((d) => {...d.data(), 'id': d.id}).toList());
  }

  Future<bool> voteForCharacter(String charId) async {
    final uid = FirebaseAuth.instance.currentUser?.uid;
    if (uid == null) return false;
    final mois = '${DateTime.now().year}-${DateTime.now().month.toString().padLeft(2, '0')}';
    final voteId = '${uid}_${charId}_$mois';
    try {
      final existing = await _db.collection('votes').doc(voteId).get();
      if (existing.exists) return false;
      final batch = _db.batch();
      batch.set(_db.collection('votes').doc(voteId), {
        'user_id': uid,
        'character_id': charId,
        'mois': mois,
        'created_at': FieldValue.serverTimestamp(),
      });
      batch.update(_db.collection('users').doc(uid), {
        'score_fan': FieldValue.increment(10),
      });
      await batch.commit();
      return true;
    } catch (_) {
      return false;
    }
  }

  // ── Helpers ──────────────────────────────────────────────────────────────────
  CharacterTier _rankToTier(String rang) {
    final r = rang.toLowerCase();
    if (r.contains('spécial')) return CharacterTier.ss;
    if (r.contains('grade 1') || r.contains('grade1')) return CharacterTier.s;
    if (r.contains('grade 2') || r.contains('grade 3') ||
        r.contains('grade2') || r.contains('grade3')) {
      return CharacterTier.a;
    }
    return CharacterTier.b;
  }

  String _relationColor(String type) {
    final t = type.toLowerCase();
    if (t.contains('élève') || t.contains('ami') || t.contains('allié')) return 'green';
    if (t.contains('rival') || t.contains('mentor')) return 'blue';
    if (t.contains('ennemi') || t.contains('antagoniste')) return 'red';
    if (t.contains('famille') || t.contains('frère') || t.contains('père')) return 'amber';
    return 'blue';
  }

  String _safeImageUrl(String url) =>
      url.startsWith('https://') ? url : '';

  // ── Config par anime (ajouter un 9e anime = 1 seul endroit à éditer) ─────────
  ({String prefix, Color cardColor, Color accentColor, String category})
      _configForAnime(String animeId) => switch (animeId) {
            'jujutsu-kaisen' => (
                prefix: 'jjk',
                cardColor: AppColors.animeJjkCard,
                accentColor: AppColors.animeJjkAccent,
                category: 'Shōnen'
              ),
            'naruto-shippuden' => (
                prefix: 'ns',
                cardColor: AppColors.animeNsCard,
                accentColor: AppColors.animeNsAccent,
                category: 'Shōnen'
              ),
            'attack-on-titan' => (
                prefix: 'aot',
                cardColor: AppColors.animeAotCard,
                accentColor: AppColors.animeAotAccent,
                category: 'Seinen'
              ),
            'one-piece' => (
                prefix: 'op',
                cardColor: AppColors.animeOpCard,
                accentColor: AppColors.animeOpAccent,
                category: 'Shōnen'
              ),
            'classroom-of-elite' => (
                prefix: 'clk',
                cardColor: AppColors.animeClkCard,
                accentColor: AppColors.animeClkAccent,
                category: 'Seinen'
              ),
            'fullmetal-alchemist' => (
                prefix: 'fma',
                cardColor: AppColors.animeFmaCard,
                accentColor: AppColors.animeFmaAccent,
                category: 'Shōnen'
              ),
            'hunter-x-hunter' => (
                prefix: 'hxh',
                cardColor: AppColors.animeHxhCard,
                accentColor: AppColors.animeHxhAccent,
                category: 'Shōnen'
              ),
            'mushoku-tensei' => (
                prefix: 'mt',
                cardColor: AppColors.animeMtCard,
                accentColor: AppColors.animeMtAccent,
                category: 'Isekai'
              ),
            're-zero' => (
                prefix: 'rz',
                cardColor: AppColors.animeRzCard,
                accentColor: AppColors.animeRzAccent,
                category: 'Isekai'
              ),
            'tokyo-revengers' => (
                prefix: 'tr',
                cardColor: AppColors.animeTrCard,
                accentColor: AppColors.animeTrAccent,
                category: 'Shōnen'
              ),
            'my-hero-academia' => (
                prefix: 'mha',
                cardColor: AppColors.animeMhaCard,
                accentColor: AppColors.animeMhaAccent,
                category: 'Shōnen'
              ),
            'fairy-tail' => (
                prefix: 'ft',
                cardColor: AppColors.animeFtCard,
                accentColor: AppColors.animeFtAccent,
                category: 'Shōnen'
              ),
            'dragon-ball' => (
                prefix: 'db',
                cardColor: AppColors.animeDbCard,
                accentColor: AppColors.animeDbAccent,
                category: 'Shōnen'
              ),
            'tokyo-ghoul' => (
                prefix: 'tg',
                cardColor: AppColors.animeTgCard,
                accentColor: AppColors.animeTgAccent,
                category: 'Seinen'
              ),
            'the-promised-neverland' => (
                prefix: 'pn',
                cardColor: AppColors.animePnCard,
                accentColor: AppColors.animePnAccent,
                category: 'Shōnen'
              ),
            'bleach' => (
                prefix: 'ble',
                cardColor: AppColors.animeBleCard,
                accentColor: AppColors.animeBleAccent,
                category: 'Shōnen'
              ),
            _ => (
                prefix: '',
                cardColor: AppColors.animeDefaultCard,
                accentColor: AppColors.animeDefaultAccent,
                category: 'Shōnen'
              ),
          };

  String _assetPrefixForAnime(String animeId) =>
      _configForAnime(animeId).prefix;
  Color _cardColorForAnime(String animeId) =>
      _configForAnime(animeId).cardColor;
  Color _accentColorForAnime(String animeId) =>
      _configForAnime(animeId).accentColor;
  String _categoryForAnime(String animeId) =>
      _configForAnime(animeId).category;
}
