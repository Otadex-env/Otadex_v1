import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:otadex/core/models/anime_entry.dart';
import 'package:otadex/core/models/weekly_trends.dart';
import 'package:otadex/core/providers/otadex_providers.dart';

AnimeEntry _anime(String? status) => AnimeEntry(
      id: 'a',
      name: 'A',
      originalTitle: '',
      category: '',
      genres: const [],
      year: 2020,
      seasons: 1,
      episodes: 12,
      status: '',
      studio: '',
      synopsis: '',
      cardColor: Colors.black,
      accentColor: Colors.black,
      animeStatus: status,
    );

void main() {
  test('document du script : ordre gardé, entrées invalides ignorées', () {
    final t = WeeklyTrends.fromMap({
      'periodStart': '20261124',
      'periodEnd': '20261130',
      'animes': [
        {'id': 'one-piece', 'views': 33898, 'growth': 0.84},
        {'id': '', 'views': 5},
        {'views': 3},
        'texte',
        {'id': 'bleach', 'views': 5446.0, 'growth': null},
        {'id': 'one-piece', 'views': 1}, // doublon
      ],
      'characters': [
        {'id': 'jjk-gojo-satoru', 'views': 6147, 'growth': 1.3},
      ],
      'updatedAt': Object(), // horodatage Firestore : non lu
    })!;
    expect(t.animes.map((e) => e.id), ['one-piece', 'bleach']);
    expect(t.animes[1].views, 5446);
    expect(t.animes[1].growth, isNull);
    expect(t.characters.single.growthPercent, 30);
    expect(t.characters.single.isRising, isTrue);
    expect(t.animes.first.isRising, isFalse);
    expect(t.animes.first.growthPercent, -16);
  });

  test('document absent ou vide : pas de tendances', () {
    expect(WeeklyTrends.fromMap(null), isNull);
    expect(WeeklyTrends.fromMap({'animes': [], 'characters': 'x'}), isNull);
  });

  test('le cache de l\'appareil relit la même chose', () {
    final t = WeeklyTrends.fromMap({
      'periodStart': '20261124',
      'periodEnd': '20261130',
      'animes': [
        {'id': 'x', 'views': 10, 'growth': 1.5},
      ],
      'characters': const [],
    })!;
    final again = WeeklyTrends.fromMap(t.toMap())!;
    expect(again.periodEnd, '20261130');
    expect(again.animes.single.growth, 1.5);
  });

  test('« Cette saison » : seuls les animés en cours de diffusion', () {
    expect(isAiring(_anime('En cours')), isTrue);
    expect(isAiring(_anime('En cours (saison 3)')), isTrue);
    expect(isAiring(_anime('Terminé')), isFalse);
    expect(isAiring(_anime(null)), isFalse);
  });
}
