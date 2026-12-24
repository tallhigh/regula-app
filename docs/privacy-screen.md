# Gizlilik ve veriler ekranı

Kod: `lib/features/privacy`. Tasarım: `Privacy`, `Delete-All` ve karanlık halleri. Silmenin kendisi oturumdadır: `docs/session.md`, "Tüm verileri sil".

## Satırlar

- `Uygulama kilidi`: `Açık` ya da `Kapalı` ve açma yolu, `hasPin()` ile `biometricState()` yanıtından. İkisi iki günlükte aynıdır. Okunamazsa değer yazılmaz.
- `Sahte PIN`: açık ya da kapalı yazmaz. Yanıt iki günlükte farklı olurdu. `hasOtherPin()` bu ekranda çağrılmaz.
- `Kilitlenme süresi`: cihaz ayarı, `lockTimeoutProvider`.
- Otomatik silme RG-82'dedir. Satırı `Silme` kümesinde, `Tüm verileri sil` satırının üstüne gelir.

## Silme ekranı

Metin iki günlükte aynıdır ve ikisinde de doğrudur:

- Yalnızca açık günlüğü sayar (`RegulaDatabase.countRecords`). "Bu telefondaki" demez.
- PIN silinmez, metin de bunu söyler. Tasarımdaki "PIN silinir" doğru değildir.
- 0 olan sayı yazılmaz. Günlük okunamazsa sayısız cümle çıkar ve silme yine çalışır: sonraki sayfaları bozuk günlükten tek çıkış budur.
- Günlük giriş, günlük kaydı, belirti ya da ilaç kaydı olan gündür. Aynı gün bir kez sayılır. Yalnızca regl aralığında kalan gün sayılmaz.
- **Kalan sınır:** asıl günlükten silmek ikinci günlüğü de boşaltır. Ekran bunu söyleyemez, söylerse ikinci günlüğü belli eder.

### Onay kelimesi

`deleteAllWord` çeviri dosyasındadır. Büyük harf, küçük harf ve baştaki, sondaki boşluk önemsizdir, dilin harf kuralı uygulanır. Türkçede `SIL` de geçer: yabancı klavyede `İ` yoktur ve kelime parola değil, yanlış dokunmaya karşı bir adımdır.

Klavyenin bitti tuşu silmez. Kelime farklıysa altına yazılır. Kelime kilitlenince, yedek ekranına gidince ve ekran kapanınca silinir.

### Sonuç

Karar yazılınca `SessionErasing` gelir ve bütün ekranlar gider. Sonra boş Bugün açılır, karşılama gelmez (`docs/navigation.md`). `DiaryNowEmpty` bir kez "Boş bir günlükle başladın." der, yalnızca `SessionOpen.afterErasing` ise. Karar yazılamazsa hiçbir şey silinmemiştir, ekran bunu söyler.

## Tasarımdan farklar

| Fark | Neden |
| --- | --- |
| `Sahte PIN` satırında değer yerine ok | İkinci günlük belli olmasın |
| "Son yedek 6 Aralık" yok | Tarih saklanmıyor |
| Otomatik silme satırı yok | RG-82 |
| Silme cümlesi başka | Yukarıda |
| Android'de `Google Play` ve "parmak izi veya yüz" | Tasarım iOS içindir |
| Yazı yüzde 200 iken üçüncü sıfır alta iner | Sığmıyor |
