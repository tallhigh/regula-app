final _word = RegExp(r'\S*\p{L}\S*', unicode: true);

/// Metni en az yüzde 40 uzatır. Her sözcük kendi başından alınan harflerle
/// uzar, böylece uzun sözcükler de sınanır. Yalnızca rakam olan parçalar aynı
/// kalır, çünkü sayılar çeviride uzamaz.
String pseudo(String text) => text.replaceAllMapped(_word, (match) {
  final word = match[0]!;
  final runes = word.runes.toList();
  // Sözcükten sonraki boşluk da hesaba katılır.
  final extra = ((runes.length + 1) * 0.4).ceil();
  return word + String.fromCharCodes(runes.take(extra));
});
