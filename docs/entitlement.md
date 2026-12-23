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

| Durum | App Store (`currentEntitlements`) | Google Play (`queryPurchasesAsync`) | Yetki |
| --- | --- | --- | --- |
| Etkin | listede | listede | var |
| İptal edildi, süresi dolmadı | listede | listede | var |
| Ek süre | listede, bitiş tarihi geçmiş | listede | var |
| Hesap bekletme, ödeme yeniden deneniyor | yok | yok | yok |
| Süresi doldu, iade, aile paylaşımı bitti | yok | yok | yok |
| Ödeme bekliyor | yok | `pending` | yok |

Tablo mağaza belgelerine dayanır. Gerçek mağazayla deneme adımları `docs/device-test.md` dosyasındadır.

Liste uygulama açılınca, öne gelince ve her mağaza olayında okunur. Bunların hiçbiri hesap parolası sormaz. `AppStore.sync` yalnızca kullanıcı geri yüklemeyi isteyince çağrılır.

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

## Ürün geçişi

- App Store: üç ürün tek gruptadır, Pro üstte, Plus altta. Geçişi mağaza yapar.
- Google Play: yeni satın alma eskisinin yerine geçtiğini söylemezse ikisi birden ücretlenir. `PlayStoreGateway` eski aboneliği bildirir. Geçiş hemen olur, kalan süre mahsup edilir (Play'in varsayılanı).
- Play'de bir ürünün birden çok temel planı ya da teklifi varsa ilk gelen kullanılır. Bugün her ürün için tek plan beklenir.
- Play, üç gün içinde onaylanmayan satın almayı iade eder. Servis onayı yetkiyi kaydettikten sonra gönderir, olmazsa sonraki okumada yineler.

## StoreKit test dosyası

`ios/Runner/Regula.storekit` yalnızca Xcode'dan çalıştırırken (`Run`) kullanılır. Hedefe eklenmemiştir, yayın paketine girmez. İçindeki fiyatlar uydurmadır, gerçek fiyat mağazadan gelir.

## Kullanım

`entitlementProvider` yetkiyi, `entitlementServiceProvider` satın alma ve geri yüklemeyi verir. Servis ilk okuyan ekranla başlar. Bekleyen bir ödeme uygulama kapalıyken tamamlanabildiği için, ödeme ekranı eklenince sağlayıcı uygulama açılışında okunmalıdır.
