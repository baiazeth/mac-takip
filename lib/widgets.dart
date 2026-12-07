import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'app_state.dart';
import 'mac_utils.dart';
import 'models.dart';
import 'oui.dart';

IconData iconForDeviceType(String type) {
  switch (type) {
    case 'router':
      return Icons.router;
    case 'phone':
      return Icons.smartphone;
    case 'laptop':
      return Icons.laptop;
    case 'tv':
      return Icons.tv;
    case 'camera':
      return Icons.videocam;
    case 'printer':
      return Icons.print;
    case 'game':
      return Icons.sports_esports;
    case 'iot':
      return Icons.lightbulb_outline;
    default:
      return Icons.devices_other;
  }
}

void copyToClipboard(BuildContext context, String text, String label) {
  Clipboard.setData(ClipboardData(text: text));
  ScaffoldMessenger.of(context).showSnackBar(
    SnackBar(content: Text('$label kopyalandı: $text')),
  );
}

/// Cihaz listesi öğesi.
class DeviceTile extends StatelessWidget {
  final DeviceRecord device;
  final AppState state;

  const DeviceTile({super.key, required this.device, required this.state});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final vendorText = device.vendor.isNotEmpty
        ? device.vendor
        : (device.macLooksRandom
            ? 'Rastgele MAC (gizlilik)'
            : 'Bilinmeyen üretici');

    return Card(
      margin: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
      child: ListTile(
        leading: Stack(
          clipBehavior: Clip.none,
          children: [
            CircleAvatar(
              backgroundColor: device.isUnknown
                  ? theme.colorScheme.errorContainer
                  : theme.colorScheme.primaryContainer,
              child: Icon(
                iconForDeviceType(device.deviceType),
                color: device.isUnknown
                    ? theme.colorScheme.onErrorContainer
                    : theme.colorScheme.onPrimaryContainer,
              ),
            ),
            Positioned(
              right: -2,
              bottom: -2,
              child: Container(
                width: 12,
                height: 12,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: device.online ? Colors.green : Colors.grey,
                  border: Border.all(color: theme.cardColor, width: 2),
                ),
              ),
            ),
          ],
        ),
        title: Row(
          children: [
            Expanded(
              child: Text(
                device.displayName,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(fontWeight: FontWeight.w600),
              ),
            ),
            if (device.isSelf)
              _badge(context, 'BU TELEFON', theme.colorScheme.primary)
            else if (device.isGateway)
              _badge(context, 'AĞ GEÇİDİ', theme.colorScheme.secondary)
            else if (device.isUnknown)
              _badge(context, 'BİLİNMEYEN', theme.colorScheme.error)
            else if (device.trusted)
              _badge(context, 'GÜVENİLİR', Colors.green)
            else if (device.tracked || device.manual)
              _badge(context, 'TAKİPTE', theme.colorScheme.primary),
          ],
        ),
        subtitle: Text(
          [
            if (device.ip.isNotEmpty) device.ip,
            if (device.mac.isNotEmpty) device.mac,
            vendorText,
            device.online
                ? 'çevrimiçi'
                : 'son: ${relativeTimeTr(device.lastSeen, DateTime.now())}',
          ].join('\n'),
          style: const TextStyle(fontFamily: 'monospace', fontSize: 12),
        ),
        isThreeLine: true,
        trailing: const Icon(Icons.chevron_right),
        onTap: () => showDeviceDetail(context, state, device),
      ),
    );
  }

  Widget _badge(BuildContext context, String text, Color color) {
    return Container(
      margin: const EdgeInsets.only(left: 8),
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
      decoration: BoxDecoration(
        color: color.withOpacity(0.18),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: color.withOpacity(0.6)),
      ),
      child: Text(
        text,
        style: TextStyle(
          fontSize: 10,
          fontWeight: FontWeight.bold,
          color: color,
        ),
      ),
    );
  }
}

Widget emptyState(IconData icon, String title, String subtitle) {
  return Center(
    child: Padding(
      padding: const EdgeInsets.all(32),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 64, color: Colors.grey),
          const SizedBox(height: 16),
          Text(
            title,
            textAlign: TextAlign.center,
            style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 8),
          Text(
            subtitle,
            textAlign: TextAlign.center,
            style: const TextStyle(color: Colors.grey),
          ),
        ],
      ),
    ),
  );
}

