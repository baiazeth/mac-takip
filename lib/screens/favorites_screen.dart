import 'package:flutter/material.dart';

import '../app_state.dart';
import '../date_tr.dart';
import '../models.dart';
import '../widgets.dart';
import 'match_detail_screen.dart';

/// "Takip" sekmesi: favori takımlar, yaklaşan maçları ve uyarı geçmişi.
class FavoritesScreen extends StatefulWidget {
  final AppState state;

  const FavoritesScreen({super.key, required this.state});

  @override
  State<FavoritesScreen> createState() => _FavoritesScreenState();
}

class _FavoritesScreenState extends State<FavoritesScreen> {
  AppState get state => widget.state;

  @override
  void initState() {
    super.initState();
    if (state.favorites.isNotEmpty) {
      state.refreshUpcomingFavorites();
    }
  }

  IconData _iconForKind(String kind) {
    switch (kind) {
      case 'goal':
        return Icons.sports_soccer;
      case 'kickoff':
        return Icons.play_arrow;
      case 'fulltime':
        return Icons.flag;
      default:
        return Icons.notifications;
    }
  }

  Color _colorForKind(BuildContext context, String kind) {
    switch (kind) {
      case 'goal':
        return Colors.green;
      case 'kickoff':
        return Theme.of(context).colorScheme.primary;
      case 'fulltime':
        return Colors.grey;
      default:
        return Theme.of(context).colorScheme.primary;
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return RefreshIndicator(
      onRefresh: () async {
        await state.refreshUpcomingFavorites();
        await state.refreshMatches(silent: true);
      },
      child: ListView(
        padding: const EdgeInsets.only(bottom: 32),
        children: [
          const Padding(
            padding: EdgeInsets.fromLTRB(16, 12, 16, 4),
            child: Text(
              'Takip ettiğim takımlar',
              style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
            ),
          ),
          if (state.favorites.isEmpty)
            emptyState(
              Icons.star_border,
              'Henüz takım takip etmiyorsun',
              'Maç kartlarındaki veya puan durumundaki yıldıza dokunarak takımını takip et. Gol ve maç başı/bitiş uyarıları burada toplanır.',
            )
          else ...[
            ...state.favorites.map(
              (fav) => Card(
                margin: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
                child: ListTile(
                  leading: TeamLogo(
                    url: fav.logoUrl,
                    abbreviation: fav.abbreviation,
                    size: 36,
                  ),
                  title: Text(fav.name,
                      style: const TextStyle(fontWeight: FontWeight.bold)),
                  subtitle: Text(fav.leagueName),
                  trailing: IconButton(
                    tooltip: 'Takibi bırak',
                    icon: const Icon(Icons.star, color: Colors.amber),
                    onPressed: () => state.removeFavorite(fav.id),
                  ),
                ),
              ),
            ),

            const Padding(
              padding: EdgeInsets.fromLTRB(16, 20, 16, 4),
              child: Text(
                'Yaklaşan maçlar (7 gün)',
                style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
              ),
            ),
            if (state.isLoadingUpcomingFavorites)
              const Padding(
                padding: EdgeInsets.all(24),
                child: Center(child: CircularProgressIndicator()),
              )
            else if (state.upcomingFavoriteMatches.isEmpty)
              const Padding(
                padding: EdgeInsets.all(16),
                child: Text(
                  'Önümüzdeki 7 günde takip ettiğin takımların maçı yok.',
                  style: TextStyle(color: Colors.grey),
                ),
              )
            else
              ...state.upcomingFavoriteMatches.map(
                (m) => MatchCard(
                  match: m,
                  state: state,
                  showLeague: true,
                  onTap: () {
                    Navigator.of(context).push(
                      MaterialPageRoute(
                        builder: (_) =>
                            MatchDetailScreen(state: state, match: m),
                      ),
                    );
                  },
                ),
              ),
          ],

          Padding(
            padding: const EdgeInsets.fromLTRB(16, 24, 16, 4),
            child: Row(
              children: [
                const Expanded(
                  child: Text(
                    'Uyarı geçmişi',
                    style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                  ),
                ),
                if (state.alertHistory.isNotEmpty)
                  TextButton.icon(
                    icon: const Icon(Icons.delete_sweep, size: 18),
                    label: const Text('Temizle'),
                    onPressed: () async {
                      final confirmed = await showConfirmDialog(
                        context,
                        title: 'Geçmiş temizlensin mi?',
                        message: 'Tüm uyarı geçmişi silinecek.',
                        confirmText: 'Temizle',
                      );
                      if (confirmed) state.clearAlertHistory();
                    },
                  ),
              ],
            ),
          ),
          if (state.alertHistory.isEmpty)
            const Padding(
              padding: EdgeInsets.all(16),
              child: Text(
                'Henüz uyarı yok. Gol ve maç başlangıç/bitiş uyarıları burada listelenecek.',
                style: TextStyle(color: Colors.grey),
              ),
            )
          else
            ...state.alertHistory.map(
              (alert) => ListTile(
                leading: CircleAvatar(
                  backgroundColor:
                      _colorForKind(context, alert.kind).withOpacity(0.15),
                  child: Icon(
                    _iconForKind(alert.kind),
                    color: _colorForKind(context, alert.kind),
                    size: 20,
                  ),
                ),
                title: Text(alert.title,
                    style: const TextStyle(fontWeight: FontWeight.bold)),
                subtitle: Text(alert.message),
                trailing: Text(
                  '${formatTime(alert.time)}\n${formatShortDate(alert.time)}',
                  textAlign: TextAlign.right,
                  style: TextStyle(
                      fontSize: 11,
                      color: theme.colorScheme.onSurfaceVariant),
                ),
              ),
            ),
        ],
      ),
    );
  }
}
