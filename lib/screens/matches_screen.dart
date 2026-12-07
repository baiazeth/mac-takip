import 'package:flutter/material.dart';

import '../app_state.dart';
import '../date_tr.dart';
import '../models.dart';
import '../widgets.dart';
import 'match_detail_screen.dart';

/// "Maçlar" sekmesi: tarihe göre canlı ve günlük maçlar.
class MatchesScreen extends StatelessWidget {
  final AppState state;

  const MatchesScreen({super.key, required this.state});

  void _openDetail(BuildContext context, MatchEvent match) {
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => MatchDetailScreen(state: state, match: match),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final grouped = state.groupedMatches;

    return RefreshIndicator(
      onRefresh: () => state.refreshMatches(),
      child: ListView(
        padding: const EdgeInsets.only(bottom: 24),
        children: [
          // Tarih seçici
          Padding(
            padding: const EdgeInsets.fromLTRB(8, 8, 8, 0),
            child: Row(
              children: [
                IconButton(
                  tooltip: 'Önceki gün',
                  icon: const Icon(Icons.chevron_left),
                  onPressed: () => state.setSelectedDate(
                      state.selectedDate.subtract(const Duration(days: 1))),
                ),
                Expanded(
                  child: Column(
                    children: [
                      Text(
                        state.isSelectedToday
                            ? 'Bugün'
                            : formatFullDate(state.selectedDate),
                        style: const TextStyle(
                            fontSize: 17, fontWeight: FontWeight.bold),
                        textAlign: TextAlign.center,
                      ),
                      Text(
                        state.isSelectedToday
                            ? formatFullDate(state.selectedDate)
                            : formatShortDate(state.selectedDate),
                        style: TextStyle(
                            fontSize: 12,
                            color: theme.colorScheme.onSurfaceVariant),
                      ),
                    ],
                  ),
                ),
                if (!state.isSelectedToday)
                  TextButton(
                    onPressed: () =>
                        state.setSelectedDate(DateTime.now()),
                    child: const Text('Bugün'),
                  ),
                IconButton(
                  tooltip: 'Sonraki gün',
                  icon: const Icon(Icons.chevron_right),
                  onPressed: () => state.setSelectedDate(
                      state.selectedDate.add(const Duration(days: 1))),
                ),
              ],
            ),
          ),

          // Canlı bilgisi / son yenileme
          if (state.isSelectedToday)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Row(
                children: [
                  if (state.liveCount > 0) ...[
                    Container(
                      width: 8,
                      height: 8,
                      decoration: const BoxDecoration(
                        color: Colors.red,
                        shape: BoxShape.circle,
                      ),
                    ),
                    const SizedBox(width: 6),
                    Text(
                      '${state.liveCount} canlı maç',
                      style: const TextStyle(
                          color: Colors.red, fontWeight: FontWeight.bold),
                    ),
                    const SizedBox(width: 12),
                  ],
                  if (state.lastRefreshAt != null)
                    Text(
                      'Son yenileme: ${formatTime(state.lastRefreshAt!)}',
                      style: TextStyle(
                          fontSize: 12,
                          color: theme.colorScheme.onSurfaceVariant),
                    ),
                  const Spacer(),
                  TextButton.icon(
                    onPressed: state.isLoadingMatches
                        ? null
                        : () => state.refreshMatches(),
                    icon: const Icon(Icons.refresh, size: 16),
                    label: const Text('Yenile'),
                  ),
                ],
              ),
            ),

          // Lig filtre çipleri
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
            child: Row(
              children: [
                _leagueChip(context, 'all', 'Tümü'),
                for (final league in kLeagues)
                  _leagueChip(context, league.code,
                      '${league.name} (${league.country})'),
              ],
            ),
          ),

          if (state.isLoadingMatches && state.matches.isEmpty)
            const Padding(
              padding: EdgeInsets.only(top: 80),
              child: Center(child: CircularProgressIndicator()),
            )
          else if (state.matchesError != null && state.matches.isEmpty)
            Padding(
              padding: const EdgeInsets.all(24),
              child: Column(
                children: [
                  const Icon(Icons.cloud_off, size: 56, color: Colors.grey),
                  const SizedBox(height: 12),
                  Text(state.matchesError!,
                      textAlign: TextAlign.center,
                      style: const TextStyle(color: Colors.grey)),
                  const SizedBox(height: 16),
                  FilledButton.icon(
                    onPressed: () => state.refreshMatches(),
                    icon: const Icon(Icons.refresh),
                    label: const Text('Tekrar dene'),
                  ),
                ],
              ),
            )
          else if (grouped.isEmpty)
            emptyState(
              Icons.sports_soccer,
              'Bu tarihte maç bulunamadı',
              state.leagueFilter == 'all'
                  ? 'Farklı bir gün seçmeyi dene ya da yarının maçlarına göz at.'
                  : 'Seçili ligde bu tarihte maç yok. Farklı bir lig veya gün dene.',
            )
          else
            ...grouped.entries.expand((entry) {
              final leagueMatches = entry.value;
              final liveInLeague =
                  leagueMatches.where((m) => m.isLive).length;
              return [
                LeagueSectionHeader(
                  league: entry.key,
                  matchCount: leagueMatches.length,
                  liveCount: liveInLeague,
                ),
                ...leagueMatches.map(
                  (m) => MatchCard(
                    match: m,
                    state: state,
                    onTap: () => _openDetail(context, m),
                  ),
                ),
              ];
            }),
        ],
      ),
    );
  }

  Widget _leagueChip(BuildContext context, String code, String label) {
    final selected = state.leagueFilter == code;
    int? count;
    if (code == 'all') {
      count = state.matches.length;
    } else {
      count = state.matches.where((m) => m.league.code == code).length;
    }
    return Padding(
      padding: const EdgeInsets.only(right: 8),
      child: FilterChip(
        label: Text(count > 0 ? '$label ($count)' : label),
        selected: selected,
        onSelected: (_) => state.setLeagueFilter(code),
      ),
    );
  }
}
