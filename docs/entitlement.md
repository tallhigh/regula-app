# Abonelik ve yetki

Yetki üç değerden biridir: `free`, `plus`, `pro`. Kaynağı yalnızca mağazadır. Sunucu, hesap ve aracı SDK yoktur. Kod `lib/domain/entitlement.dart` ve `lib/services/purchases` içindedir.

## Kurallar

- Yetkiye bağlı her şey `paidFeaturesOf` işlevindedir: özel etiket sınırı, ek temalar, widget'ta döngü bilgisi, örüntü ayrıntıları, doktor raporu. Kayıt, geçmiş, tahmin, kilit, yedek ve CSV orada yoktur, çünkü yetkiye hiç sorulmaz.
- Yetki düşünce hiçbir kayıt silinmez ya da gizlenmez. Sınır üstü özel etiketler okunur kalır, `canAddCustomLabel` yalnızca yenisini engeller.
- Birden çok abonelik varsa en yüksek yetki geçerlidir.
- Yetki cihaza aittir. Hangi günlük açık olursa olsun aynıdır.
- Satın almaya kullanıcı kimliği eklenmez. Satın alma ve yetki olayları loglanmaz, mağaza hatasının ayrıntısı servisten çıkmaz.

## Mağaza ne derse o

Yetkiyi yalnızca mağazanın etkin abonelik listesi verir ya da alır. Satın alma olayı tek başına yetki vermez, listeyi yeniden okutur. Nedeni: StoreKit iade edilmiş bir işlemi de `purchased` olayıyla bildirir.

| Durum | App Store (`currentEntitlements`) | Google Play (`queryPurchasesAsync`) | Yetki | Dayanak, App Store | Dayanak, Play |
| --- | --- | --- | --- | --- | --- |
| Etkin | listede | listede | var | Belge | Belge |
| İptal edildi, süresi dolmadı | listede | listede | var | Varsayım: durum `subscribed` kalır | Belge |
| Ek süre | listede, bitiş tarihi geçmiş | listede | var | Belge. Geçmiş tarih varsayım | Belge |
| Hesap bekletme, ödeme yeniden deneniyor | yok | yok | yok | **Varsayım**: belge yalnızca `subscribed` ve `inGracePeriod` durumlarını sayar | Belge |
| Duraklatıldı | App Store'da yok | yok | yok | - | Belge |
| Süresi doldu | yok | yok | yok | Belge | Varsayım |
| İade | yok | yok | yok | Belge | **Varsayım** |
| Aile paylaşımı bitti | yok | aile paylaşımı kapalı | yok | Belge (`revoked`) | - |
| Ödeme bekliyor | yok | listede, `pending` | yok | Varsayım | Kod: eklenti durumu ayrı verir, `ownedFrom` eler |

