import 'dart:convert';

import 'package:flutter/foundation.dart';

import 'mac_utils.dart';
import 'models.dart';
import 'native_bridge.dart';

/// Uygulamanın tüm durumunu yöneten sınıf:
/// cihaz kayıtları, olay geçmişi, tarama ve kalıcı depolama.
class AppState extends ChangeNotifier {
  AppState(this._bridge);

  final NativeBridge _bridge;

  NativeBridge get bridge => _bridge;

  static const String _devicesKey = 'devices_v1';
  static const String _eventsKey = 'events_v1';
  static const String _settingsKey = 'settings_v1';
  static const int _maxEvents = 500;

  final Map<String, DeviceRecord> _devices = {};
  final List<TrackEvent> _events = [];

  AppSettings settings = AppSettings();
  WifiInfo wifi = const WifiInfo();

  bool isScanning = false;
  double scanProgress = 0;
  String scanStatus = '';
  DateTime? lastScanAt;
  int lastScanFound = 0;
  bool isLoaded = false;

  List<DeviceRecord> get devices {
    final list = _devices.values.toList();
    list.sort((a, b) {
      // Çevrimiçi olanlar üstte, sonra bilinmeyenler, sonra son görülme
      if (a.online != b.online) return a.online ? -1 : 1;
      if (a.isUnknown != b.isUnknown) return a.isUnknown ? -1 : 1;
      final bySeen = b.lastSeen.compareTo(a.lastSeen);
      if (bySeen != 0) return bySeen;
      return compareIpv4(a.ip, b.ip);
    });
    return list;
  }

  List<DeviceRecord> get onlineDevices =>
      devices.where((d) => d.online).toList();

  List<DeviceRecord> get unknownDevices =>
      devices.where((d) => d.isUnknown).toList();

  List<DeviceRecord> get trackedDevices =>
      devices.where((d) => d.tracked || d.manual).toList();

  List<DeviceRecord> get trustedDevices =>
      devices.where((d) => d.trusted).toList();

  List<TrackEvent> get events {
    final list = List<TrackEvent>.from(_events);
    list.sort((a, b) => b.time.compareTo(a.time));
    return list;
  }

  DeviceRecord? deviceByMac(String mac) {
    final normalized = normalizeMac(mac);
    if (normalized == null) return null;
    return _devices[normalized];
  }

  DeviceRecord? deviceByKey(String key) => _devices[key];

  int get onlineCount => _devices.values.where((d) => d.online).length;
  int get unknownCount => _devices.values.where((d) => d.isUnknown).length;
  int get trackedCount =>
      _devices.values.where((d) => d.tracked || d.manual).length;

  // ------------------------------------------------------------------
  // Yükleme / kaydetme
  // ------------------------------------------------------------------

  Future<void> load() async {
    try {
      final devicesRaw = await _bridge.getStorage(_devicesKey);
      if (devicesRaw != null && devicesRaw.isNotEmpty) {
        final decoded = jsonDecode(devicesRaw) as List<dynamic>;
        for (final item in decoded) {
          if (item is Map<String, dynamic>) {
            final device = DeviceRecord.fromJson(item);
            _devices[device.key] = device;
          }
        }
      }
    } catch (_) {}

    try {
      final eventsRaw = await _bridge.getStorage(_eventsKey);
      if (eventsRaw != null && eventsRaw.isNotEmpty) {
        final decoded = jsonDecode(eventsRaw) as List<dynamic>;
        for (final item in decoded) {
          if (item is Map<String, dynamic>) {
            _events.add(TrackEvent.fromJson(item));
          }
        }
      }
    } catch (_) {}

    try {
      final settingsRaw = await _bridge.getStorage(_settingsKey);
      if (settingsRaw != null && settingsRaw.isNotEmpty) {
        settings = AppSettings.fromJson(
            jsonDecode(settingsRaw) as Map<String, dynamic>);
      }
    } catch (_) {}

    isLoaded = true;
    notifyListeners();

    if (settings.refreshOnOpen) {
      await refreshWifi();
    }
    if (settings.notificationsEnabled) {
      // İzin isteme (kullanıcı reddederse uygulama içi geçmiş yine çalışır)
      await _bridge.requestNotificationPermission();
    }
  }

  Future<void> _save() async {
    final devicesJson =
        jsonEncode(_devices.values.map((d) => d.toJson()).toList());
    await _bridge.setStorage(_devicesKey, devicesJson);

    final eventsJson = jsonEncode(_events.take(_maxEvents).map((e) => e.toJson()).toList());
    await _bridge.setStorage(_eventsKey, eventsJson);

    await _bridge.setStorage(_settingsKey, jsonEncode(settings.toJson()));
  }

  // ------------------------------------------------------------------
  // Wi-Fi bilgisi
  // ------------------------------------------------------------------

