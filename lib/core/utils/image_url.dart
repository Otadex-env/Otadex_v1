/// Préfixe des images servies par GitHub Raw (dépôt `otadex-assets`).
const _rawPrefix =
    'https://raw.githubusercontent.com/Otadex-env/otadex-assets/main/';

/// Même dépôt servi par le CDN jsDelivr : mêmes fichiers, mais distribués
/// depuis un serveur proche et gardés 7 jours en cache par le téléphone
/// (GitHub Raw : 5 minutes, et un débit limité).
const _cdnPrefix = 'https://cdn.jsdelivr.net/gh/Otadex-env/otadex-assets@main/';

/// Adresse d'image prête à charger : encodée proprement (espaces, accents) et,
/// pour le dépôt `otadex-assets`, servie par jsDelivr.
String resolveImageUrl(String url) {
  var u = url.trim();
  if (u.startsWith(_rawPrefix)) {
    u = _cdnPrefix + u.substring(_rawPrefix.length);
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
