/// Saf Dart yardımcıları: MAC adresi ayrıştırma / biçimlendirme,
/// sınıflandırma ve Türkçe göreli zaman. Bu dosya Flutter'a bağımlı değildir
/// ve birim testlerle doğrulanır.

/// Girilen metni kanonik biçime (AA:BB:CC:DD:EE:FF) çevirir.
/// Geçersizse null döner. `:` `-` `.` boşluk ayraçlarını ve
/// Cisco biçimi (xxxx.xxxx.xxxx) kabul eder.
String? normalizeMac(String input) {
  final cleaned = input.trim().toUpperCase().replaceAll(RegExp(r'[\s\-_\.]'), '');
  final hexOnly = cleaned.replaceAll(':', '');
  if (!RegExp(r'^[0-9A-F]{12}$').hasMatch(hexOnly)) {
    return null;
  }
  final buffer = StringBuffer();
  for (var i = 0; i < 12; i += 2) {
    if (i > 0) buffer.write(':');
    buffer.write(hexOnly.substring(i, i + 2));
  }
  return buffer.toString();
}

bool isValidMac(String input) => normalizeMac(input) != null;

/// Ayraçsız 12 haneli büyük harf temsil (örn. 001B63AABBCC).
String macHexDigits(String mac) {
  return mac.toUpperCase().replaceAll(RegExp(r'[^0-9A-F]'), '');
}

/// İlk 3 octet (üretici kodu / OUI).
String ouiOf(String mac) {
  final hex = macHexDigits(mac);
  if (hex.length < 6) return '';
  return hex.substring(0, 6);
}

/// MAC adresinin tür bilgileri.
class MacClassification {
  final bool isBroadcast;
  final bool isMulticast;
  final bool isLocallyAdministered;
  final bool isZero;

  const MacClassification({
    required this.isBroadcast,
    required this.isMulticast,
    required this.isLocallyAdministered,
    required this.isZero,
  });

  /// Kullanıcıya gösterilecek kısa etiketler.
  List<String> get labels {
    final list = <String>[];
    if (isBroadcast) {
      list.add('Broadcast (yayın)');
    } else if (isMulticast) {
      list.add('Multicast (çoklu yayın)');
    } else {
      list.add('Unicast (tekil)');
    }
    list.add(isLocallyAdministered ? 'Yerel yönetilen' : 'Evrensel (üretici)');
    return list;
  }
}

MacClassification classifyMac(String mac) {
  final hex = macHexDigits(mac);
  if (hex.length != 12) {
    return const MacClassification(
      isBroadcast: false,
      isMulticast: false,
      isLocallyAdministered: false,
      isZero: true,
    );
  }
  final firstOctet = int.parse(hex.substring(0, 2), radix: 16);
  return MacClassification(
    isBroadcast: hex == 'FFFFFFFFFFFF',
    isMulticast: (firstOctet & 0x01) != 0,
    isLocallyAdministered: (firstOctet & 0x02) != 0,
    isZero: hex == '000000000000',
  );
}

/// Android'in gizlediği sahte MAC adresi.
bool isAndroidPlaceholderMac(String mac) {
  final hex = macHexDigits(mac);
  return hex == '020000000000' || hex.isEmpty;
}

/// IPv4 adresinin ilk 3 octet'i (örn. "192.168.1."). Geçersizse null.
String? networkBaseOf(String ip) {
  final parts = ip.split('.');
  if (parts.length != 4) return null;
  for (final part in parts) {
    final value = int.tryParse(part);
    if (value == null || value < 0 || value > 255) return null;
  }
  return '${parts[0]}.${parts[1]}.${parts[2]}.';
}

bool isValidIpv4(String ip) => networkBaseOf(ip) != null;

/// İki IPv4 adresini sayısal olarak karşılaştırır (sıralama için).
int compareIpv4(String a, String b) {
  int toInt(String ip) {
    final parts = ip.split('.');
    var result = 0;
    for (var i = 0; i < 4; i++) {
      final value = i < parts.length ? (int.tryParse(parts[i]) ?? 0) : 0;
      result = (result << 8) | (value & 0xFF);
    }
    return result;
  }

  return toInt(a).compareTo(toInt(b));
}

/// Türkçe göreli zaman: "şimdi", "5 dk önce", "2 sa önce", "dün", "3 gün önce".
String relativeTimeTr(DateTime time, DateTime now) {
  final diff = now.difference(time);
  if (diff.isNegative || diff.inSeconds < 60) return 'şimdi';
  if (diff.inMinutes < 60) return '${diff.inMinutes} dk önce';
  if (diff.inHours < 24) return '${diff.inHours} sa önce';
  if (diff.inDays == 1) return 'dün';
  if (diff.inDays < 30) return '${diff.inDays} gün önce';
  return formatDateTime(time);
}

String formatDateTime(DateTime time) {
  String two(int v) => v.toString().padLeft(2, '0');
  return '${two(time.day)}.${two(time.month)}.${time.year} ${two(time.hour)}:${two(time.minute)}';
}