  Future<WifiInfo> refreshWifi() async {
    wifi = await _bridge.getWifiInfo();
    _upsertSelfAndGateway();
    notifyListeners();
    await _save();
    return wifi;
  }

  void _upsertSelfAndGateway() {
    final now = DateTime.now();

    // Telefonun kendisi
    if (wifi.mac.isNotEmpty && !wifi.macIsPlaceholder) {
      final existing = _devices[wifi.mac];
      if (existing == null) {
        _devices[wifi.mac] = DeviceRecord(
          mac: wifi.mac,
          ip: wifi.ip,
          hostname: 'Bu telefon',
          isSelf: true,
          trusted: true,
          online: wifi.isConnected,
          firstSeen: now,
          lastSeen: now,
          timesSeen: 1,
        );
      } else {
        _devices[wifi.mac] = existing.copyWith(
          ip: wifi.ip.isNotEmpty ? wifi.ip : existing.ip,
          isSelf: true,
          trusted: true,
          online: wifi.isConnected ? true : existing.online,
          lastSeen: wifi.isConnected ? now : existing.lastSeen,
        );
      }
    }

    // Ağ geçidi IP'si biliniyorsa kaydı işaretle (MAC'i ARP'den gelir)
    if (wifi.gateway.isNotEmpty) {
      for (final entry in _devices.entries.toList()) {
        final device = entry.value;
        if (device.ip == wifi.gateway && !device.isSelf) {
          _devices[entry.key] = device.copyWith(isGateway: true, trusted: true);
        }
      }
    }
  }

  // ------------------------------------------------------------------
  // Tarama
  // ------------------------------------------------------------------

  Future<void> runScan() async {
    if (isScanning) return;
    isScanning = true;
    scanProgress = 0;
    scanStatus = 'Wi-Fi bilgisi alınıyor...';
    notifyListeners();

    try {
      wifi = await _bridge.getWifiInfo();
      final base = wifi.scanBase;
      final displayBase = base.replaceAll('.', '.');
      scanStatus = 'Ağ taranıyor: ${displayBase}0/24';
      notifyListeners();

      final foundByIp = <String, ScannedDevice>{};
      const chunkStarts = [1, 65, 129, 193];
      for (var i = 0; i < chunkStarts.length; i++) {
        final start = chunkStarts[i];
        scanStatus = 'Ağ taranıyor: $base$start-$((start + 63).clamp(1, 254))';
        notifyListeners();
        final chunk = await _bridge.scanChunk(base, start, 64);
        for (final device in chunk) {
          if (device.ip.isNotEmpty) {
            // MAC dolu olan kayıt MAC'siz kaydın üstüne yazsın
            final previous = foundByIp[device.ip];
            if (previous == null ||
                (previous.mac.isEmpty && device.mac.isNotEmpty)) {
              foundByIp[device.ip] = device;
            }
          }
        }
        scanProgress = (i + 1) / chunkStarts.length;
        notifyListeners();
      }

      // ARP tablosunu da birleştir (taramada kaçan MAC eşlemeleri için)
      final arp = await _bridge.getArpTable();
      for (final device in arp) {
        if (device.ip.isEmpty || device.mac.isEmpty) continue;
        final previous = foundByIp[device.ip];
        if (previous == null) {
          foundByIp[device.ip] = device;
        } else if (previous.mac.isEmpty) {
          foundByIp[device.ip] = ScannedDevice(
            ip: previous.ip,
            mac: device.mac,
            hostname: previous.hostname,
          );
        }
      }

      scanStatus = 'Sonuçlar işleniyor...';
      notifyListeners();
      _mergeScanResults(foundByIp.values.toList());
      lastScanAt = DateTime.now();
      lastScanFound = foundByIp.length;
      scanStatus = '';
      scanProgress = 0;
      isScanning = false;
      notifyListeners();
      await _save();
    } catch (e) {
      isScanning = false;
      scanStatus = '';
      scanProgress = 0;
      notifyListeners();
    }
  }