Future<bool> showConfirmDialog(
  BuildContext context, {
  required String title,
  required String message,
  String confirmText = 'Evet',
}) async {
  final result = await showDialog<bool>(
    context: context,
    builder: (context) => AlertDialog(
      title: Text(title),
      content: Text(message),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(false),
          child: const Text('Vazgeç'),
        ),
        FilledButton(
          onPressed: () => Navigator.of(context).pop(true),
          child: Text(confirmText),
        ),
      ],
    ),
  );
  return result ?? false;
}

/// Cihaz detay sayfası (alt panel).
void showDeviceDetail(BuildContext context, AppState state, DeviceRecord device) {
  final nameController = TextEditingController(text: device.name);
  showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    builder: (context) {
      return ListenableBuilder(
        listenable: state,
        builder: (context, _) {
          final current = state.deviceByKey(device.key) ?? device;
          final classification =
              current.mac.isNotEmpty ? classifyMac(current.mac) : null;
          return Padding(
            padding: EdgeInsets.only(
              left: 20,
              right: 20,
              top: 20,
              bottom: 24 + MediaQuery.of(context).viewInsets.bottom,
            ),
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      CircleAvatar(
                        child: Icon(iconForDeviceType(current.deviceType)),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              current.displayName,
                              style: const TextStyle(
                                fontSize: 20,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                            Text(
                              current.online
                                  ? 'Çevrimiçi'
                                  : 'Çevrimdışı • son görülme: ${relativeTimeTr(current.lastSeen, DateTime.now())}',
                              style: TextStyle(
                                color: current.online ? Colors.green : Colors.grey,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),
                  _detailRow('MAC adresi',
                      current.mac.isEmpty ? 'Bilinmiyor' : current.mac,
                      canCopy: current.mac.isNotEmpty, context: context),
                  _detailRow('IP adresi',
                      current.ip.isEmpty ? 'Bilinmiyor' : current.ip,
                      canCopy: current.ip.isNotEmpty, context: context),
                  _detailRow('Üretici',
                      current.vendor.isEmpty ? 'Bilinmeyen üretici' : current.vendor),
                  if (classification != null && current.mac.isNotEmpty)
                    _detailRow('MAC türü', classification.labels.join(' • ')),
                  if (current.hostname.isNotEmpty)
                    _detailRow('Ana makine adı', current.hostname),
                  _detailRow('İlk görülme', formatDateTime(current.firstSeen)),
                  _detailRow('Son görülme', formatDateTime(current.lastSeen)),
                  _detailRow('Görülme sayısı', '${current.timesSeen}'),
                  const SizedBox(height: 12),
                  TextField(
                    controller: nameController,
                    decoration: const InputDecoration(
                      labelText: 'Cihaz adı (size özel)',
                      hintText: 'örn. Salon TV, Oğlumun telefonu...',
                      border: OutlineInputBorder(),
                    ),
                  ),
                  const SizedBox(height: 8),
                  Align(
                    alignment: Alignment.centerRight,
                    child: FilledButton.icon(
                      icon: const Icon(Icons.save),
                      label: const Text('Adı kaydet'),
                      onPressed: () {
                        state.updateDevice(current.key,
                            name: nameController.text.trim());
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(content: Text('Cihaz adı kaydedildi')),
                        );
                      },
                    ),
                  ),
                  SwitchListTile(
                    title: const Text('Güvenilir cihaz'),
                    subtitle: const Text(
                        'Bu cihazın ağda olması sorun değil, uyarı verilmez'),
                    value: current.trusted,
                    onChanged: current.isSelf || current.isGateway
                        ? null
                        : (value) =>
                            state.updateDevice(current.key, trusted: value),
                  ),
                  SwitchListTile(
                    title: const Text('Takip listesinde'),
                    subtitle: const Text(
                        'Cihaz her taramada çevrimiçi/çevrimdışı olarak izlenir'),
                    value: current.tracked || current.manual,
                    onChanged: (value) =>
                        state.updateDevice(current.key, tracked: value),
                  ),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      Expanded(
                        child: OutlinedButton.icon(
                          icon: const Icon(Icons.copy),
                          label: const Text('MAC kopyala'),
                          onPressed: current.mac.isEmpty
                              ? null
                              : () => copyToClipboard(context, current.mac, 'MAC'),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: OutlinedButton.icon(
                          icon: const Icon(Icons.copy),
                          label: const Text('IP kopyala'),
                          onPressed: current.ip.isEmpty
                              ? null
                              : () => copyToClipboard(context, current.ip, 'IP'),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  SizedBox(
                    width: double.infinity,
                    child: TextButton.icon(
                      icon: const Icon(Icons.delete_outline, color: Colors.red),
                      label: const Text('Kaydı sil',
                          style: TextStyle(color: Colors.red)),
                      onPressed: () async {
                        final confirmed = await showConfirmDialog(
                          context,
                          title: 'Cihaz silinsin mi?',
                          message:
                              '${current.displayName} kaydı silinecek. Cihaz tekrar ağda görülürse yeniden eklenir.',
                          confirmText: 'Sil',
                        );
                        if (!context.mounted) return;
                        if (confirmed) {
                          state.removeDevice(current.key);
                          Navigator.of(context).pop();
                        }
                      },
                    ),
                  ),
                ],
              ),
            ),
          );
        },
      );
    },
  );
}

Widget _detailRow(String label, String value,
    {bool canCopy = false, BuildContext? context}) {
  return Padding(
    padding: const EdgeInsets.symmetric(vertical: 4),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SizedBox(
          width: 130,
          child: Text(label,
              style: const TextStyle(color: Colors.grey, fontSize: 13)),
        ),
        Expanded(
          child: Text(
            value,
            style: const TextStyle(
                fontFamily: 'monospace', fontWeight: FontWeight.w600),
          ),
        ),
        if (canCopy && context != null)
          IconButton(
            icon: const Icon(Icons.copy, size: 18),
            tooltip: 'Kopyala',
            onPressed: () => copyToClipboard(context, value, label),
          ),
      ],
    ),
  );
}

