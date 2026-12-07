import 'package:flutter/services.dart';

/// Kotlin tarafındaki MainActivity ile iletişim kanalı.
/// Yalnızca kalıcı depolama ve sistem bildirimleri için kullanılır;
/// maç verileri doğrudan ESPN API'sinden Dart tarafında alınır.
class NativeBridge {
  static const MethodChannel _channel =
      MethodChannel('com.baiazeth.mac_takip/native');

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
      // Depolama yoksa oturum içi bellek kullanılır
    }
  }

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
      // Bildirim gönderilemezse uygulama içi uyarı geçmişi yine çalışır
    }
  }
}
