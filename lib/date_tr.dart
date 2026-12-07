/// Türkçe tarih/saat biçimlendirme yardımcıları.

const List<String> kWeekdaysTr = [
  'Pazartesi',
  'Salı',
  'Çarşamba',
  'Perşembe',
  'Cuma',
  'Cumartesi',
  'Pazar',
];

const List<String> kMonthsTr = [
  'Ocak',
  'Şubat',
  'Mart',
  'Nisan',
  'Mayıs',
  'Haziran',
  'Temmuz',
  'Ağustos',
  'Eylül',
  'Ekim',
  'Kasım',
  'Aralık',
];

String twoDigits(int value) => value.toString().padLeft(2, '0');

/// 7 Aralık 2026
String formatDayMonthYear(DateTime date) =>
    '${date.day} ${kMonthsTr[date.month - 1]} ${date.year}';

/// 7 Aralık 2026 Pazar
String formatFullDate(DateTime date) =>
    '${formatDayMonthYear(date)} ${kWeekdaysTr[date.weekday - 1]}';

/// 07.12.2026
String formatShortDate(DateTime date) =>
    '${twoDigits(date.day)}.${twoDigits(date.month)}.${date.year}';

/// 20:00
String formatTime(DateTime date) =>
    '${twoDigits(date.hour)}:${twoDigits(date.minute)}';

String formatDateTimeTr(DateTime date) =>
    '${formatShortDate(date)} ${formatTime(date)}';

/// ESPN API'sinin beklediği biçim: 20261207
String espnDateParam(DateTime date) =>
    '${date.year}${twoDigits(date.month)}${twoDigits(date.day)}';

bool isSameDay(DateTime a, DateTime b) =>
    a.year == b.year && a.month == b.month && a.day == b.day;

DateTime stripTime(DateTime date) => DateTime(date.year, date.month, date.day);
