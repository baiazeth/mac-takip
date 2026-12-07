import 'mac_utils.dart';

/// OUI (üretici kodu) tablosu: ilk 6 hex hane -> üretici adı.
/// Yaygın üreticileri kapsar; listede olmayan MAC'ler için
/// "Bilinmeyen üretici" döner.
const Map<String, String> kOuiVendors = {
  // Apple
  '000A27': 'Apple',
  '001B63': 'Apple',
  '001EC2': 'Apple',
  '3C0754': 'Apple',
  'F4F5D8': 'Apple',
  '8C85E8': 'Apple',
  // Samsung
  '0012FB': 'Samsung',
  '001D25': 'Samsung',
  '00214B': 'Samsung',
  'E8508B': 'Samsung',
  '5C0A5B': 'Samsung',
  '3859F9': 'Samsung',
  // Xiaomi / Redmi / Poco
  '286C07': 'Xiaomi',
  '34CE00': 'Xiaomi',
  '508F4C': 'Xiaomi',
  '64CC2E': 'Xiaomi',
  '7811DC': 'Xiaomi',
  '7C49EB': 'Xiaomi',
  '98FAE3': 'Xiaomi',
  // Huawei / Honor
  '001882': 'Huawei',
  '001E10': 'Huawei',
  '00259E': 'Huawei',
  '4846FB': 'Huawei',
  // TP-Link
  '50C7BF': 'TP-Link',
  '60A4C4': 'TP-Link',
  'AC84C6': 'TP-Link',
  'B0BE76': 'TP-Link',
  'D80D17': 'TP-Link',
  'F8633F': 'TP-Link',
  // Cisco
  '001A2F': 'Cisco',
  '000B5E': 'Cisco',
  // Intel
  '001320': 'Intel',
  '3C7C3F': 'Intel',
  'A4C3F0': 'Intel',
  'DC5360': 'Intel',
  // Dell
  '001422': 'Dell',
  '0019B9': 'Dell',
  'F80DAC': 'Dell',
  // HP
  '001708': 'HP',
  '00215A': 'HP',
  '3C152C': 'HP',
  // ASUS
  '04D9F5': 'ASUS',
  '0C9D92': 'ASUS',
  '2C4D54': 'ASUS',
  '74D435': 'ASUS',
  // Google / Nest
  '001A11': 'Google',
  'F88FCA': 'Google',
  '546009': 'Google',
  // Amazon (Echo, Kindle, Ring)
  '00FC8B': 'Amazon',
  '34D270': 'Amazon',
  '44650E': 'Amazon',
  '6854FD': 'Amazon',
  'AC63BE': 'Amazon',
  'FC65DE': 'Amazon',
  // Ubiquiti
  '00156C': 'Ubiquiti',
  '002715': 'Ubiquiti',
  '044D57': 'Ubiquiti',
  '68D79A': 'Ubiquiti',
  '802AA8': 'Ubiquiti',
  '9C3DC4': 'Ubiquiti',
  'B4FBE4': 'Ubiquiti',
  'DC9FDB': 'Ubiquiti',
  // MikroTik
  '000C42': 'MikroTik',
  '4C5E0C': 'MikroTik',
  '64D154': 'MikroTik',
  // Zyxel / Keenetic
  '04CF8C': 'Zyxel / Keenetic',
  // Sanallaştırma
  '000C29': 'VMware',
  '005056': 'VMware',
  '080027': 'Oracle VirtualBox',
  '001C42': 'Parallels',
  // Raspberry Pi
  'B827EB': 'Raspberry Pi',
  'DCA632': 'Raspberry Pi',
  'E45F01': 'Raspberry Pi',
  // Espressif (ESP8266 / ESP32 tabanlı IoT cihazları)
  '2462AB': 'Espressif (IoT)',
  '30AEA4': 'Espressif (IoT)',
  'A4CF12': 'Espressif (IoT)',
  'ECFABC': 'Espressif (IoT)',
  // LG
  '001B77': 'LG',
  'A816B2': 'LG',
  // Sony
  '045D4B': 'Sony',
  '78843C': 'Sony',
  // Philips Hue
  '001788': 'Philips Hue',
  // Hikvision / Dahua (güvenlik kameraları)
  '4419B6': 'Hikvision',
  'C056E1': 'Hikvision',
  '9002A9': 'Dahua',
  // Yazıcılar
  '001B29': 'Brother',
  '001475': 'Canon',
  '004DC3': 'Epson',
  // Oyun konsolları
  '00221D': 'Nintendo',
  '98B6AC': 'Nintendo',
  '00125A': 'Microsoft',
  '7C1E52': 'Microsoft',
  // Diğer yaygın
  '001321': 'Intel',
  '00215C': 'Intel',
  '28612D': 'Intel',
  '001E65': 'Apple',
  '3CB7AA': 'Apple',
  'F4C86F': 'Apple',
  '001E8C': 'ASUS',
  '8CEC4B': 'ASUS',
  '50EBF6': 'TP-Link',
  '9CE4B8': 'TP-Link',
  '001355': 'TP-Link',
  '0010F3': 'MikroTik',
  '6C3B6B': 'Samsung',
  'E8BB6C': 'Xiaomi',
  'F45C89': 'Xiaomi',
  '482E27': 'Huawei',
  '001A4B': 'HP',
  'B83BFD': 'Realme / Oppo',
  'A0E5A1': 'Realme / Oppo',
  '34A6DD': 'Realme / Oppo',
  '94E98E': 'Realme / Oppo',
  '00262E': 'Realme / Oppo',
  '6C8DC0': 'Realme / Oppo',
  'D4E99B': 'Realme / Oppo',
};