Belgeler: Apple `Transaction.currentEntitlements`, Google "Subscription lifecycle" (Aralık 2026'da okundu). Hiçbir satır gerçek mağazayla denenmedi. Hepsi `docs/device-test.md` dosyasında sıradadır.

Liste uygulama açılınca, öne gelince ve her mağaza olayında okunur. Bunların hiçbiri hesap parolası sormaz. `AppStore.sync` yalnızca kullanıcı geri yüklemeyi isteyince çağrılır.

### Satın almanın sonucu

`buy` çağrısının tek bir sonucu olur, `outcomes` akışından gelir.

| Sonuç | Ne zaman |
| --- | --- |
| `purchased` | Alınan ürün mağazanın listesinde görününce |
| `pending` | Ödeme ya da ebeveyn onayı bekleniyorsa. Yetki sonra `entitlementProvider` ile gelir. |
| `cancelled` | Kullanıcı vazgeçince |
| `failed` | Mağaza satın almayı başlatamayınca ya da reddedince |
| `unconfirmed` | Ödeme sayfası kapandı, ama ürün listede yok ya da mağaza yanıt vermedi. Sonraki her okuma yeniden bakar. App Store'da sonraki yenilemede başlayan değişiklik de böyle biter. |

Başka bir ürünü anan olay, örneğin bir yenileme, bekleyen satın almayı bitirmez.

Mağazanın ve eklentinin her hatası "yanıt yok" sayılır, ayrıntısı atılır. Okuma, kayıt ve onay 20 saniyeyle, geri yüklemedeki hesap girişi 5 dakikayla sınırlıdır. Bir hata sonraki okumaları durdurmaz.

## Son bilinen yetki

Son yanıt cihazda `entitlement/last.json` dosyasında durur: yetki, varsa ödenen sürenin sonu, yanıtın zamanı. Günlük veritabanında durmaz, çünkü asıl ve sahte günlük ayrı veritabanı kullanır. Dosya iOS'ta yedeğe girmez, Android'de yedek zaten kapalıdır.

Klasör `Directory.systemTemp` klasörünün yanındadır. Flutter bu yolu bir paket olmadan veren başka bir işlev sunmaz. Yol yalnızca `FileEntitlementStore.locate` içinde kurulur. Klasör beklenen biçimde değilse ya da yazılamıyorsa kayıt tutulmaz, yetki her açılışta mağazadan okunur. Günlük dosyasının yeri için ileride `path_provider` eklenirse burası da ona geçmelidir.

Yeni kayıt önce ikinci bir dosyaya yazılır, sonra eskisinin yerini alır. Yarım kayıt oluşmaz. Okunamayan dosya "son bilinen yok" sayılır ve mağazanın ilk yanıtıyla yenilenir.

### Mağaza yanıt vermezse

Son bilinen yetki, ödenen sürenin sonundan **30 gün** sonraya kadar geçerlidir. Sonra ücretsize düşer. Mağaza yanıt verdiği anda doğru yetki geri gelir.

- Bitiş tarihi bilinmiyorsa (Google Play vermez) ya da ek sürede çoktan geçmişse 30 gün son yanıttan sayılır.
- Neden hemen düşmüyor: Abonelik yenilenmiş olabilir, telefon bunu bağlantı gelince öğrenir. Ödemiş kullanıcı cezalandırılmaz.
- Neden sonsuz değil: İptal edilmiş bir abonelik bağlantı kesilerek açık tutulamaz.
- Neden 30 gün: Mağazaların ek süresi en çok bir ay kadardır. Aylık abonelikte bir yenileme dönemini de kapsar.
- Boş liste de her zaman kesin değildir. Kayıtta ücretli yetki varken liste boş gelirse mağazaya ulaşılıp ulaşılamadığına bakılır. Ulaşılamıyorsa yanıt sayılmaz.

Bilinen sınırlar:

- Play'den 30 gün hiç yanıt alamayan bir telefonda, süresi dolmamış yıllık abonelik de düşer. Play çevrimdışıyken kendi belleğinden yanıt verdiği için bu beklenen bir durum değildir.
- Telefonun saati geri alınırsa ya da kayıttaki tarih gelecekteyse süre uzar. Mağazanın ilk yanıtı tarihi düzeltir. Dosya da imzalı değildir. İkisi yalnızca geliri etkiler, veri güvenliğini etkilemez.
- StoreKit ürünleri çevrimdışıyken belleğinden verirse boş liste kesin sayılır ve yetki erken düşebilir. Bağlantı gelince düzelir. Denenmedi.
- Android eklentisi Play'e yalnızca başlangıçta bağlanır. Bağlantı yoksa `PlayStoreGateway` her okuma, satın alma ve geri yüklemeden önce bir kez yeniden bağlanır. Eklentinin bağlanma çağrısı hata fırlatırsa (Play "hazır değil" demek yerine) eklenti takılı kalır ve uygulamanın yeniden açılması gerekir.
- Play Billing'in günlük kütüphanesi `datatransport` izinsiz kalır. Android 7-13'te olaylar uygulamanın özel veritabanında birikir ve gönderme işi zamanlanır, ama veri cihazdan çıkmaz. Cihazda denenmedi.

## Ürün geçişi

- App Store: üç ürün tek gruptadır, Pro üstte, Plus altta. Geçişi mağaza yapar.
- Google Play: yeni satın alma eskisinin yerine geçtiğini söylemezse ikisi birden ücretlenir. `PlayStoreGateway` eski aboneliği bildirir. Geçiş hemen olur, kalan süre mahsup edilir (Play'in varsayılanı). **İnsan kararı bekliyor:** Pro'dan Plus'a inişte de bugün böyledir, yani Pro hemen biter. App Store inişi sonraki yenilemede yapar.
- Play'de bir ürünün birden çok temel planı ya da teklifi varsa ilk gelen kullanılır. Bugün her ürün için tek plan beklenir.
- Play, üç gün içinde onaylanmayan satın almayı iade eder. Servis onayı yetkiyi kaydettikten sonra gönderir, olmazsa sonraki okumada yineler.

## StoreKit test dosyası

`ios/Runner/Regula.storekit` yalnızca Xcode'dan çalıştırırken (`Run`) kullanılır. Hedefe eklenmemiştir, yayın paketine girmez. İçindeki fiyatlar uydurmadır, gerçek fiyat mağazadan gelir.

## Kullanım

`entitlementProvider` yetkiyi, `entitlementServiceProvider` satın alma ve geri yüklemeyi verir. Servis ilk okuyan ekranla başlar. Bekleyen bir ödeme uygulama kapalıyken tamamlanabilir. **Ödeme ekranı görevinde `entitlementProvider` uygulama açılışında okunmalıdır.**

Yetkiyi içe aktarabilen dosyalar `test/services/purchases/always_free_test.dart` içindeki listeyle sınırlıdır. Ücretli özelliği olan ekran kendi satırını ekler. Kayıt, geçmiş, kilit, yedek ve CSV kodu bu listeye hiçbir zaman girmez.
