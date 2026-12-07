import 'package:flutter/material.dart';

import '../app_state.dart';
import '../date_tr.dart';
import '../models.dart';
import '../widgets.dart';
import 'match_detail_screen.dart';

/// "Ligler" sekmesi: lig listesi.
class LeaguesScreen extends StatelessWidget {
  final AppState state;

  const LeaguesScreen({super.key, required this.state});

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.only(top: 12, bottom: 24),
      children: [
        const Padding(
          padding: EdgeInsets.fromLTRB(16, 4, 16, 8),
          child: Text(
            'Bir lig seç; puan durumu, fikstür ve sonuçlar burada.',
            style: TextStyle(color: Colors.grey),
          ),
        ),
        ...kLeagues.map(
          (league) => Card(
            margin: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
            child: ListTile(
              leading: CircleAvatar(
                child: Icon(Icons.emoji_events_outlined,
                    color: Theme.of(context).colorScheme.primary),
              ),
              title: Text(league.name,
                  style: const TextStyle(fontWeight: FontWeight.bold)),
              subtitle: Text(league.country),
              trailing: const Icon(Icons.chevron_right),
              onTap: () {
                Navigator.of(context).push(
                  MaterialPageRoute(
                    builder: (_) =>
                        LeagueDetailPage(state: state, league: league),
                  ),
                );
              },
            ),
          ),
        ),
      ],
    );
  }
}

/// Lig detay sayfası: Puan Durumu / Fikstür / Sonuçlar sekmeleri.
class LeagueDetailPage extends StatefulWidget {
  final AppState state;
  final LeagueDef league;

  const LeagueDetailPage({super.key, required this.state, required this.league});

  @override
  State<LeagueDetailPage> createState() => _LeagueDetailPageState();
}

class _LeagueDetailPageState extends State<LeagueDetailPage> {
  AppState get state => widget.state;
  LeagueDef get league => widget.league;

  @override
  Widget build(BuildContext context) {
    return DefaultTabController(
      length: 3,
      child: Scaffold(
        appBar: AppBar(
          title: Text('${league.name} • ${league.country}'),
          bottom: const TabBar(
            tabs: [
              Tab(icon: Icon(Icons.leaderboard, size: 20), text: 'Puan Durumu'),
              Tab(icon: Icon(Icons.calendar_month, size: 20), text: 'Fikstür'),
              Tab(icon: Icon(Icons.sports_soccer, size: 20), text: 'Sonuçlar'),
            ],
          ),
        ),
        body: TabBarView(
          children: [
            _StandingsTab(state: state, league: league),
            _FixturesTab(
              state: state,
              league: league,
              start: stripTime(DateTime.now()),
              title: 'Önümüzdeki maçlar (7 gün)',
            ),
            _FixturesTab(
              state: state,
              league: league,
              start: stripTime(DateTime.now())
                  .subtract(const Duration(days: 6)),
              title: 'Son maçlar (7 gün)',
            ),
          ],
        ),
      ),
    );
  }
}

class _StandingsTab extends StatefulWidget {
  final AppState state;
  final LeagueDef league;

  const _StandingsTab({required this.state, required this.league});

  @override
  State<_StandingsTab> createState() => _StandingsTabState();
}

class _StandingsTabState extends State<_StandingsTab> {
  late Future<List<StandingRow>> _future;

  @override
  void initState() {
    super.initState();
    _future = widget.state.fetchStandings(widget.league);
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<List<StandingRow>>(
      future: _future,
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Center(child: CircularProgressIndicator());
        }
        if (snapshot.hasError || !snapshot.hasData || snapshot.data!.isEmpty) {
          return emptyState(
            Icons.leaderboard,
            'Puan durumu alınamadı',
            'Bu lig için puan durumu şu an yüklenemedi. İnternet bağlantını kontrol edip tekrar dene.',
          );
        }
        final rows = snapshot.data!;
        // Açıklama (renk) bilgisi olan liglerde lejant göster
        final notes = <String, Color>{};
        for (final row in rows) {
          if (row.note.isNotEmpty) {
            final hex = row.noteColor.replaceAll('#', '');
            final value = int.tryParse(hex, radix: 16);
            notes[row.note] =
                value != null ? Color(0xFF000000 | value) : Colors.grey;
          }
        }
        return ListView(
          padding: const EdgeInsets.symmetric(vertical: 8),
          children: [
            StandingsTable(rows: rows, state: widget.state, league: widget.league),
            if (notes.isNotEmpty)
              Padding(
                padding: const EdgeInsets.all(16),
                child: Wrap(
                  spacing: 12,
                  runSpacing: 6,
                  children: notes.entries
                      .map(
                        (e) => Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Container(
                              width: 14,
                              height: 14,
                              decoration: BoxDecoration(
                                color: e.value,
                                borderRadius: BorderRadius.circular(3),
                              ),
                            ),
                            const SizedBox(width: 6),
                            Text(e.key, style: const TextStyle(fontSize: 12)),
                          ],
                        ),
                      )
                      .toList(),
                ),
              ),
            const Padding(
              padding: EdgeInsets.fromLTRB(16, 0, 16, 16),
              child: Text(
                'Takımının yanındaki yıldıza dokunarak takip edebilirsin. Renkli çizgi: Şampiyonlar Ligi / Avrupa / küme düşme bölgesi.',
                style: TextStyle(color: Colors.grey, fontSize: 12),
              ),
            ),
          ],
        );
      },
    );
  }
}

class _FixturesTab extends StatefulWidget {
  final AppState state;
  final LeagueDef league;
  final DateTime start;
  final String title;

  const _FixturesTab({
    required this.state,
    required this.league,
    required this.start,
    required this.title,
  });

  @override
  State<_FixturesTab> createState() => _FixturesTabState();
}

class _FixturesTabState extends State<_FixturesTab> {
  late Future<List<MatchEvent>> _future;

  @override
  void initState() {
    super.initState();
    _future = widget.state
        .fetchLeagueRange(widget.league, widget.start, 7);
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<List<MatchEvent>>(
      future: _future,
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Center(child: CircularProgressIndicator());
        }
        if (snapshot.hasError || !snapshot.hasData || snapshot.data!.isEmpty) {
          return emptyState(
            Icons.calendar_month,
            'Maç bulunamadı',
            widget.title,
          );
        }
        final matches = snapshot.data!;
        // Tarihe göre grupla
        final byDay = <DateTime, List<MatchEvent>>{};
        for (final m in matches) {
          byDay.putIfAbsent(stripTime(m.date), () => []).add(m);
        }
        final days = byDay.keys.toList()..sort();
        return ListView(
          padding: const EdgeInsets.only(top: 8, bottom: 24),
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
              child: Text(widget.title,
                  style: const TextStyle(color: Colors.grey)),
            ),
            ...days.expand((day) {
              return [
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 10, 16, 4),
                  child: Text(
                    formatFullDate(day),
                    style: const TextStyle(fontWeight: FontWeight.bold),
                  ),
                ),
                ...byDay[day]!.map(
                  (m) => MatchCard(
                    match: m,
                    state: widget.state,
                    onTap: () {
                      Navigator.of(context).push(
                        MaterialPageRoute(
                          builder: (_) => MatchDetailScreen(
                              state: widget.state, match: m),
                        ),
                      );
                    },
                  ),
                ),
              ];
            }),
          ],
        );
      },
    );
  }
}
