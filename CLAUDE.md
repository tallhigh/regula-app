# Regula : Cycle & Period

Düzensiz döngü, PCOS, PMDD, endometriozis ve migren için gizliliği önce gelen regl takip uygulaması. Flutter, iOS ve Android. Hesap, reklam, izleyici ve ağ trafiği yok.

## Kaynaklar

- Görevler: Notion, Project Plan veritabanı. Sayfa https://app.notion.com/p/43e1329d95ad80d5a6a6f8bcdecb671d, veri kaynağı `collection://43e1329d-95ad-80de-b60c-000bf7956823`
- Çalışma düzeni ve PRD'de netleştirilen kararlar: https://app.notion.com/p/43e1329d95ad8107aeb7f020efe263ed
- PRD: https://app.notion.com/p/43e1329d95ad80e4a547dd11f7d10d28
- PRD ile görev çelişirse görev ve kararlar tablosu geçerlidir.
- Tasarım: `design/png` (görünüm), `design/html` (ölçüler), `design/tokens.json` (renk ve ölçü). `Dark-` öneki karanlık moddur. Bugün ekranının açık hali `Main`, karanlık hali `Dark-Home`.

## Değişmez kurallar

1. Uygulama ağa çıkmaz. Ödeme işlemini mağaza yapar. Android yayın sürümünde INTERNET izni yoktur.
2. Reklam, analitik, uzaktan hata izleme ve abonelik aracısı SDK'sı eklenmez. Yeni paket `docs/dependencies.md` dosyasına nedeniyle yazılır.
3. Sağlık verisi log, bildirim, widget, pano, dosya adı veya hata raporunda görünmez.
4. Kripto elle yazılmaz. Gözden geçirilmiş kütüphane kullanılır.
5. Tek kesin tahmin tarihi gösterilmez, yalnızca aralık gösterilir. 28 gün varsayımı, yumurtlama ve doğurgan gün hesabı yoktur.
6. Örüntü `eğilim` diye anlatılır. Tanı, tedavi veya neden iddiası yoktur.
7. Sahte günlük açıkken ikinci bir günlüğün varlığını belli eden metin, sayı veya davranış olmaz.
8. Kayıt, geçmiş, kilit, yedek ve CSV her zaman ücretsizdir.
9. Kullanıcıya görünen metin koda yazılmaz, çeviri dosyasından gelir. Önce Türkçe ve İngilizce yazılır.
10. Kırmızı yalnızca kanama, hata ve silme için, mavi yalnızca belirti içindir. Anlam yalnızca renkle verilmez.
11. Hekim onayı olmayan sağlık yazısı yayın derlemesine girmez.

## Metin dili

Kısa, düz cümleler. Kullanıcının cinsiyeti varsayılmaz. Suçlayan, korkutan veya utandıran ifade yok. `Gecikme` ve `anormal` denmez.

## Kod

- Klasörler: `lib/core`, `lib/data`, `lib/domain`, `lib/features/{ozellik}`, `lib/services`, `lib/ui`, `lib/app`.
- `flutter_riverpod`, `go_router`, Drift ve şifreli SQLite. `domain` klasörü Flutter'a bağlı değildir.
- Kayıt yok ile değer sıfır ayrı şeylerdir. Dokunulmamış alan `null` kalır.
- Regl günleri saat dilimi içermeyen tarihtir.
- Bitirmeden önce: `dart format .`, `flutter analyze` (sıfır uyarı), `flutter test`.
- Her görev kendi dalında: `rg-XX-kisa-ad`. Commit başlığı `RG-XX: ne değişti`.

## Bitti sayılma koşulu

Kabul ölçütlerinin hepsi kanıtlandı, testler yeşil, ekran görevi tasarımla iki modda karşılaştırıldı. Denenmeyen ölçüt denenmedi diye yazılır, geçti sayılmaz.
