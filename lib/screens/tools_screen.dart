import 'package:flutter/material.dart';

import '../app_state.dart';
import '../widgets.dart';

/// "Ayarlar" sekmesi: uyarı tercihleri, yenileme aralığı ve hakkında.
class ToolsScreen extends StatelessWidget {
  final AppState state;

  const ToolsScreen({super.key, required this.state});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final settings = state.settings;

    return ListView(
      padding: const EdgeInsets.all(12),
      children: [
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Icon(Icons.notifications_active,
                        color: theme.colorScheme.primary),
                    const SizedBox(width: 8),
                    const Text(
                      'Uyarılar',
                      style: TextStyle(
                          fontSize: 17, fontWeight: FontWeight.bold),
                    ),
                  ],
                ),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Gol uyarıları'),
                  subtitle: const Text(
                      'Canlı maçta gol olduğunda bildirim gönder'),
                  value: settings.goalAlerts,
                  onChanged: (value) =>
                      state.updateSettings(settings.copyWith(goalAlerts: value)),
                ),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Sadece favori takımlarım'),
                  subtitle: const Text(
                      'Gol uyarılarını yalnızca takip ettiğin takımların maçlarında göster'),
                  value: settings.favoriteOnly,
                  onChanged: (value) =>
                      state.updateSettings(settings.copyWith(favoriteOnly: value)),
                ),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Maç başı / bitiş uyarıları'),
                  subtitle: const Text(
                      'Favori takımının maçı başlayınca ve bitince haber ver'),
                  value: settings.kickoffAlerts,
                  onChanged: (value) => state
                      .updateSettings(settings.copyWith(kickoffAlerts: value)),
                ),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Sistem bildirimleri'),
                  subtitle: const Text(
                      'Telefonun bildirim alanında da göster (izin gerekebilir)'),
                  value: settings.notificationsEnabled,
                  onChanged: (value) => state.updateSettings(
                      settings.copyWith(notificationsEnabled: value)),
                ),
                const Divider(),
                const Text(
                  'Canlı skor yenileme aralığı',
                  style: TextStyle(fontWeight: FontWeight.w600),
                ),
                const SizedBox(height: 4),
                const Text(
                  'Uygulama açıkken skorlar bu aralıkla yenilenir ve goller algılanır.',
                  style: TextStyle(color: Colors.grey, fontSize: 12),
                ),
                const SizedBox(height: 10),
                SegmentedButton<int>(
                  segments: const [
                    ButtonSegment(value: 30, label: Text('30 sn')),
                    ButtonSegment(value: 60, label: Text('1 dk')),
                    ButtonSegment(value: 120, label: Text('2 dk')),
                    ButtonSegment(value: 300, label: Text('5 dk')),
                  ],
                  selected: {settings.refreshSeconds},
                  onSelectionChanged: (selection) {
                    state.updateSettings(
                        settings.copyWith(refreshSeconds: selection.first));
                  },
                ),
              ],
            ),
          ),
        ),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    Icon(Icons.tune, color: theme.colorScheme.primary),
                    const SizedBox(width: 8),
                    const Text(
                      'Veri',
                      style: TextStyle(
                          fontSize: 17, fontWeight: FontWeight.bold),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                OutlinedButton.icon(
                  icon: const Icon(Icons.refresh),
                  label: const Text('Maçları şimdi yenile'),
                  onPressed: () => state.refreshMatches(),
                ),
                const SizedBox(height: 8),
                OutlinedButton.icon(
                  icon: const Icon(Icons.delete_sweep),
                  label: const Text('Önbelleği temizle'),
                  onPressed: () {
                    state.clearCaches();
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(
                          content: Text('Önbellek temizlendi')),
                    );
                  },
                ),
                const SizedBox(height: 8),
                TextButton.icon(
                  icon: const Icon(Icons.delete_outline, color: Colors.red),
                  label: const Text('Uyarı geçmişini sil',
                      style: TextStyle(color: Colors.red)),
                  onPressed: () async {
                    final confirmed = await showConfirmDialog(
                      context,
                      title: 'Uyarı geçmişi silinsin mi?',
                      message: 'Tüm gol ve maç uyarıları geçmişten silinecek.',
                      confirmText: 'Sil',
                    );
                    if (confirmed) state.clearAlertHistory();
                  },
                ),
              ],
            ),
          ),
        ),
        const Card(
          child: Padding(
            padding: EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Maç Takip v2.0.0',
                  style: TextStyle(fontSize: 17, fontWeight: FontWeight.bold),
                ),
                SizedBox(height: 8),
                Text(
                  'Süper Lig, Premier Lig, La Liga, Serie A, Bundesliga, Ligue 1, '
                  'Şampiyonlar Ligi, Avrupa Ligi ve Konferans Ligi\'nden canlı skorlar, '
                  'puan durumu, fikstür ve sonuçlar.\n\n'
                  '• Skorlar ESPN\'in herkese açık verisinden anlık çekilir.\n'
                  '• Gol uyarıları, uygulama açıkken yapılan periyodik yenilemelerle algılanır; '
                  'uygulama kapalıyken arka planda tarama yapılmaz.\n'
                  '• Favori takımlarının ve ayarların yalnızca telefonunda saklanır.',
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
}
