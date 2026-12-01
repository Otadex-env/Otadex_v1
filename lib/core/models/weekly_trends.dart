/// Tendances de la semaine, écrites chaque lundi par
/// `scripts/update_trends.js` dans le document Firestore `trends/weekly` :
/// animés et personnages du catalogue classés d'après leurs consultations
/// Wikipédia (anglais + français) sur 7 jours.
class TrendItem {
  final String id;

  /// Consultations Wikipédia sur les 7 jours mesurés.
  final int views;

  /// Vues de la semaine ÷ moyenne hebdomadaire des 4 semaines d'avant
  /// (1,25 = +25 %). Null quand il n'y a pas d'historique.
  final double? growth;

  const TrendItem({required this.id, required this.views, this.growth});

  /// Hausse en pourcentage arrondi (+25), ou null.
  int? get growthPercent => growth == null ? null : ((growth! - 1) * 100).round();

  /// Hausse assez nette pour être signalée (au moins +15 %).
  bool get isRising => growth != null && growth! >= 1.15;

  Map<String, dynamic> toMap() => {'id': id, 'views': views, 'growth': growth};
}

class WeeklyTrends {
  /// Bornes de la semaine mesurée, au format AAAAMMJJ.
  final String periodStart;
  final String periodEnd;
  final List<TrendItem> animes;
  final List<TrendItem> characters;

  const WeeklyTrends({
    required this.periodStart,
    required this.periodEnd,
    required this.animes,
    required this.characters,
  });

  /// Lit le document Firestore. Une entrée mal formée est ignorée ; un
  /// document sans aucune entrée valide donne null (l'app garde alors son
  /// classement interne).
  static WeeklyTrends? fromMap(Map<String, dynamic>? m) {
    if (m == null) return null;
    final animes = _items(m['animes']);
    final characters = _items(m['characters']);
    if (animes.isEmpty && characters.isEmpty) return null;
    return WeeklyTrends(
      periodStart: m['periodStart'] is String ? m['periodStart'] as String : '',
      periodEnd: m['periodEnd'] is String ? m['periodEnd'] as String : '',
      animes: animes,
      characters: characters,
    );
  }

  /// Version sans horodatage Firestore, pour le cache de l'appareil.
  Map<String, dynamic> toMap() => {
        'periodStart': periodStart,
        'periodEnd': periodEnd,
        'animes': animes.map((e) => e.toMap()).toList(),
        'characters': characters.map((e) => e.toMap()).toList(),
      };

  static List<TrendItem> _items(dynamic raw) {
    if (raw is! List) return const [];
    final out = <TrendItem>[];
    final seen = <String>{};
    for (final e in raw) {
      if (e is! Map) continue;
      final id = e['id'];
      final views = e['views'];
      final growth = e['growth'];
      if (id is! String || id.isEmpty || views is! num) continue;
      if (!seen.add(id)) continue;
      out.add(TrendItem(
        id: id,
        views: views.toInt(),
        growth: growth is num ? growth.toDouble() : null,
      ));
    }
    return out;
  }
}
