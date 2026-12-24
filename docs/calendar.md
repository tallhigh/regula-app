# Takvim ve regl düzenleme

Kod: `lib/features/calendar`, `lib/features/period`. Tasarım: `Calendar`, `Period-Edit` ve karanlık halleri.

| Dosya | İçerik |
| --- | --- |
| `calendar_screen.dart` | Okuma, uzun basma, geri alma, gezinme |
| `calendar_data.dart` | Günlükten okunan her şey ve ayların önbelleği |
| `calendar_view.dart`, `calendar_month.dart` | Görünüm. Bir şey saklamaz ve yazmaz. |
| `calendar_texts.dart` | Ekran okuyucunun okuduğu gün metni |
| `calendar_menu.dart` | Kalem düğmesinin menüsü |
| `period_edit_screen.dart`, `period_edit_view.dart` | Regl ekleme ve düzenleme |
| `period_changes.dart` | Kaydetme, silme, geri alma |
| `period_sheets.dart` | Gün, düzey ve soru pencereleri |

## Bir günün işaretleri

| İşaret | Şekil |
| --- | --- |
| Kanama | Dolu kutu |
| Beklenen aralık | Çizgili kutu |
| Belirti | Sayının altında çubuk. Uzunluğu en güçlü belirtiyi gösterir, düzeyi yazılmamışsa en kısasıdır. |
| Bugün | Çerçeve |

- Ara kanama, Bugün ekranının cetvelindeki gibi kanama olarak çizilir.
- Kişinin eklediği etiketler belirti sayılır. Tetikleyici, ağrı, duygu ve not çubuk olmaz, ekran okuyucu o gün için `kayıt var` der.
- Tahminler kapalıyken aralık da açıklaması da yoktur. Aralık içindeki tek bir gün öne çıkarılmaz.
- Bugünden sonraki günler açılmaz.
- Haftanın ilk günü telefonun bölgesinden gelir (`RegionalFormat.firstDayOfWeek`). Bunun için bir ayar henüz yoktur.

## Regl yazma kuralları

- Uzun basınca o gün başlayan regl hemen yazılır ve `Düzenle` düğmeli bir satır çıkar. Gün bir reglin içindeyse o regl açılır. Ekran okuyucuda aynı iş günün eylemler listesindedir.
- Başka bir reglle çakışan tarih kaydedilmez. Bugünden sonrası seçilemez, kaydederken yeniden denetlenir.
- İki regl arasında en çok bir gün varsa veri katmanı onları tek regl yapar (`periodReach`). Ekran bunu önce sorar. Yanıt hayırsa hiçbir şey yazılmaz.
- Tarih kısalınca düzeyi silinecek günler önce adıyla sorulur.
- Bir kaydetme tek işlemdir. Hata olursa günlük eski halinde kalır.
- Bir günün düzeyi değişince o günün öteki alanları korunur.
- Silme soru sormaz, 5 saniye `Geri al` çıkar. Ekran okuyucu açıkken satır kendiliğinden kapanmaz. Uygulama kilitlenince satır gider.
- Geri alma tarihleri, düzeyleri, notu, `Tahmine katma` seçimini ve uzun döngü yanıtlarını geri getirir. Reglin satır numarası yenidir.

## Yenilenme

Ekran her göründüğünde yeniden okur. Bugün ekranı da öyle yapar, bu yüzden buradaki bir değişiklik sekmeye geçince görünür. Örüntüler ekranı RG-29 ile gelir. Aynı yol ona da yeter: `TickerMode` açılınca yeniden okumak.

## Hız

- Aylar yalnızca yaklaşınca kurulur ve okunur. Bir ay, ekran yenilenene kadar bir kez okunur.
- `test/features/calendar/scroll_test.dart` bunu 10 yıllık günlükle sınar ve bir karenin süresini yazar. Ölçüm bilgisayarda, en iyileştirilmemiş derlemededir. Saniyede 60 kare telefonda ayrıca ölçülmelidir.
