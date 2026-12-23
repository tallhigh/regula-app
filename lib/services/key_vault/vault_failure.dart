/// Kasanın hata türleri. Hiçbiri değer taşımaz, ayrıntı da vermez.
enum VaultFailure implements Exception {
  /// Cihaz kilitli, depo şu an okunamıyor. Sonra yeniden denenir.
  deviceLocked,

  /// Kayıt var ama açılamıyor ya da biçimi tanınmıyor. Kasa üstüne yazmaz.
  damaged,

  /// Uygulama verisi var ama anahtar kaydı yok. Kasa yeni anahtar üretmez.
  missing,

  /// Oturum bu kasanın güncel hâline ait değil. Kapatılıp yeniden açılır.
  staleSession,

  /// Depo işlemi başarısız oldu.
  storage,
}
