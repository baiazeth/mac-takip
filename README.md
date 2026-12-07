# Maç Takip

Flutter ile geliştirilmiş Android uygulaması: Süper Lig ve Avrupa liglerinden
**canlı skorlar**, puan durumu, fikstür ve sonuçlar; takip ettiğin takımlar
için gol ve maç başı/bitiş uyarıları.

## Özellikler

- **Canlı maçlar** — Bugünün (veya seçtiğin günün) maçları lig lig gruplı listelenir;
  canlı maçlarda dakika/devre bilgisi kırmızı rozetle gösterilir, skorlar
  uygulama açıkken seçtiğin aralıkla (30 sn – 5 dk) otomatik yenilenir.
- **Ligler** — Süper Lig, Premier Lig, La Liga, Serie A, Bundesliga, Ligue 1,
  Şampiyonlar Ligi, Avrupa Ligi, Konferans Ligi ve daha fazlası. Her lig için
  **puan durumu** (renkli bölge göstergeleriyle), **fikstür** (7 gün) ve
  **sonuçlar** (7 gün).
- **Maç detayı** — Goller (dakika + golü atan oyuncu), kartlar, maç
  istatistikleri (topa sahip olma, şut, korner...), stadyum ve hakem bilgisi,
  takımların son maç formları.
- **Takım takibi** — Maç kartlarındaki ve puan durumundaki yıldıza dokunarak
  takımını takip et. Takip sekmesinde favori takımların önümüzdeki maçları
  ve tüm uyarı geçmişi listelenir.
- **Uyarılar** — Gol olduğunda "GOL!" bildirimi; favori takımlarının maç
  başı/bitişinde de haber verilir. İstersen uyarıları sadece favori
  takımlarına filtreleyebilirsin.

Veriler ESPN'in herkese açık skorboard API'sinden anlık çekilir (anahtar
gerekmez). Favori takımların ve ayarların yalnızca telefonda saklanır.

## APK indir / kur

Her sürüm [Releases](../../releases) sayfasında APK olarak yayınlanır:

- `mac-takip-universal.apk` — her Android telefona kurulur (önerilen)
- `mac-takip-arm64-v8a.apk` — modern telefonlar için küçük boyutlu sürüm

APK'yı telefonuna indirip dosyaya dokunman ve kurulumda
**"Bilinmeyen kaynaklardan kuruluma izin ver"** demen yeterli.
(APK kişisel kullanım için debug anahtarıyla imzalıdır.)

## Kendi APK'nı derle

Gerekenler: Flutter 3.24.5 (stable), Java 17.

```bash
flutter pub get
flutter analyze
flutter test
flutter build apk --release          # universal APK
flutter build apk --release --split-per-abi   # cihaz mimarisine göre APK'lar
```

Çıktı: `build/app/outputs/flutter-apk/app-release.apk`

GitHub Actions üzerinden de otomatik derlenir: `.github/workflows/build-apk.yml`
her push'ta artifact üretir; `v*` etiketi veya elle tetiklemede Release oluşturur.

## Notlar

- Gol uyarıları, uygulama **açıkken** yapılan periyodik yenilemelerle algılanır;
  arka planda sürekli tarama yapılmaz (pil dostu). Bildirim için uygulamanın
  bildirim iznine sahip olması gerekir.
- Canlı dakika bilgisi ESPN'in yayınladığı veriye göre güncellenir; küçük
  gecikmeler olabilir.
- Takım adları ESPN'in verisindeki yazımla gösterilir (örn. "Besiktas").

## Proje yapısı

```
lib/
  main.dart                  Uygulama kabuğu (tema, sekmeler)
  app_state.dart             Durum yönetimi, canlı takip, gol algılama, kalıcılık
  espn_api.dart              ESPN API istemcisi + JSON ayrıştırma
  native_bridge.dart         Depolama + bildirim köprüsü (MethodChannel)
  models.dart                Lig / maç / takım / puan durumu / ayar modelleri
  date_tr.dart               Türkçe tarih biçimlendirme
  widgets.dart               Maç kartı, puan tablosu, takım logosu, rozetler
  screens/
    matches_screen.dart      Günlük maçlar + tarih/lig filtresi
    leagues_screen.dart      Lig listesi + puan durumu/fikstür/sonuçlar
    match_detail_screen.dart Maç detayı (goller, istatistikler)
    favorites_screen.dart    Favori takımlar, yaklaşan maçlar, uyarı geçmişi
    tools_screen.dart        Uyarı ayarları, yenileme aralığı
android/app/src/main/kotlin/com/baiazeth/mac_takip/
  MainActivity.kt            SharedPreferences depolama + bildirimler
test/
  football_test.dart         Ayrıştırma + gol algılama birim testleri
```

Uygulama kimliği: `com.baiazeth.mac_takip` · Harici paket bağımlılığı yoktur
(yalnızca Flutter SDK).
