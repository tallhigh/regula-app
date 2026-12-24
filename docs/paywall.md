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
| Satın alma sürüyor | Düğme kapalı, seçim kilitli. Ekran kapanabilir, satın alma sürer. |
| Bekleyen ödeme | Kısa bilgi, yetki yok. Onay gelince ekran kendiliğinden değişir. |
| Satın alındı | Neyin açıldığını söyler, `Tamam` kapatır |
| İptal edildi | İleti yok, ekran seçimle geri gelir |
| Doğrulanmadı (`unconfirmed`) | Hata değil, bilgi |
| Zaten abone | Plus varken Plus sekmesinde fiyat yok, Pro satın alınabilir. Pro varken iki sekmede de satış yok. |

Satın alma `planTasksProvider` içindedir, ekranda değil. İş sürerken sağlayıcı ayakta kalır: ekran kapansa ya da uygulama kilitlense de ikinci satın alma başlayamaz ve deneme hatırlatması kurulur. İş bitip kimse bakmıyorsa sonuç unutulur.

**Bilinen sınır:** mağaza bir satın almanın sonucunu hiç bildirmezse düğme uygulama yeniden açılana kadar kapalı kalır.

## Deneme

Ekran denemeyi gösterebilir, ama **bugün hiçbir kullanıcı deneme görmez**. `StoreOffer` deneme süresini ve kullanıcının hakkını taşımaz. `readPlansProvider` bu yüzden `trialDays` alanını boş bırakır: düğme `Abone ol`, çizelge yok. Servis bilgiyi verince yalnızca bu sağlayıcı değişir. Mağazada o zamana kadar deneme teklifi açılmaz, yoksa ekran ile ödeme sayfası çelişir.

- Bitiş günü bugün artı deneme süresidir. Hatırlatma günü `trialEndReminder` ile hesaplanır.
- Hatırlatma sözü yalnızca bildirim izni varken yazılır. İzin yoksa aynı tarihin altında `2 gün kalır` yazar.
- Satın alma doğrulanınca `planTrialEndReminder` çağrılır. İzin istemez. Onay bekleyen bir ödeme sonradan onaylanırsa hatırlatma kurulmaz, çünkü servis o anı ayrıca bildirmez.
