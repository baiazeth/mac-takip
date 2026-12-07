import 'package:flutter/material.dart';

import '../app_state.dart';
import '../mac_utils.dart';
import '../models.dart';
import '../widgets.dart';

class ScanScreen extends StatefulWidget {
  final AppState state;

  const ScanScreen({super.key, required this.state});

  @override
  State<ScanScreen> createState() => _ScanScreenState();
}

class _ScanScreenState extends State<ScanScreen> {
  String _filter = 'all'; // all, online, unknown, trusted

  AppState get state => widget.state;

  List<DeviceRecord> get _filtered {
    final all = state.devices;
    switch (_filter) {
      case 'online':
        return all.where((d) => d.online).toList();
      case 'unknown':
        return all.where((d) => d.isUnknown).toList();
      case 'trusted':
        return all.where((d) => d.trusted).toList();
      default:
        return all;
    }
  }

  @override
  Widget build(BuildContext context) {
    final wifi = state.wifi;
    final theme = Theme.of(context);

    return RefreshIndicator(
      onRefresh: () async {
        await state.refreshWifi();
        await state.runScan();
      },
      child: ListView(
        padding: const EdgeInsets.only(bottom: 24),
        children: [
          // Wi-Fi bilgi kartı
          Card(
            margin: const EdgeInsets.all(12),
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Icon(
                        wifi.isConnected
                            ? Icons.wifi
                            : Icons.wifi_off,
                        color: wifi.isConnected
                            ? theme.colorScheme.primary
                            : Colors.grey,
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          wifi.ssid.isNotEmpty
                              ? wifi.ssid
                              : (wifi.isConnected
                                  ? 'Wi-Fi bağlı'
                                  : 'Wi-Fi bağlı değil'),
                          style: const TextStyle(
                              fontSize: 18, fontWeight: FontWeight.bold),
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                      IconButton(
                        tooltip: 'Wi-Fi bilgisini yenile',
                        icon: const Icon(Icons.refresh),
                        onPressed: state.isScanning
                            ? null
                            : () => state.refreshWifi(),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  _infoRow('IP adresin', wifi.ip),
                  _infoRow('MAC adresin',
                      wifi.macIsPlaceholder ? 'Gizli (Android)' : wifi.mac,
                      copyable: wifi.mac.isNotEmpty && !wifi.macIsPlaceholder),
                  _infoRow('Ağ geçidi', wifi.gateway),
                  _infoRow('Alt ağ', wifi.subnetText),
                  if (wifi.dns.isNotEmpty) _infoRow('DNS', wifi.dns),
                  if (!wifi.isConnected)
                    Padding(
                      padding: const EdgeInsets.only(top: 8),
                      child: Text(
                        'Tarama için bir Wi-Fi ağına bağlı olmalısın. Mobil veriyle tarama yapılamaz.',
                        style: TextStyle(color: theme.colorScheme.error),
                      ),
                    )
                  else if (wifi.macIsPlaceholder)
                    const Padding(
                      padding: EdgeInsets.only(top: 8),
                      child: Text(
                        'Not: Android, güvenlik nedeniyle kendi MAC adresini gizliyor olabilir (02:00:00:00:00:00). Diğer cihazlar yine taranır.',
                        style: TextStyle(color: Colors.grey, fontSize: 12),
                      ),
                    ),
                ],
              ),
            ),
          ),

          // İstatistikler
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12),
            child: Row(
              children: [
                _statCard('Çevrimiçi', '${state.onlineCount}', Icons.circle,
                    Colors.green),
                _statCard('Bilinmeyen', '${state.unknownCount}', Icons.warning,
                    theme.colorScheme.error),
                _statCard('Takipte', '${state.trackedCount}', Icons.radar,
                    theme.colorScheme.primary),
                _statCard('Toplam kayıt', '${state.devices.length}', Icons.devices,
                    Colors.grey),
              ],
            ),
          ),
          const SizedBox(height: 8),

          // Tarama butonu + ilerleme
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                FilledButton.icon(
                  onPressed: state.isScanning ? null : () => state.runScan(),
                  icon: state.isScanning
                      ? const SizedBox(
                          width: 20,
                          height: 20,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : const Icon(Icons.radar),
                  label: Text(state.isScanning
                      ? 'Taranıyor...'
                      : 'Ağı tara ve cihazları bul'),
                  style: FilledButton.styleFrom(
                    padding: const EdgeInsets.symmetric(vertical: 14),
                  ),
                ),
                if (state.isScanning) ...[
                  const SizedBox(height: 10),
                  LinearProgressIndicator(value: state.scanProgress),
                  const SizedBox(height: 6),
                  Text(state.scanStatus,
                      style: const TextStyle(color: Colors.grey)),
                ] else if (state.lastScanAt != null) ...[
                  const SizedBox(height: 8),
                  Text(
                    'Son tarama: ${formatDateTime(state.lastScanAt!)} • ${state.lastScanFound} cihaz bulundu',
                    style: const TextStyle(color: Colors.grey, fontSize: 12),
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(height: 12),

          // Filtreler
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 12),
            child: Row(
              children: [
                _filterChip('all', 'Tümü'),
                _filterChip('online', 'Çevrimiçi'),
                _filterChip('unknown', 'Bilinmeyenler'),
                _filterChip('trusted', 'Güvenilenler'),
              ],
            ),
          ),
          const SizedBox(height: 8),

          // Cihaz listesi
          if (state.devices.isEmpty)
            emptyState(
              Icons.radar,
              'Henüz cihaz bulunmadı',
              'Wi-Fi ağına bağlıyken "Ağı tara" düğmesine bas. Modem, telefon, TV gibi ağdaki tüm cihazlar listelenecek.',
            )
          else if (_filtered.isEmpty)
            emptyState(
              Icons.filter_alt_off,
              'Bu filtrede cihaz yok',
              'Farklı bir filtre seçmeyi dene.',
            )
          else
            ..._filtered.map(
              (d) => DeviceTile(device: d, state: state),
            ),
        ],
      ),
    );
  }

  Widget _infoRow(String label, String value, {bool copyable = false}) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 2),
      child: Row(
        children: [
          SizedBox(
            width: 105,
            child: Text(label,
                style: const TextStyle(color: Colors.grey, fontSize: 13)),
          ),
          Expanded(
            child: Text(
              value.isEmpty ? '—' : value,
              style: const TextStyle(
                  fontFamily: 'monospace', fontWeight: FontWeight.w600),
            ),
          ),
          if (copyable && value.isNotEmpty)
            IconButton(
              icon: const Icon(Icons.copy, size: 16),
              tooltip: 'Kopyala',
              onPressed: () => copyToClipboard(context, value, label),
            ),
        ],
      ),
    );
  }

  Widget _statCard(String label, String value, IconData icon, Color color) {
    return Expanded(
      child: Card(
        margin: const EdgeInsets.symmetric(horizontal: 4),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 6),
          child: Column(
            children: [
              Icon(icon, color: color, size: 20),
              const SizedBox(height: 4),
              Text(value,
                  style: const TextStyle(
                      fontSize: 18, fontWeight: FontWeight.bold)),
              Text(label,
                  style: const TextStyle(fontSize: 11, color: Colors.grey),
                  textAlign: TextAlign.center),
            ],
          ),
        ),
      ),
    );
  }

  Widget _filterChip(String key, String label) {
    return Padding(
      padding: const EdgeInsets.only(right: 8),
      child: FilterChip(
        label: Text(label),
        selected: _filter == key,
        onSelected: (_) => setState(() => _filter = key),
      ),
    );
  }
}
