# Plus ve Pro ekranı

Kod: `lib/features/paywall`. Tasarım: `design/png/Paywall.png`. Yetki ve mağaza kuralları: `docs/entitlement.md`.

- `plans.dart`: mağazadan gelen planlar ve cihazdaki tek satın alma ya da geri yükleme.
- `paywall_screen.dart`: haller. `paywall_view.dart`: parçalar.

Bu klasöre yalnızca satış ekranı girer. Klasör yetkiyi içe aktarabilir (`always_free_test.dart`), bu yüzden ücretsiz bir özelliğin kodu buraya konmaz.

## Kurallar

- Fiyat, para birimi ve deneme süresi mağazadan gelir. Kodda ve çeviri dosyasında sayı yoktur, test bakar.
- Alınacak tutar 20 puntodur. Tutar ya da deneme anan başka hiçbir yazı bu kadar büyük değildir.
- Aylık karşılık ve tasarruf yazılmaz. Servis fiyatı yalnızca metin olarak verir, metinden hesap yapılmaz.
- Geri sayım, stok ve indirim ifadesi yoktur.
- Kapatma düğmesi ilk kareden beri vardır, kaydırınca yerinde kalır, satın alma sürerken de çalışır.
- Ekran hangi günlüğün açık olduğunu bilmez, günlüğü okumaz.
- Tarayıcı ve mağaza sayfası açılmaz. Koşullar ve gizlilik uygulama içindeki taslak ekranlardır, iptal yolu düz metindir.

## Haller

| Hal | Ekran |
| --- | --- |
| Yükleniyor | Fiyat yerine kısa metin, düğme kapalı |
| Mağaza yanıt vermedi ya da ürün yok | İleti, `Yeniden dene`, düğme kapalı |
| Satın alma ya da geri yükleme sürüyor | Düğme, sekmeler ve dönem kartları kapalı, kapalı oldukları görünür. Fiyat ve koşul mağazaya giden ürününkidir. Ekran kapanabilir, iş sürer. |
| Bekleyen ödeme | Kısa bilgi, yetki yok. Hiçbir ürün satın alınamaz, sekmelere ve fiyatlara bakılabilir. Onay, ret ya da vazgeçme gelince ekran kendiliğinden değişir. |
| Satın alındı | Neyin açıldığını söyler, `Tamam` kapatır |
| İptal edildi | İleti yok, ekran seçimle geri gelir |
| Doğrulanmadı (`unconfirmed`) | Hata değil, bilgi |
| Zaten abone | Plus varken Plus sekmesinde fiyat yok, Pro satın alınabilir. Pro varken iki sekmede de satış yok. |

Satın alma `planTasksProvider` içindedir, ekranda değil. Cihaza aittir, günlüğü bilmez. Ekran kapansa ya da uygulama kilitlense de şu hallerde ayakta kalır:

- İş sürerken: ikinci satın alma başlayamaz, deneme hatırlatması kurulur.
- Ödeme beklerken: iki ürün birden ücretlenmesin diye. Bekleme, mağaza yetkiyi verince ya da aynı ürün için `failed` ya da `cancelled` bildirince biter. Geri yükleme beklemeyi bitirmez.
- Sonuç ekran kapalıyken gelmişse: bir sonraki açılışta bir kez gösterilir. Satın alındı sonucu gösterilmez, ekran planın açık olduğunu zaten söyler.

Servis beklemenin başladığını `outcomes` ile bildirir, reddedildiğini bildirmez. Bu yüzden `PlanTasks` mağaza kapısının olaylarını da yalnızca okur, işlemi onaylamaz.

Başlık sekmeye göredir. Özel etiket sınırı `/plus` yoluyla Plus sekmesini, öteki girişler Pro sekmesini açar.

## Yayından önce

- Mağazada deneme teklifi de giriş fiyatı (indirimli başlangıç) teklifi de RG-85 bitene kadar **açılmaz**. Android'de `plugin_gateway.dart` ürün başına ilk `ProductDetails` kaydını alır, teklifin ilk fiyat aşaması yıllık fiyat diye yazılabilir. Bu kod okunarak görüldü, çalıştırılmadı.
- Satış listesindeki dört özellik henüz yok: örüntü ayrıntıları, doktor raporu PDF'i, ek temalar, widget'ta döngü bilgisi.
- Koşullar ve gizlilik metni taslaktır (RG-40).
- iOS iptal metnindeki "24 saat" güncel Apple belgesiyle doğrulanmadı.
- Sandbox denemesi yapılmadı (`docs/device-test.md`).

## Bilinen sınırlar

- Mağaza hiç yanıt vermezse satın alma ve geri yükleme uygulama yeniden açılana kadar kapalı kalır (RG-85). Ödeme bekliyorken mağaza sonucu hiç bildirmezse satın alma da öyle kalır.
- Bekleyen ödeme, uygulama yeniden açılınca ekranda hatırlanmaz (RG-85).
- Deneme bilgisi gelince (RG-85): sonradan onaylanan alımda hatırlatma kurulmaz, kurulamayan bildirimi ekran söylemez, ekran açıkken gece yarısı geçerse tarihler yenilenmez.

## Tasarımdan farklar

| Tasarım | Ekran | Neden |
| --- | --- | --- |
| Belirtilerinin arkasındaki düzeni gör | Pro: Kayıtlarındaki eğilimleri gör. Plus: Regula'yı kendine göre ayarla | Neden iddiası olmaz, Plus'ta eğilim özelliği yoktur |
| Çok etkenli örüntüler | Örüntü ayrıntıları | `docs/entitlement.md` |
| Uyku, ilaç, döngü günü ve ağrıyı birlikte inceler | Uyku, ilaç, döngü günü ve ağrıdaki eğilimler | Örüntü `eğilim` diye anlatılır |
| Plus paketinin tamamı | Plus planının tamamı | Uygulama her yerde `plan` der |
| Sınırsız etiket, tema ve widget | Sınırsız etiket, ek tema, widget'ta döngü bilgisi | Widget'ın kendisi ücretli değildir |
| Kayıt, geçmiş, kilit ve yedek dosyası | Kayıt, geçmiş, kilit, yedek ve CSV | CSV de ücretsizdir |
| Sonra yılda $49,99. İstediğin an iptal et. | Yenilenme cümlesi ve iptal yolu | Mağaza kuralı. Bu yüzden deneme varken bağlantılar 844 noktalık ekranda biraz aşağıdadır |

## Deneme

Ekran denemeyi gösterebilir, ama **bugün hiçbir kullanıcı deneme görmez**. `StoreOffer` deneme süresini ve kullanıcının hakkını taşımaz. `readPlansProvider` bu yüzden `trialDays` alanını boş bırakır: düğme `Abone ol`, çizelge yok. Servis bilgiyi verince yalnızca bu sağlayıcı değişir. Mağazada o zamana kadar deneme teklifi açılmaz, yoksa ekran ile ödeme sayfası çelişir.

- Bitiş günü bugün artı deneme süresidir. Hatırlatma günü `trialEndReminder` ile hesaplanır.
- Hatırlatma sözü yalnızca bildirim izni varken yazılır. İzin yoksa aynı tarihin altında `2 gün kalır` yazar.
- Satın alma doğrulanınca `planTrialEndReminder` çağrılır. İzin istemez. Onay bekleyen bir ödeme sonradan onaylanırsa hatırlatma kurulmaz, çünkü servis o anı ayrıca bildirmez.