  void _mergeScanResults(List<ScannedDevice> scanned) {
    final now = DateTime.now();
    final seenKeys = <String>{};
    final newUnknownDevices = <DeviceRecord>[];

    _upsertSelfAndGateway();

    for (final result in scanned) {
      final normalizedMac = result.mac.isNotEmpty ? normalizeMac(result.mac) : null;
      final key = normalizedMac ?? 'ip:${result.ip}';
      seenKeys.add(key);

      final existing = _devices[key];
      if (existing == null) {
        // Aynı MAC başka anahtarla kayıtlı olabilir (IP değişmiş olabilir)
        DeviceRecord? byMac;
        if (normalizedMac != null) {
          byMac = _devices[normalizedMac];
        }
        if (byMac != null) {
          seenKeys.add(byMac.key);
          final updated = byMac.copyWith(
            ip: result.ip,
            hostname: result.hostname.isNotEmpty ? result.hostname : byMac.hostname,
            online: true,
            lastSeen: now,
            timesSeen: byMac.timesSeen + 1,
          );
          _devices[byMac.key] = updated;
          continue;
        }

        final isGatewayIp = wifi.gateway.isNotEmpty && result.ip == wifi.gateway;
        final isSelfIp = wifi.ip.isNotEmpty && result.ip == wifi.ip;
        final device = DeviceRecord(
          mac: normalizedMac ?? '',
          ip: result.ip,
          hostname: result.hostname,
          isGateway: isGatewayIp,
          isSelf: isSelfIp && normalizedMac != null && wifi.mac == normalizedMac,
          trusted: isGatewayIp,
          online: true,
          firstSeen: now,
          lastSeen: now,
          timesSeen: 1,
        );
        _devices[key] = device;

        final label = device.displayName;
        if (device.isUnknown) {
          _addEvent(
            kind: 'unknown',
            message: 'Yeni cihaz tespit edildi: $label (${result.ip})',
            mac: device.mac,
            ip: result.ip,
            time: now,
          );
          newUnknownDevices.add(device);
        } else {
          _addEvent(
            kind: 'appeared',
            message: 'Cihaz ağda görüldü: $label (${result.ip})',
            mac: device.mac,
            ip: result.ip,
            time: now,
          );
        }
      } else {
        final wasOnline = existing.online;
        final ipChanged = existing.ip.isNotEmpty && existing.ip != result.ip;
        final updated = existing.copyWith(
          ip: result.ip,
          hostname: result.hostname.isNotEmpty ? result.hostname : existing.hostname,
          online: true,
          lastSeen: now,
          timesSeen: existing.timesSeen + 1,
          isGateway: existing.isGateway ||
              (wifi.gateway.isNotEmpty && result.ip == wifi.gateway),
        );
        _devices[key] = updated;
        if (!wasOnline) {
          _addEvent(
            kind: 'appeared',
            message: 'Cihaz yeniden bağlandı: ${updated.displayName} (${result.ip})',
            mac: updated.mac,
            ip: result.ip,
            time: now,
          );
        } else if (ipChanged) {
          _addEvent(
            kind: 'appeared',
            message: 'Cihazın IP adresi değişti: ${updated.displayName} ${existing.ip} -> ${result.ip}',
            mac: updated.mac,
            ip: result.ip,
            time: now,
          );
        }
      }
    }

    // Bu taramada görülmeyen, önceden çevrimiçi cihazları çevrimdışı işaretle
    for (final entry in _devices.entries.toList()) {
      final device = entry.value;
      if (device.online && !seenKeys.contains(entry.key) && !device.manual) {
        // Elle eklenen cihazlar "çevrimdışı" olayı üretmez; sadece işaretlenir
        _devices[entry.key] = device.copyWith(online: false);
        _addEvent(
          kind: 'disappeared',
          message: 'Cihaz ayrıldı: ${device.displayName} (${device.ip})',
          mac: device.mac,
          ip: device.ip,
          time: now,
        );
      } else if (device.online && !seenKeys.contains(entry.key) && device.manual) {
        _devices[entry.key] = device.copyWith(online: false);
      }
    }

    // Elle eklenen cihaz bu taramada IP ile eşleşirse çevrimiçi yap
    _addEvent(
      kind: 'scan',
      message: 'Tarama tamamlandı: ${scanned.length} cihaz bulundu (${wifi.ssid.isNotEmpty ? wifi.ssid : 'Wi-Fi'})',
      time: now,
    );

    // Bilinmeyen yeni cihazlar için bildirim gönder
    if (settings.alertUnknown && settings.notificationsEnabled) {
      for (final device in newUnknownDevices) {
        _bridge.notify(
          'Yeni cihaz tespit edildi',
          '${device.displayName} ağa bağlandı (${device.ip}${device.mac.isNotEmpty ? ' • ${device.mac}' : ''})',
        );
      }
    }
  }

  // ------------------------------------------------------------------
  // Cihaz işlemleri
  // ------------------------------------------------------------------

