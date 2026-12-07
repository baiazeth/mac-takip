import 'package:flutter/material.dart';

import '../app_state.dart';
import '../mac_utils.dart';
import '../widgets.dart';

/// "Geçmiş" sekmesi: cihazların bağlanma/ayrılma ve uyarı olayları.
class HistoryScreen extends StatelessWidget {
  final AppState state;

  const HistoryScreen({super.key, required this.state});

  IconData _iconForKind(String kind) {
    switch (kind) {
      case 'unknown':
        return Icons.warning_amber;
      case 'appeared':
        return Icons.wifi;
      case 'disappeared':
        return Icons.wifi_off;
      case 'manual':
        return Icons.add_circle_outline;
      case 'trusted':
        return Icons.verified;
      case 'removed':
        return Icons.delete_outline;
      case 'scan':
        return Icons.radar;
      default:
        return Icons.info_outline;
    }
  }

  Color _colorForKind(BuildContext context, String kind) {
    switch (kind) {
      case 'unknown':
        return Theme.of(context).colorScheme.error;
      case 'appeared':
        return Colors.green;
      case 'disappeared':
        return Colors.grey;
      case 'trusted':
        return Colors.green;
      default:
        return Theme.of(context).colorScheme.primary;
    }
  }

  @override
  Widget build(BuildContext context) {
    final events = state.events;

    return Scaffold(
      body: events.isEmpty
          ? emptyState(
              Icons.history,
              'Geçmiş boş',
              'Taramalarda cihazların ağa bağlanma ve ayrılma olayları burada listelenir.',
            )
          : ListView.builder(
              padding: const EdgeInsets.only(top: 12, bottom: 24),
              itemCount: events.length,
              itemBuilder: (context, index) {
                final event = events[index];
                return ListTile(
                  leading: CircleAvatar(
                    backgroundColor:
                        _colorForKind(context, event.kind).withOpacity(0.15),
                    child: Icon(
                      _iconForKind(event.kind),
                      color: _colorForKind(context, event.kind),
                      size: 20,
                    ),
                  ),
                  title: Text(event.message),
                  subtitle: Text(
                    [
                      formatDateTime(event.time),
                      relativeTimeTr(event.time, DateTime.now()),
                      if (event.mac.isNotEmpty) event.mac,
                    ].join(' • '),
                    style: const TextStyle(fontFamily: 'monospace', fontSize: 12),
                  ),
                );
              },
            ),
      floatingActionButton: events.isEmpty
          ? null
          : FloatingActionButton.extended(
              onPressed: () async {
                final confirmed = await showConfirmDialog(
                  context,
                  title: 'Geçmiş temizlensin mi?',
                  message: 'Tüm olay geçmişi silinecek. Cihaz kayıtların korunur.',
                  confirmText: 'Temizle',
                );
                if (confirmed) state.clearHistory();
              },
              icon: const Icon(Icons.delete_sweep),
              label: const Text('Geçmişi temizle'),
            ),
    );
  }
}
