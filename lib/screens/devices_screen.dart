import 'package:flutter/material.dart';

import '../app_state.dart';
import '../widgets.dart';

/// "Cihazlarım" sekmesi: takip listesi, güvenilenler ve diğer kayıtlar.
class DevicesScreen extends StatelessWidget {
  final AppState state;

  const DevicesScreen({super.key, required this.state});

  @override
  Widget build(BuildContext context) {
    final tracked = state.trackedDevices;
    final trusted =
        state.trustedDevices.where((d) => !d.tracked && !d.manual).toList();
    final others = state.devices
        .where((d) => !d.tracked && !d.manual && !d.trusted)
        .toList();

    return Scaffold(
      body: state.devices.isEmpty
          ? emptyState(
              Icons.devices_other,
              'Kayıtlı cihaz yok',
              'Önce Tarama sekmesinden ağını tara ya da sağ alttaki + düğmesiyle MAC adresi girerek cihaz ekle.',
            )
          : ListView(
              padding: const EdgeInsets.only(top: 12, bottom: 96),
              children: [
                if (tracked.isNotEmpty) ...[
                  _sectionHeader(context, 'Takip listesi', tracked.length),
                  ...tracked.map((d) => DeviceTile(device: d, state: state)),
                ],
                if (trusted.isNotEmpty) ...[
                  _sectionHeader(context, 'Güvenilen cihazlar', trusted.length),
                  ...trusted.map((d) => DeviceTile(device: d, state: state)),
                ],
                if (others.isNotEmpty) ...[
                  _sectionHeader(context, 'Diğer kayıtlı cihazlar', others.length),
                  ...others.map((d) => DeviceTile(device: d, state: state)),
                ],
                const Padding(
                  padding: EdgeInsets.all(16),
                  child: Text(
                    'İpucu: Bir cihaza dokunarak ad verebilir, güvenilir işaretleyebilir veya takip listesine alabilirsin. '
                    'Takip listesine aldığın cihaz, bir daha ağda görülmezse çevrimdışı olarak işaretlenir.',
                    style: TextStyle(color: Colors.grey, fontSize: 13),
                  ),
                ),
              ],
            ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => showAddDeviceDialog(context, state),
        icon: const Icon(Icons.add),
        label: const Text('MAC ile ekle'),
      ),
    );
  }

  Widget _sectionHeader(BuildContext context, String title, int count) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
      child: Row(
        children: [
          Text(
            title,
            style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
          ),
          const SizedBox(width: 8),
          Chip(
            label: Text('$count'),
            visualDensity: VisualDensity.compact,
          ),
        ],
      ),
    );
  }
}
