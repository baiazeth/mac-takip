import 'mac_utils.dart';
import 'oui.dart';

/// Ağda görülen / kaydedilen bir cihaz kaydı.
class DeviceRecord {
  /// Kanonik MAC adresi (AA:BB:...). MAC bilinmiyorsa boş string.
  String mac;

  /// Son bilinen IP adresi.
  String ip;

  /// Ters DNS ile bulunan ana makine adı (varsa).
  String hostname;

  /// Kullanıcının verdiği özel ad (örn. "Salon TV").
  String name;

  /// Kullanıcı bu cihazı güvenilir olarak işaretledi.
  bool trusted;

  /// Kullanıcı bu cihazı takip listesine aldı.
  bool tracked;

  /// Kullanıcı cihazı MAC adresiyle elle ekledi.
  bool manual;

  /// Bu cihaz telefonun kendisi.
  bool isSelf;

  /// Bu cihaz ağ geçidi (modem/router).
  bool isGateway;

  /// Son taramada çevrimiçi görüldü mü?
  bool online;

  DateTime firstSeen;
  DateTime lastSeen;
  int timesSeen;

  DeviceRecord({
    required this.mac,
    this.ip = '',
    this.hostname = '',
    this.name = '',
    this.trusted = false,
    this.tracked = false,
    this.manual = false,
    this.isSelf = false,
    this.isGateway = false,
    this.online = false,
    DateTime? firstSeen,
    DateTime? lastSeen,
    this.timesSeen = 0,
  })  : firstSeen = firstSeen ?? DateTime.now(),
        lastSeen = lastSeen ?? DateTime.now();

  /// Depolama anahtarı: MAC varsa MAC, yoksa IP tabanlı geçici anahtar.
  String get key => mac.isNotEmpty ? mac : 'ip:$ip';

  String get vendor => vendorForMac(mac) ?? '';

  String get deviceType => deviceTypeFor(vendor, hostname);

  /// Listede gösterilecek ad: özel ad > hostname > üretici > MAC/IP.
  String get displayName {
    if (name.trim().isNotEmpty) return name.trim();
    if (hostname.trim().isNotEmpty && hostname.trim() != ip) return hostname.trim();
    if (vendor.isNotEmpty) return vendor;
    if (mac.isNotEmpty) return mac;
    if (ip.isNotEmpty) return ip;
    return 'Bilinmeyen cihaz';
  }

  /// Bilinmeyen cihaz: hiç güvenilmemiş, takip edilmiyor, kendisi/ağ geçidi değil.
  bool get isUnknown => !trusted && !tracked && !manual && !isSelf && !isGateway;

  /// Cihazın MAC adresi Android gizliliği nedeniyle rastgele mi?
  bool get macLooksRandom {
    if (mac.isEmpty) return false;
    final c = classifyMac(mac);
    return c.isLocallyAdministered && vendorForMac(mac) == null && !isSelf && !isGateway;
  }

  DeviceRecord copyWith({
    String? mac,
    String? ip,
    String? hostname,
    String? name,
    bool? trusted,
    bool? tracked,
    bool? manual,
    bool? isSelf,
    bool? isGateway,
    bool? online,
    DateTime? firstSeen,
    DateTime? lastSeen,
    int? timesSeen,
  }) {
    return DeviceRecord(
      mac: mac ?? this.mac,
      ip: ip ?? this.ip,
      hostname: hostname ?? this.hostname,
      name: name ?? this.name,
      trusted: trusted ?? this.trusted,
      tracked: tracked ?? this.tracked,
      manual: manual ?? this.manual,
      isSelf: isSelf ?? this.isSelf,
      isGateway: isGateway ?? this.isGateway,
      online: online ?? this.online,
      firstSeen: firstSeen ?? this.firstSeen,
      lastSeen: lastSeen ?? this.lastSeen,
      timesSeen: timesSeen ?? this.timesSeen,
    );
  }

  Map<String, dynamic> toJson() => {
        'mac': mac,
        'ip': ip,
        'hostname': hostname,
        'name': name,
        'trusted': trusted,
        'tracked': tracked,
        'manual': manual,
        'isSelf': isSelf,
        'isGateway': isGateway,
        'online': online,
        'firstSeen': firstSeen.toIso8601String(),
        'lastSeen': lastSeen.toIso8601String(),
        'timesSeen': timesSeen,
      };

