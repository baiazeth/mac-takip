import 'package:flutter_test/flutter_test.dart';
import 'package:mac_takip/mac_utils.dart';
import 'package:mac_takip/models.dart';
import 'package:mac_takip/oui.dart';

void main() {
  group('normalizeMac', () {
    test('iki noktalı biçimi kanonikleştirir', () {
      expect(normalizeMac('aa:bb:cc:dd:ee:ff'), 'AA:BB:CC:DD:EE:FF');
      expect(normalizeMac('AA:BB:CC:DD:EE:FF'), 'AA:BB:CC:DD:EE:FF');
    });

    test('tire ve ayraçsız biçimleri kabul eder', () {
      expect(normalizeMac('aa-bb-cc-dd-ee-ff'), 'AA:BB:CC:DD:EE:FF');
      expect(normalizeMac('aabbccddeeff'), 'AA:BB:CC:DD:EE:FF');
      expect(normalizeMac('aabb.ccdd.eeff'), 'AA:BB:CC:DD:EE:FF');
    });

    test('geçersiz girdilerde null döner', () {
      expect(normalizeMac('AA:BB:CC'), isNull);
      expect(normalizeMac('ZZ:BB:CC:DD:EE:FF'), isNull);
      expect(normalizeMac(''), isNull);
      expect(normalizeMac('AA:BB:CC:DD:EE:FF:00'), isNull);
    });
  });

  group('sınıflandırma', () {
    test('broadcast adresi', () {
      final c = classifyMac('FF:FF:FF:FF:FF:FF');
      expect(c.isBroadcast, isTrue);
      expect(c.isMulticast, isTrue);
    });

    test('yerel yönetilen adres (Android rastgele MAC)', () {
      // 02 ile başlayan adresler yerel yönetilen + tekil gönderimdir
      final c = classifyMac('02:00:00:00:00:00');
      expect(c.isLocallyAdministered, isTrue);
      expect(c.isMulticast, isFalse);
      expect(isAndroidPlaceholderMac('02:00:00:00:00:00'), isTrue);
    });

    test('multicast adresi', () {
      final c = classifyMac('01:00:5E:00:00:FB');
      expect(c.isMulticast, isTrue);
      expect(c.isLocallyAdministered, isFalse);
    });
  });

  group('OUI / üretici', () {
    test('bilinen üreticiler', () {
      expect(vendorForMac('00:1B:63:AA:BB:CC'), 'Apple');
      expect(vendorForMac('28:6C:07:11:22:33'), 'Xiaomi');
      expect(vendorForMac('50:C7:BF:11:22:33'), 'TP-Link');
      expect(vendorForMac('B8:27:EB:11:22:33'), 'Raspberry Pi');
    });

    test('bilinmeyen üretici null döner', () {
      expect(vendorForMac('02:12:34:56:78:9A'), isNull);
    });

    test('cihaz türü tahmini', () {
      expect(deviceTypeFor('TP-Link', ''), 'router');
      expect(deviceTypeFor('Hikvision', ''), 'camera');
      expect(deviceTypeFor('Espressif (IoT)', ''), 'iot');
      expect(deviceTypeFor('', 'macbook-pro'), 'laptop');
    });
  });

  group('IP yardımcıları', () {
    test('networkBaseOf', () {
      expect(networkBaseOf('192.168.1.42'), '192.168.1.');
      expect(networkBaseOf('999.1.1.1'), isNull);
      expect(networkBaseOf('bozuk'), isNull);
    });

    test('compareIpv4 sayısal sıralama yapar', () {
      expect(compareIpv4('192.168.1.2', '192.168.1.10'), lessThan(0));
      expect(compareIpv4('192.168.1.10', '192.168.1.2'), greaterThan(0));
    });
  });

  group('relativeTimeTr', () {
    final now = DateTime(2026, 12, 7, 12, 0, 0);
    test('şimdi / dakika / saat / dün', () {
      expect(relativeTimeTr(now.subtract(const Duration(seconds: 30)), now),
          'şimdi');
      expect(relativeTimeTr(now.subtract(const Duration(minutes: 5)), now),
          '5 dk önce');
      expect(relativeTimeTr(now.subtract(const Duration(hours: 3)), now),
          '3 sa önce');
      expect(relativeTimeTr(now.subtract(const Duration(days: 1)), now),
          'dün');
      expect(relativeTimeTr(now.subtract(const Duration(days: 4)), now),
          '4 gün önce');
    });
  });

  group('DeviceRecord JSON', () {
    test('gidiş-dönüş kayıpsızdır', () {
      final device = DeviceRecord(
        mac: 'AA:BB:CC:DD:EE:FF',
        ip: '192.168.1.50',
        name: 'Salon TV',
        trusted: true,
        tracked: true,
        manual: true,
        timesSeen: 7,
        firstSeen: DateTime(2026, 1, 1, 10, 0),
        lastSeen: DateTime(2026, 1, 2, 11, 30),
      );
      final restored = DeviceRecord.fromJson(device.toJson());
      expect(restored.mac, device.mac);
      expect(restored.ip, device.ip);
      expect(restored.name, 'Salon TV');
      expect(restored.displayName, 'Salon TV');
      expect(restored.trusted, isTrue);
      expect(restored.manual, isTrue);
      expect(restored.timesSeen, 7);
      expect(restored.key, 'AA:BB:CC:DD:EE:FF');
    });

    test('güvenilir olmayan yeni cihaz bilinmeyen sayılır', () {
      final device = DeviceRecord(mac: 'AA:BB:CC:DD:EE:FF');
      expect(device.isUnknown, isTrue);
      final trusted = device.copyWith(trusted: true);
      expect(trusted.isUnknown, isFalse);
    });
  });
}
