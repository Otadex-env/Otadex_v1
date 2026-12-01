import 'package:flutter_test/flutter_test.dart';
import 'package:otadex/core/services/firestore_character_service.dart';

void main() {
  group('parseCreatorWorks', () {
    test('accepte les titres en texte (10 créateurs sur 18 en base)', () {
      expect(parseCreatorWorks(['Bleach', 'Burn the Witch']),
          ['Bleach', 'Burn the Witch']);
    });

    test('accepte les titres en fiche {titre}', () {
      expect(
          parseCreatorWorks([
            {'titre': 'One Piece', 'annee': 1997},
          ]),
          ['One Piece']);
    });

    test('ignore les entrées vides ou inattendues sans planter', () {
      expect(parseCreatorWorks(['', 42, null, {'autre': 'x'}, 'Naruto']),
          ['Naruto']);
      expect(parseCreatorWorks(null), isEmpty);
    });
  });

  test('parsePowerDetails garde les pouvoirs nommés', () {
    final p = parsePowerDetails([
      {
        'nom': 'One For All',
        'description': 'Accumule la force.',
        'limite': 'Brise le corps.',
        'source': 'Épisode 1',
      },
      {'description': 'sans nom'},
      {'nom': 'Smash', 'limite': '  '},
    ]);
    expect(p.map((e) => e.name), ['One For All', 'Smash']);
    expect(p.first.source, 'Épisode 1');
    expect(p.last.limit, isNull);
  });

  test('parseSourcedQuotes refuse une réplique sans source', () {
    final q = parseSourcedQuotes([
      {'texte': 'Je suis là !', 'source': 'Épisode 12'},
      {'texte': 'Sans source'},
      'texte brut',
    ]);
    expect(q, hasLength(1));
    expect(q.single.source, 'Épisode 12');
  });

  test('parseStringList ignore ce qui n\'est pas du texte', () {
    expect(parseStringList(['a', 1, '', ' b ']), ['a', 'b']);
    expect(parseStringList('pas une liste'), isEmpty);
  });
}