  factory DeviceRecord.fromJson(Map<String, dynamic> json) {
    DateTime parseDate(dynamic value) {
      if (value is String) {
        final parsed = DateTime.tryParse(value);
        if (parsed != null) return parsed;
      }
      return DateTime.now();
    }

    return DeviceRecord(
      mac: (json['mac'] as String? ?? ''),
      ip: json['ip'] as String? ?? '',
      hostname: json['hostname'] as String? ?? '',
      name: json['name'] as String? ?? '',
      trusted: json['trusted'] as bool? ?? false,
      tracked: json['tracked'] as bool? ?? false,
      manual: json['manual'] as bool? ?? false,
      isSelf: json['isSelf'] as bool? ?? false,
      isGateway: json['isGateway'] as bool? ?? false,
      online: json['online'] as bool? ?? false,
      firstSeen: parseDate(json['firstSeen']),
      lastSeen: parseDate(json['lastSeen']),
      timesSeen: json['timesSeen'] as int? ?? 0,
    );
  }
}

/// Geçmiş (olay) kaydı.
class TrackEvent {
  final String id;
  final String kind; // appeared, disappeared, unknown, scan, manual, removed, trusted
  final String message;
  final String mac;
  final String ip;
  final DateTime time;

  const TrackEvent({
    required this.id,
    required this.kind,
    required this.message,
    this.mac = '',
    this.ip = '',
    required this.time,
  });

  Map<String, dynamic> toJson() => {
        'id': id,
        'kind': kind,
        'message': message,
        'mac': mac,
        'ip': ip,
        'time': time.toIso8601String(),
      };

  factory TrackEvent.fromJson(Map<String, dynamic> json) {
    return TrackEvent(
      id: json['id'] as String? ?? '',
      kind: json['kind'] as String? ?? 'scan',
      message: json['message'] as String? ?? '',
      mac: json['mac'] as String? ?? '',
      ip: json['ip'] as String? ?? '',
      time: DateTime.tryParse(json['time'] as String? ?? '') ?? DateTime.now(),
    );
  }
}

/// Telefonun bağlı olduğu Wi-Fi ağı bilgisi.
class WifiInfo {
  final String ssid;
  final String ip;
  final String gateway;
  final String netmask;
  final int prefixLength;
  final String mac;
  final String dns;

  const WifiInfo({
    this.ssid = '',
    this.ip = '',
    this.gateway = '',
    this.netmask = '',
    this.prefixLength = 24,
    this.mac = '',
    this.dns = '',
  });

  bool get isConnected => ip.isNotEmpty;

  /// Taranacak ağın ilk 3 octet'i. IP yoksa varsayılan 192.168.1.
  String get scanBase {
    final base = networkBaseOf(ip);
    return base ?? '192.168.1.';
  }

  String get subnetText {
    if (!isConnected) return 'Wi-Fi bağlı değil';
    if (prefixLength > 0 && prefixLength < 32) {
      return '$ip /$prefixLength';
    }
    return ip;
  }

  /// Android'in gizlediği sahte MAC mi?
  bool get macIsPlaceholder => isAndroidPlaceholderMac(mac);

  WifiInfo copyWith({
    String? ssid,
    String? ip,
    String? gateway,
    String? netmask,
    int? prefixLength,
    String? mac,
    String? dns,
  }) {
    return WifiInfo(
      ssid: ssid ?? this.ssid,
      ip: ip ?? this.ip,
      gateway: gateway ?? this.gateway,
      netmask: netmask ?? this.netmask,
      prefixLength: prefixLength ?? this.prefixLength,
      mac: mac ?? this.mac,
      dns: dns ?? this.dns,
    );
  }
}

/// Uygulama ayarları.
class AppSettings {
  /// Yeni/bilinmeyen cihaz göründüğünde uyarı üret.
  bool alertUnknown;

  /// Sistem bildirimi gönder (izin varsa).
  bool notificationsEnabled;

  /// Uygulama açılışında Wi-Fi bilgisini otomatik yenile (tarama yapma).
  bool refreshOnOpen;

  AppSettings({
    this.alertUnknown = true,
    this.notificationsEnabled = true,
    this.refreshOnOpen = true,
  });

  Map<String, dynamic> toJson() => {
        'alertUnknown': alertUnknown,
        'notificationsEnabled': notificationsEnabled,
        'refreshOnOpen': refreshOnOpen,
      };

  factory AppSettings.fromJson(Map<String, dynamic> json) {
    return AppSettings(
      alertUnknown: json['alertUnknown'] as bool? ?? true,
      notificationsEnabled: json['notificationsEnabled'] as bool? ?? true,
      refreshOnOpen: json['refreshOnOpen'] as bool? ?? true,
    );
  }
}

/// Tek bir tarama sonucunda bulunan cihaz (native taraftan gelir).
class ScannedDevice {
  final String ip;
  final String mac; // bilinmiyorsa ''
  final String hostname;

  const ScannedDevice({required this.ip, this.mac = '', this.hostname = ''});
}
