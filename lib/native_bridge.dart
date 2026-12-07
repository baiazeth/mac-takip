import 'dart:async';
import 'dart:io';

import 'package:flutter/services.dart';

import 'models.dart';

/// Kotlin tarafındaki MainActivity ile iletişim kanalı.
/// Native taraf kullanılamazsa (emülatör vb.) Dart yedeği devreye girer.
class NativeBridge {
  static const MethodChannel _channel =
      MethodChannel('com.baiazeth.mac_takip/native');

  Future<WifiInfo> getWifiInfo() async {
    try {
      final result = await _channel.invokeMapMethod<String, dynamic>('getWifiInfo');
      if (result == null) return const WifiInfo();
      return WifiInfo(
        ssid: result['ssid'] as String? ?? '',
        ip: result['ip'] as String? ?? '',
        gateway: result['gateway'] as String? ?? '',
        netmask: result['netmask'] as String? ?? '',
        prefixLength: (result['prefixLength'] as num?)?.toInt() ?? 24,
        mac: (result['mac'] as String? ?? '').toUpperCase(),
        dns: result['dns'] as String? ?? '',
      );
    } on MissingPluginException {
      return _dartWifiInfoFallback();
    } on PlatformException {
      return const WifiInfo();
    }
  }

  /// Verilen ağ bloğunu tarar (örn. base='192.168.1.', start=1, count=64).
  Future<List<ScannedDevice>> scanChunk(
      String networkBase, int start, int count) async {
    try {
      final raw = await _channel.invokeListMethod<dynamic>('scanChunk', {
        'networkBase': networkBase,
        'start': start,
        'count': count,
      });
      if (raw == null) return const [];
      final devices = <ScannedDevice>[];
      for (final item in raw) {
        if (item is Map) {
          devices.add(ScannedDevice(
            ip: item['ip']?.toString() ?? '',
            mac: (item['mac']?.toString() ?? '').toUpperCase(),
            hostname: item['hostname']?.toString() ?? '',
          ));
        }
      }
      return devices;
    } on MissingPluginException {
      return _dartScanChunk(networkBase, start, count);
    } on PlatformException {
      return const [];
    }
  }

  Future<List<ScannedDevice>> getArpTable() async {
    try {
      final raw = await _channel.invokeListMethod<dynamic>('getArpTable');
      if (raw == null) return const [];
      final devices = <ScannedDevice>[];
      for (final item in raw) {
        if (item is Map) {
          devices.add(ScannedDevice(
            ip: item['ip']?.toString() ?? '',
            mac: (item['mac']?.toString() ?? '').toUpperCase(),
            hostname: item['hostname']?.toString() ?? '',
          ));
        }
      }
      return devices;
    } on MissingPluginException {
      return const [];
    } on PlatformException {
      return const [];
    }
  }

  // ------------------------------------------------------------------
  // Depolama (SharedPreferences üzerinden JSON string)
  // ------------------------------------------------------------------

  Future<String?> getStorage(String key) async {
    try {
      return await _channel.invokeMethod<String>('getStorage', {'key': key});
    } catch (_) {
      return null;
    }
  }

  Future<void> setStorage(String key, String value) async {
    try {
      await _channel.invokeMethod<void>('setStorage', {'key': key, 'value': value});
    } catch (_) {
      // Depolama yoksa sessizce geç (oturum içi bellek kullanılır)
    }
  }

  // ------------------------------------------------------------------
  // Bildirimler / ayarlar
  // ------------------------------------------------------------------

  Future<bool> requestNotificationPermission() async {
    try {
      final result =
          await _channel.invokeMethod<bool>('requestNotificationPermission');
      return result ?? true;
    } catch (_) {
      return false;
    }
  }

  Future<void> notify(String title, String body) async {
    try {
      await _channel.invokeMethod<bool>('notify', {'title': title, 'body': body});
    } catch (_) {
      // Bildirim gönderilemezse uygulama içi geçmiş kaydı yeterlidir.
    }
  }

  Future<void> openWifiSettings() async {
    try {
      await _channel.invokeMethod<bool>('openWifiSettings');
    } catch (_) {}
  }

  // ------------------------------------------------------------------
  // Dart yedekleri (native köprü yoksa)
  // ------------------------------------------------------------------

  WifiInfo _dartWifiInfoFallback() {
    // Emülatör / masaüstü test ortamında anlamlı Wi-Fi bilgisi alınamaz.
    return const WifiInfo();
  }

  Future<List<ScannedDevice>> _dartScanChunk(
      String networkBase, int start, int count) async {
    const ports = [80, 443, 445, 22, 53, 8080];
    final found = <ScannedDevice>[];
    final futures = <Future<void>>[];
    for (var i = 0; i < count; i++) {
      final ip = '$networkBase${start + i}';
      futures.add(() async {
        for (final port in ports) {
          Socket? socket;
          try {
            socket = await Socket.connect(ip, port,
                timeout: const Duration(milliseconds: 250));
            found.add(ScannedDevice(ip: ip));
            break;
          } catch (_) {
            // port kapalı
          } finally {
            socket?.destroy();
          }
        }
      }());
    }
    await Future.wait(futures);
    return found;
  }
}
