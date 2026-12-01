import 'package:flutter_test/flutter_test.dart';
import 'package:otadex/core/constants/anime_cover_faces.dart';
import 'package:otadex/core/utils/image_url.dart';

void main() {
  test('otadex-assets reste sur GitHub Raw, accents et espaces encodés', () {
    expect(
      resolveImageUrl('https://raw.githubusercontent.com/Otadex-env/'
          'otadex-assets/main/Animé pictures/Bleach/Ichigo Kurosaki/a.jpeg'),
      'https://raw.githubusercontent.com/Otadex-env/otadex-assets/main/'
      'Anim%C3%A9%20pictures/Bleach/Ichigo%20Kurosaki/a.jpeg',
    );
  });

  test('une ancienne adresse jsDelivr est ramenée sur GitHub Raw', () {
    expect(
      resolveImageUrl('https://cdn.jsdelivr.net/gh/Otadex-env/'
          'otadex-assets@main/Anim%C3%A9%20pictures/x.jpeg'),
      'https://raw.githubusercontent.com/Otadex-env/otadex-assets/main/'
      'Anim%C3%A9%20pictures/x.jpeg',
    );
  });

  test('une adresse déjà encodée n\'est pas encodée deux fois', () {
    const url = 'https://raw.githubusercontent.com/Otadex-env/otadex-assets/'
        'main/Anim%C3%A9%20pictures/x.jpeg';
    expect(resolveImageUrl(url), endsWith('Anim%C3%A9%20pictures/x.jpeg'));
  });

  test('les autres adresses restent sur leur hôte', () {
    expect(resolveImageUrl('https://example.com/a b.png'),
        'https://example.com/a%20b.png');
  });

  test('chaque animé du fichier généré a au moins une image', () {
    expect(kAnimeCoverFaces, isNotEmpty);
    for (final e in kAnimeCoverFaces.entries) {
      expect(e.value, isNotEmpty, reason: e.key);
    }
  });
}