/// MAC adresinden üretici adını döner. Bulunamazsa null.
String? vendorForMac(String mac) {
  final oui = ouiOf(mac);
  if (oui.isEmpty) return null;
  final vendor = kOuiVendors[oui];
  if (vendor == null || vendor == 'Bilinmeyen') return null;
  return vendor;
}

/// Üretici + ana makine adına bakarak cihaz türü tahmini yapar.
/// Dönen değerler UI ikon seçiminde kullanılır:
/// router, phone, laptop, tv, camera, iot, printer, game, unknown
String deviceTypeFor(String vendor, String hostname) {
  final haystack = '${vendor.toLowerCase()} ${hostname.toLowerCase()}';
  bool has(List<String> keys) => keys.any(haystack.contains);

  if (has(['tp-link', 'mikrotik', 'zyxel', 'keenetic', 'cisco', 'ubiquiti', 'router', 'gateway', 'modem'])) {
    return 'router';
  }
  if (has(['hikvision', 'dahua', 'camera', 'kamera', 'ipcam', 'ipc'])) return 'camera';
  if (has(['brother', 'canon', 'epson', 'printer', 'yazici', 'yazıcı'])) return 'printer';
  if (has(['nintendo', 'microsoft', 'playstation', 'xbox', 'sony interactive'])) return 'game';
  if (has(['apple tv', 'chromecast', 'android tv', 'smart tv', 'lg smart', 'bravia'])) return 'tv';
  if (has(['espressif', 'iot', 'tuya', 'sonoff', 'shelly', 'hue', 'philips hue', 'robot', 'vacuum'])) {
    return 'iot';
  }
  if (has(['samsung', 'xiaomi', 'huawei', 'realme', 'oppo', 'google', 'apple', 'iphone', 'galaxy', 'redmi', 'poco', 'pixel'])) {
    // Telefon ile dizüstü/tablet ayrımı hostname'e bakarak yapılır.
    if (has(['iphone', 'galaxy', 'redmi', 'poco', 'pixel', 'phone', 'telefon'])) return 'phone';
    if (has(['macbook', 'imac', 'mac-mini', 'laptop', 'notebook'])) return 'laptop';
    return 'phone';
  }
  if (has(['dell', 'lenovo', 'intel', 'asus', 'hp ', 'hewlett', 'macbook', 'thinkpad', 'ideapad', 'laptop', 'notebook', 'desktop', 'pc'])) {
    return 'laptop';
  }
  if (has(['raspberry'])) return 'iot';
  if (has(['vmware', 'virtualbox', 'parallels'])) return 'laptop';
  if (has(['amazon', 'echo', 'kindle', 'ring'])) return 'iot';
  if (has(['lg', 'sony'])) return 'tv';
  return 'unknown';
}