  /// Elle cihaz ekleme. Başarılıysa cihazı, değilse null döner.
  DeviceRecord? addManualDevice(String macInput, String ip, String name) {
    final mac = normalizeMac(macInput);
    if (mac == null) return null;
    final now = DateTime.now();
    final existing = _devices[mac];
    if (existing != null) {
      final updated = existing.copyWith(
        manual: true,
        tracked: true,
        ip: ip.trim().isNotEmpty ? ip.trim() : existing.ip,
        name: name.trim().isNotEmpty ? name.trim() : existing.name,
      );
      _devices[mac] = updated;
      _addEvent(
        kind: 'manual',
        message: 'Cihaz takip listesine alındı: ${updated.displayName}',
        mac: mac,
        ip: updated.ip,
        time: now,
      );
      notifyListeners();
      _save();
      return updated;
    }
    final device = DeviceRecord(
      mac: mac,
      ip: ip.trim(),
      name: name.trim(),
      manual: true,
      tracked: true,
      online: false,
      firstSeen: now,
      lastSeen: now,
      timesSeen: 0,
    );
    _devices[mac] = device;
    _addEvent(
      kind: 'manual',
      message: 'Cihaz takip listesine eklendi: ${device.displayName}${device.ip.isNotEmpty ? ' (${device.ip})' : ''}',
      mac: mac,
      ip: device.ip,
      time: now,
    );
    notifyListeners();
    _save();
    return device;
  }

  void updateDevice(
    String key, {
    String? name,
    bool? trusted,
    bool? tracked,
  }) {
    final existing = _devices[key];
    if (existing == null) return;
    final updated = existing.copyWith(
      name: name ?? existing.name,
      trusted: trusted ?? existing.trusted,
      tracked: tracked ?? existing.tracked,
    );
    _devices[key] = updated;
    if (trusted != null) {
      _addEvent(
        kind: 'trusted',
        message: trusted
            ? 'Cihaz güvenilir işaretlendi: ${updated.displayName}'
            : 'Cihaz güvenilir işareti kaldırıldı: ${updated.displayName}',
        mac: updated.mac,
        ip: updated.ip,
        time: DateTime.now(),
      );
    }
    notifyListeners();
    _save();
  }

  void removeDevice(String key) {
    final existing = _devices[key];
    if (existing == null) return;
    _devices.remove(key);
    _addEvent(
      kind: 'removed',
      message: 'Cihaz kaydı silindi: ${existing.displayName}',
      mac: existing.mac,
      ip: existing.ip,
      time: DateTime.now(),
    );
    notifyListeners();
    _save();
  }

  // ------------------------------------------------------------------
  // Ayarlar / geçmiş / dışa aktarım
  // ------------------------------------------------------------------

  void updateSettings(AppSettings newSettings) {
    settings = newSettings;
    notifyListeners();
    _save();
    if (newSettings.notificationsEnabled) {
      _bridge.requestNotificationPermission();
    }
  }

  void clearHistory() {
    _events.clear();
    notifyListeners();
    _save();
  }

  void clearAllData() {
    _devices.clear();
    _events.clear();
    lastScanAt = null;
    lastScanFound = 0;
    _upsertSelfAndGateway();
    notifyListeners();
    _save();
  }

  /// Sonuçları metin olarak dışa aktarır (panoya kopyalama / paylaşma için).
  String exportText() {
    final buffer = StringBuffer();
    buffer.writeln('MAC TAKİP - TARAMA RAPORU');
    buffer.writeln('Tarih: ${formatDateTime(DateTime.now())}');
    if (wifi.ssid.isNotEmpty) buffer.writeln('Wi-Fi: ${wifi.ssid}');
    if (wifi.ip.isNotEmpty) buffer.writeln('Kendi IP: ${wifi.ip}');
    if (wifi.mac.isNotEmpty) buffer.writeln('Kendi MAC: ${wifi.mac}');
    if (wifi.gateway.isNotEmpty) buffer.writeln('Ağ geçidi: ${wifi.gateway}');
    buffer.writeln('');
    buffer.writeln('Cihazlar (${devices.length}):');
    for (final d in devices) {
      final status = d.online ? 'çevrimiçi' : 'çevrimdışı';
      final flags = [
        if (d.isSelf) 'kendisi',
        if (d.isGateway) 'ağ geçidi',
        if (d.trusted) 'güvenilir',
        if (d.tracked || d.manual) 'takipte',
        if (d.isUnknown) 'BİLİNMEYEN',
      ].join(', ');
      buffer.writeln(
          '- ${d.displayName} | IP: ${d.ip.isEmpty ? '-' : d.ip} | MAC: ${d.mac.isEmpty ? '-' : d.mac} | ${d.vendor.isEmpty ? 'Bilinmeyen üretici' : d.vendor} | $status${flags.isNotEmpty ? ' | $flags' : ''} | son görülme: ${formatDateTime(d.lastSeen)}');
    }
    return buffer.toString();
  }

  void _addEvent({
    required String kind,
    required String message,
    String mac = '',
    String ip = '',
    required DateTime time,
  }) {
    _events.insert(0, TrackEvent(
      id: '${time.microsecondsSinceEpoch}-${_events.length}',
      kind: kind,
      message: message,
      mac: mac,
      ip: ip,
      time: time,
    ));
    if (_events.length > _maxEvents) {
      _events.removeRange(_maxEvents, _events.length);
    }
  }
}
