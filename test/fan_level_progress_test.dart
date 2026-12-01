import 'package:flutter_test/flutter_test.dart';
import 'package:otadex/core/models/user_profile.dart';

UserProfile _withScore(int score) =>
    UserProfile.mock().copyWith(fanScore: score);

void main() {
  test('score 0 : niveau 1, 0 % vers 100 pts', () {
    final p = _withScore(0);
    expect(p.fanLevel, 1);
    expect(p.nextLevelScore, 100);
    expect(p.levelProgress, 0);
  });

  test('avancement mesuré dans le niveau en cours', () {
    expect(_withScore(50).levelProgress, closeTo(0.5, 1e-9));
    // Niveau 2 (100 → 500) : 300 pts = moitié du chemin.
    expect(_withScore(300).levelProgress, closeTo(0.5, 1e-9));
    // Niveau 4 (2000 → 5000).
    expect(_withScore(3500).levelProgress, closeTo(0.5, 1e-9));
  });

  test('seuil exact : début du niveau suivant', () {
    final p = _withScore(100);
    expect(p.fanLevel, 2);
    expect(p.levelProgress, 0);
  });

  test('niveau maximal : barre pleine', () {
    expect(_withScore(5000).levelProgress, 1);
    expect(_withScore(9999).levelProgress, 1);
  });
}