/// MAC adresiyle elle cihaz ekleme penceresi.
void showAddDeviceDialog(BuildContext context, AppState state) {
  final macController = TextEditingController();
  final ipController = TextEditingController();
  final nameController = TextEditingController();
  String? macError;

  showDialog<void>(
    context: context,
    builder: (context) {
      return StatefulBuilder(
        builder: (context, setDialogState) {
          return AlertDialog(
            title: const Text('Cihazı takip listesine ekle'),
            content: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  TextField(
                    controller: macController,
                    autofocus: true,
                    textCapitalization: TextCapitalization.characters,
                    decoration: InputDecoration(
                      labelText: 'MAC adresi *',
                      hintText: 'AA:BB:CC:DD:EE:FF',
                      border: const OutlineInputBorder(),
                      errorText: macError,
                    ),
                    onChanged: (_) {
                      if (macError != null) {
                        setDialogState(() => macError = null);
                      }
                    },
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: ipController,
                    keyboardType: TextInputType.number,
                    decoration: const InputDecoration(
                      labelText: 'IP adresi (isteğe bağlı)',
                      hintText: '192.168.1.50',
                      border: OutlineInputBorder(),
                    ),
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: nameController,
                    decoration: const InputDecoration(
                      labelText: 'Cihaz adı (isteğe bağlı)',
                      hintText: 'örn. Güvenlik kamerası',
                      border: OutlineInputBorder(),
                    ),
                  ),
                  const SizedBox(height: 12),
                  if (macController.text.isNotEmpty &&
                      normalizeMac(macController.text) != null)
                    Align(
                      alignment: Alignment.centerLeft,
                      child: Text(
                        'Üretici: ${vendorForMac(macController.text) ?? 'Bilinmeyen'}',
                        style: const TextStyle(color: Colors.grey),
                      ),
                    ),
                ],
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.of(context).pop(),
                child: const Text('Vazgeç'),
              ),
              FilledButton(
                onPressed: () {
                  final mac = normalizeMac(macController.text);
                  if (mac == null) {
                    setDialogState(() => macError = 'Geçerli bir MAC adresi girin');
                    return;
                  }
                  final ip = ipController.text.trim();
                  if (ip.isNotEmpty && !isValidIpv4(ip)) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(
                          content: Text('IP adresi geçersiz görünüyor')),
                    );
                    return;
                  }
                  final added = state.addManualDevice(
                      macController.text, ip, nameController.text);
                  Navigator.of(context).pop();
                  if (added != null) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(
                          content:
                              Text('Takip listesine eklendi: ${added.displayName}')),
                    );
                  }
                },
                child: const Text('Ekle'),
              ),
            ],
          );
        },
      );
    },
  );
}
