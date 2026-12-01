/// Préfixe des images servies par GitHub Raw (dépôt `otadex-assets`).
///
/// Ne pas les faire passer par le CDN jsDelivr : il refuse les dépôts de plus
/// de 50 Mo (erreur 403 « Package size exceeded »), ce qui est le cas de
/// `otadex-assets` depuis décembre 2026. Seules les images déjà gardées en
/// cache par jsDelivr s'affichaient encore ; toute nouvelle image échouait.
/// L'app garde de toute façon chaque image sur le téléphone après le premier
/// affichage.
const kAssetsRawPrefix =
    'https://raw.githubusercontent.com/Otadex-env/otadex-assets/main/';

/// Ancien préfixe jsDelivr : ramené vers GitHub Raw s'il apparaît encore
/// dans une donnée.
const _cdnPrefix = 'https://cdn.jsdelivr.net/gh/Otadex-env/otadex-assets@main/';

/// Adresse d'image prête à charger, encodée proprement (espaces, accents).
String resolveImageUrl(String url) {
  var u = url.trim();
  if (u.startsWith(_cdnPrefix)) {
    u = kAssetsRawPrefix + u.substring(_cdnPrefix.length);
  }
  // `Uri.decodeFull` refuse les caractères non ASCII (« Animé ») : on ne
  // décode que les adresses déjà encodées, pour ne pas encoder deux fois.
  final ascii = u.codeUnits.every((c) => c < 128);
  if (u.contains('%')) {
    if (!ascii) return u; // mélange encodé / non encodé : laissé tel quel
    try {
      u = Uri.decodeFull(u);
    } catch (_) {
      return u;
    }
  }
  try {
    return Uri.encodeFull(u);
  } catch (_) {
    return u;
  }
}
