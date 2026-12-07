# MAC Takip

Flutter ile geliştirilmiş Android uygulaması: Bağlı olduğun Wi-Fi ağındaki
cihazları **MAC adresleriyle** tarar, kaydeder ve yeni/bilinmeyen bir cihaz
ağa bağlandığında haber verir.

## Özellikler

- **Ağ taraması** — Modem/router, telefon, TV, kamera vb. cihazları IP adresi,
  MAC adresi, üretici (OUI) ve çevrimiçi durumuyla listeler. Tarama, Android
  tarafında `isReachable` + yaygın port denemeleriyle yapılır, MAC eşlemeleri
  `/proc/net/arp` tablosundan okunur.
- **Bilinmeyen cihaz uyarısı** — Daha önce görülmemiş bir cihaz ağda
  belirdiğinde olay geçmişine eklenir ve bildirim gönderilir (izin verilirse).
- **Cihaz yönetimi** — Cihaza özel ad verme, "güvenilir" işaretleme, takip
  listesine alma, çevrimiçi/çevrimdışı takibi, ilk/son görülme ve görülme sayısı.
- **MAC ile elle ekleme** — IP'sini bilmesen bile MAC adresini girerek bir
  cihazı takip listesine ekleyebilirsin.
- **MAC sorgulama** — Herhangi bir MAC adresinin üreticisini, OUI kodunu ve
  türünü (unicast/multicast, yerel yönetilen/evrensel) gösterir.
- **Geçmiş** — Bağlanma/ayrılma, IP değişimi, yeni cihaz gibi olayların günlüğü.
- **Kendi ağ bilgilerin** — SSID, kendi IP/MAC adresin, ağ geçidi, alt ağ, DNS.

Veriler yalnızca telefonda (SharedPreferences) saklanır; internete gönderilmez.

## APK indir / kur

Her sürüm [Releases](../../releases) sayfasında APK olarak yayınlanır:

- `mac-takip-universal.apk` — her Android telefona kurulur (önerilen)
- `mac-takip-arm64-v8a.apk` — modern telefonlar için küçük boyutlu sürüm

APK'yı telefonuna indirip dosyaya dokunman ve kurulumda
**"Bilinmeyen kaynaklardan kuruluma izin ver"** demen yeterli.
(APK kişisel kullanım için debug anahtarıyla imzalıdır; Play Store'a çıkış
için kendi keystore'unla imzalaman gerekir.)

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

## Bilinen kısıtlamalar

- Android 6+ sürümlerinde sistem, uygulamanın **kendi MAC adresini**
  `02:00:00:00:00:00` olarak gizleyebilir. Diğer cihazların MAC adresleri
  ağ geçidinin ARP tablosundan okunur; bazı üretici ROM'larında `/proc/net/arp`
  okunamayabilir, bu durumda cihazlar yalnızca IP adresiyle listelenir.
- Telefonlar gizlilik için rastgele MAC adresi kullanabilir; aynı telefon
  zaman zaman "yeni cihaz" gibi görünebilir. Cihazı **güvenilir** işaretlersen
  tekrar uyarı vermez.
- Tarama yalnızca bağlı olduğun Wi-Fi ağının /24 alt ağını tarar
  (254 adres). Mobil veriyle tarama yapılamaz.

## Proje yapısı

```
lib/
  main.dart            Uygulama kabuğu (tema, sekmeler)
  app_state.dart       Durum yönetimi, tarama mantığı, kalıcılık
  native_bridge.dart   Kotlin köprüsü (MethodChannel) + Dart yedekleri
  models.dart          Cihaz / olay / Wi-Fi / ayar modelleri
  mac_utils.dart       MAC ayrıştırma, sınıflandırma, Türkçe zaman
  oui.dart             OUI üretici tablosu + cihaz türü tahmini
  widgets.dart         Cihaz kartı, detay paneli, ekleme penceresi
  screens/
    scan_screen.dart   Tarama + filtreli cihaz listesi
    devices_screen.dart Takip listesi / güvenilenler
    history_screen.dart Olay geçmişi
    tools_screen.dart  MAC sorgulama, bağlantı bilgisi, ayarlar
android/app/src/main/kotlin/com/baiazeth/mac_takip/
  MainActivity.kt      Wi-Fi bilgisi, ağ taraması, ARP, bildirim, depolama
test/
  mac_utils_test.dart  Birim testler
```

Uygulama kimliği: `com.baiazeth.mac_takip` · Harici paket bağımlılığı yoktur
(yalnızca Flutter SDK).
