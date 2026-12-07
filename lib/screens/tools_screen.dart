import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../app_state.dart';
import '../mac_utils.dart';
import '../models.dart';
import '../oui.dart';
import '../widgets.dart';

/// "Araçlar" sekmesi: MAC sorgulama, bağlantı bilgisi ve ayarlar.
class ToolsScreen extends StatefulWidget {
  final AppState state;

  const ToolsScreen({super.key, required this.state});

  @override
  State<ToolsScreen> createState() => _ToolsScreenState();
}

class _ToolsScreenState extends State<ToolsScreen> {
  final TextEditingController _macController = TextEditingController();
  String? _resultMac;
  String? _errorText;

  AppState get state => widget.state;

  @override
  void dispose() {
    _macController.dispose();
    super.dispose();
  }

  void _lookup() {
    final normalized = normalizeMac(_macController.text);
    setState(() {
      if (normalized == null) {
        _resultMac = null;
        _errorText = 'Geçerli bir MAC adresi girin (örn. AA:BB:CC:DD:EE:FF)';
      } else {
        _resultMac = normalized;
        _errorText = null;
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final wifi = state.wifi;
    final resultDevice =
        _resultMac != null ? state.deviceByMac(_resultMac!) : null;
    final resultAlreadyTracked = resultDevice != null &&
        (resultDevice.tracked || resultDevice.manual);
    final classification =
        _resultMac != null ? classifyMac(_resultMac!) : null;

    return ListView(
      padding: const EdgeInsets.all(12),
      children: [
        // ------------------------------------------------ MAC sorgulama
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Icon(Icons.search, color: theme.colorScheme.primary),
                    const SizedBox(width: 8),
                    const Text(
                      'MAC adresi sorgula',
                      style:
                          TextStyle(fontSize: 17, fontWeight: FontWeight.bold),
                    ),
                  ],
                ),
                const SizedBox(height: 4),
                const Text(
                  'Bir MAC adresinin üreticisini ve türünü öğren. Ayraçsız da yazabilirsin: AABBCCDDEEFF',
                  style: TextStyle(color: Colors.grey, fontSize: 13),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: _macController,
                  textCapitalization: TextCapitalization.characters,
                  decoration: InputDecoration(
                    labelText: 'MAC adresi',
                    hintText: 'AA:BB:CC:DD:EE:FF',
                    border: const OutlineInputBorder(),
                    errorText: _errorText,
                    prefixIcon: const Icon(Icons.tag),
                  ),
                  onSubmitted: (_) => _lookup(),
                ),
                const SizedBox(height: 12),
                SizedBox(
                  width: double.infinity,
                  child: FilledButton.icon(
                    onPressed: _lookup,
                    icon: const Icon(Icons.search),
                    label: const Text('Sorgula'),
                  ),
                ),
                if (_resultMac != null && classification != null) ...[
                  const SizedBox(height: 16),
                  const Divider(),
                  const SizedBox(height: 8),
                  _resultRow('MAC adresi', _resultMac!),
                  _resultRow('OUI (üretici kodu)', ouiOf(_resultMac!)),
                  _resultRow('Üretici',
                      vendorForMac(_resultMac!) ?? 'Bilinmiyor (rastgele MAC olabilir)'),
                  _resultRow('Tür', classification.labels.join(' • ')),
                  if (classification.isLocallyAdministered)
                    const Padding(
                      padding: EdgeInsets.only(top: 4),
                      child: Text(
                        'Yerel yönetilen MAC: Telefonlar ve işletim sistemleri gizlilik için sık sık rastgele MAC üretir. Üretici bu yüzden bulunamayabilir.',
                        style: TextStyle(color: Colors.grey, fontSize: 12),
                      ),
                    ),
                  const SizedBox(height: 8),
                  _resultRow(
                    'Kayıt durumu',
                    resultDevice == null
                        ? 'Bu MAC cihaz kayıtlarında yok'
                        : 'Kayıtlı: ${resultDevice.displayName} (${resultDevice.online ? 'çevrimiçi' : 'çevrimdışı'})',
                  ),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      Expanded(
                        child: OutlinedButton.icon(
                          icon: const Icon(Icons.copy),
                          label: const Text('MAC kopyala'),
                          onPressed: () =>
                              copyToClipboard(context, _resultMac!, 'MAC'),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: FilledButton.icon(
                          icon: const Icon(Icons.radar),
                          label: const Text('Takip et'),
                          onPressed: resultAlreadyTracked
                              ? null
                              : () {
                                  final added = state.addManualDevice(
                                      _resultMac!, '', '');
                                  if (added != null) {
                                    ScaffoldMessenger.of(context).showSnackBar(
                                      SnackBar(
                                          content: Text(
                                              'Takip listesine eklendi: ${added.displayName}')),
                                    );
                                  }
                                },
                        ),
                      ),
                    ],
                  ),
                ],
              ],
            ),
          ),
        ),

        // ------------------------------------------------ Bağlantı bilgisi
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Icon(Icons.wifi, color: theme.colorScheme.primary),
                    const SizedBox(width: 8),
                    const Text(
                      'Bağlantı bilgim',
                      style:
                          TextStyle(fontSize: 17, fontWeight: FontWeight.bold),
                    ),
                    const Spacer(),
                    IconButton(
                      tooltip: 'Yenile',
                      icon: const Icon(Icons.refresh),
                      onPressed: () => state.refreshWifi(),
                    ),
                  ],
                ),
                _resultRow('Wi-Fi (SSID)', wifi.ssid.isEmpty ? '—' : wifi.ssid),
                _resultRow('IP adresim', wifi.ip.isEmpty ? '—' : wifi.ip),
                _resultRow('MAC adresim',
                    wifi.mac.isEmpty ? '—' : (wifi.macIsPlaceholder ? '${wifi.mac} (gizli)' : wifi.mac)),
                _resultRow('Ağ geçidi', wifi.gateway.isEmpty ? '—' : wifi.gateway),
                _resultRow('Alt ağ maskesi',
                    wifi.netmask.isEmpty ? '—' : '${wifi.netmask} (/${wifi.prefixLength})'),
                _resultRow('DNS', wifi.dns.isEmpty ? '—' : wifi.dns),
                const SizedBox(height: 8),
                OutlinedButton.icon(
                  icon: const Icon(Icons.settings_ethernet),
                  label: const Text('Wi-Fi ayarlarını aç'),
                  onPressed: () => state.bridge.openWifiSettings(),
                ),
              ],
            ),
          ),
        ),

        // ------------------------------------------------ Ayarlar
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Icon(Icons.tune, color: theme.colorScheme.primary),
                    const SizedBox(width: 8),
                    const Text(
                      'Ayarlar',
                      style:
                          TextStyle(fontSize: 17, fontWeight: FontWeight.bold),
                    ),
                  ],
                ),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Bilinmeyen cihaz uyarısı'),
                  subtitle: const Text(
                      'Daha önce görülmemiş bir cihaz ağa bağlandığında geçmişe ve bildirime eklenir'),
                  value: state.settings.alertUnknown,
                  onChanged: (value) {
                    final updated = AppSettings(
                      alertUnknown: value,
                      notificationsEnabled: state.settings.notificationsEnabled,
                      refreshOnOpen: state.settings.refreshOnOpen,
                    );
                    state.updateSettings(updated);
                  },
                ),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Sistem bildirimleri'),
                  subtitle: const Text(
                      'Telefonun bildirim alanında da uyarı göster (izin gerekebilir)'),
                  value: state.settings.notificationsEnabled,
                  onChanged: (value) {
                    final updated = AppSettings(
                      alertUnknown: state.settings.alertUnknown,
                      notificationsEnabled: value,
                      refreshOnOpen: state.settings.refreshOnOpen,
                    );
                    state.updateSettings(updated);
                  },
                ),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Açılışta Wi-Fi bilgisini yenile'),
                  value: state.settings.refreshOnOpen,
                  onChanged: (value) {
                    final updated = AppSettings(
                      alertUnknown: state.settings.alertUnknown,
                      notificationsEnabled: state.settings.notificationsEnabled,
                      refreshOnOpen: value,
                    );
                    state.updateSettings(updated);
                  },
                ),
                const SizedBox(height: 8),
                SizedBox(
                  width: double.infinity,
                  child: OutlinedButton.icon(
                    icon: const Icon(Icons.copy_all),
                    label: const Text('Tarama sonuçlarını kopyala'),
                    onPressed: () async {
                      await Clipboard.setData(
                          ClipboardData(text: state.exportText()));
                      if (!context.mounted) return;
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(
                            content: Text('Tarama sonuçları panoya kopyalandı')),
                      );
                    },
                  ),
                ),
                const SizedBox(height: 8),
                SizedBox(
                  width: double.infinity,
                  child: TextButton.icon(
                    icon: const Icon(Icons.delete_outline, color: Colors.red),
                    label: const Text('Tüm verileri sil',
                        style: TextStyle(color: Colors.red)),
                    onPressed: () async {
                      final confirmed = await showConfirmDialog(
                        context,
                        title: 'Tüm veriler silinsin mi?',
                        message:
                            'Cihaz kayıtları ve olay geçmişi silinecek. Bu işlem geri alınamaz.',
                        confirmText: 'Sil',
                      );
                      if (confirmed) state.clearAllData();
                    },
                  ),
                ),
              ],
            ),
          ),
        ),

        // ------------------------------------------------ Hakkında
        const Card(
          child: Padding(
            padding: EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'MAC Takip v1.0.0',
                  style: TextStyle(fontSize: 17, fontWeight: FontWeight.bold),
                ),
                SizedBox(height: 8),
                Text(
                  'Bu uygulama, bağlı olduğun Wi-Fi ağındaki cihazları IP/MAC adresleriyle tarar, '
                  'cihazları geçmişiyle birlikte kaydeder ve yeni bir cihaz bağlandığında haber verir.\n\n'
                  'Notlar:\n'
                  '• Android güvenlik nedeniyle kendi MAC adresini gizleyebilir; diğer cihazların MAC adresleri ağ geçidinin ARP tablosundan okunur.\n'
                  '• Telefonlar gizlilik için rastgele MAC kullanabildiğinden aynı telefon zaman zaman yeni cihaz gibi görünebilir. Güvenilir işaretlediğin cihazlar tekrar uyarı vermez.\n'
                  '• Veriler yalnızca telefonunda saklanır, internete gönderilmez.',
                  style: TextStyle(color: Colors.grey, fontSize: 13),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 24),
      ],
    );
  }

  Widget _resultRow(String label, String value) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 3),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 140,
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
        ],
      ),
    );
  }
}
