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
| `period_question.dart` | Kaybolacakları ve birleşmeyi soran ortak pencere. Bugün ve kayıt ekranı da onu kullanır. |
| `period_sheets.dart` | Gün ve düzey pencereleri |

## Bir günün işaretleri

| İşaret | Şekil |
| --- | --- |
| Kanama | Dolu kutu |
| Beklenen aralık | Çizgili kutu |
| Belirti | Sayının altında çubuk. Uzunluğu en güçlü belirtiyi gösterir, düzeyi yazılmamışsa en kısasıdır. |
| Bugün | Çerçeve |

- Ara kanama, Bugün ekranının cetvelindeki gibi kanama olarak çizilir.
- Kişinin eklediği etiketler belirti sayılır. Tetikleyici, ağrı, duygu ve not çubuk olmaz, ekran okuyucu o gün için `kayıt var` der.
- Beklenen aralıktaki kanama, üstü ve altı çizgili dolu kutudur. Böylece aralık hep bütün görünür, tek bir gün öne çıkmaz.
- Aralığın son günü geçince çizgili alan kalır, ekran okuyucu artık `beklenen aralıkta` demez.
- Tahminler kapalıyken aralık da açıklaması da yoktur.
- Bugünden sonraki günler açılmaz. Telefonun saati geri alınmışsa oradaki kayıtlar yine çizilir: liste, kaydı olan en son aya kadar iner. Bu günü `readLastRecordedDay` verir.
- Haftanın ilk günü telefonun bölgesinden gelir (`RegionalFormat.firstDayOfWeek`). Ayarlar'da seçilen gün önce gelir.

## Regl yazma kuralları

- Uzun basınca o gün başlayan regl hemen yazılır ve `Düzenle` ile `Geri al` düğmeli bir satır çıkar. Başka bir regle katıldıysa satır birleşen reglin tarihlerini söyler. Yalnızca `Leke` günleri katıldıysa birleştirildi demez. Gün bir reglin içindeyse o regl açılır. Ekran okuyucuda aynı iş günün eylemler listesindedir: regl gününde `Regli düzenle`, öteki günlerde `Regl başlangıcı ekle`.
- Başka bir reglle çakışan tarih kaydedilmez. Bugünden sonrası seçilemez, kaydederken yeniden denetlenir.
- İki regl arasında en çok bir gün varsa veri katmanı onları tek regl yapar (`periodReach`). Aradaki `Leke` günleri de iki regli birleştirebilir. İkisi de önce sorulur. Yanıt hayırsa hiçbir şey yazılmaz.
- Tarih kısalınca düzeyi silinecek günler önce adıyla sorulur.
- Bütün nedenler tek sorudadır: birleşme, silinecek düzeyler, not, `Tahmine katma` ve uzun döngü yanıtı. Kaydetmenin adımları önce işlem içinde denenir, soru yalnızca sonuca bakar (`PeriodSteps`), sonra her şey geri alınır. Onaydan sonra yeniden yazılır.
- Bir kaydetme tek işlemdir. Hata olursa günlük eski halinde kalır.
- Bir günün düzeyi değişince o günün öteki alanları korunur.
- Döngünün iki tarihi de aynı kalıyorsa uzun döngü yanıtı korunur. Tarihi değişen döngünün yanıtı düşer, önce sorulur.
- Kaydedince geriye hiç regl günü kalmayacaksa `Kaydet` kapalıdır ve nedeni yazar. Ortadaki kayıtsız gün de `Yok` sayılır. Bir regli silmenin tek yolu `Bu regli sil` düğmesidir, çünkü onun `Geri al` seçeneği vardır. Kural: `hasPeriodDay`.
- İlk günler `Yok` yapılıp başta `Leke` kalırsa regl silinmez, o günden başlar.
- Düzenlemede bölünen reglin her parçası `Tahmine katma` seçimini korur. Not ilk parçada kalır.

## Geri alma

- Silme, uzun döngü yanıtı düşmüyorsa soru sormaz. Düşüyorsa önce sorulur, regldeki not ve ayar da aynı soruda yazar. Silmeden ve uzun basarak eklemeden sonra 5 saniye `Geri al` çıkar.
- Süre başka bir ekrana bakarken de işler. Dönünce dolmadıysa satır yerindedir.
- Aynı anda tek geri alma vardır. İkinci bir silme ya da ekleme ilkinin yerini alır.
- Ekran okuyucu açıkken satır kendiliğinden kapanmaz, `Kapat` düğmesi vardır. Uygulama kilitlenince satır gider.
- Satır görünürken listenin altına onun yüksekliği kadar boşluk eklenir.
- Geri alma, işlemden önceki durumu aynen getirir: tarihler, düzeyler, ara kanama, elle girilen günler, not, `Tahmine katma` seçimi ve uzun döngü yanıtları. Birleşen regller ayrılır.
- Bunun için işlemin dokunabileceği bütün günlerin önceki ve sonraki hali tutulur: gün aralığı ve ona kesintisiz bağlı bütün kanama günleri. Regl başlatmayan `Leke` günleri de buna girer, çünkü yeni bir regl onların üstünden bir sonrakine uzanabilir.
- Arada herhangi bir regl, uzun döngü yanıtı ya da bu günlerin kanaması değiştiyse `Geri al` kalkar ve hiçbir şey yazmaz. Silme ve ekleme için aynıdır, ekran okuyucu açıkken de geçerlidir. Ağrı ve not gibi öteki değerler buna girmez, geri alınca da kalır.
- Reglin satır numarası yenidir. `Yok` ya da ara kanama altında gizli kalmış elle işaretler geri gelmez. Başka fark yoktur, `undo_test.dart` bunu rastgele günlüklerde sınar.

## Yenilenme

Ekran her göründüğünde yeniden okur. Bugün ekranı da öyle yapar, bu yüzden buradaki bir değişiklik sekmeye geçince görünür. Örüntüler ekranı RG-29 ile gelir. Aynı yol ona da yeter: `TickerMode` açılınca yeniden okumak.

## Hız

- Aylar yalnızca yaklaşınca kurulur ve okunur. Bir ay, ekran yenilenene kadar bir kez okunur.
- `test/features/calendar/scroll_test.dart` bunu 10 yıllık günlükle sınar ve bir karenin süresini yazar. Ölçüm bilgisayarda, en iyileştirilmemiş derlemededir. Saniyede 60 kare telefonda ayrıca ölçülmelidir.
