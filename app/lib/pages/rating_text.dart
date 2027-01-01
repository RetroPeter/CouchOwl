/// Bewertungen als Text, für die Titelseite und „Metadaten bearbeiten“.
library;

/// Eine Bewertung mit einer Nachkommastelle und deutschem Komma
String ratingNumber(double v, {bool whole = false}) =>
    whole ? v.round().toString() : v.toStringAsFixed(1).replaceAll('.', ',');

/// So steht eine Bewertung da: Rotten Tomatoes in Prozent, Metacritic ganz
String ratingText(String source, double v) => source == 'rt'
    ? '${ratingNumber(v, whole: true)} %'
    : ratingNumber(v, whole: source == 'metacritic');

/// Bewertungen in der Reihenfolge des Entwurfs; unbekannte Quellen am Ende
Map<String, double> sortedRatings(Map<String, double> ratings) {
  const order = ['tmdb', 'imdb', 'rt', 'metacritic', 'tvdb'];
  int rank(String source) =>
      order.contains(source) ? order.indexOf(source) : order.length;
  return Map.fromEntries(
    ratings.entries.toList()
      ..sort((a, b) => rank(a.key).compareTo(rank(b.key))),
  );
}
