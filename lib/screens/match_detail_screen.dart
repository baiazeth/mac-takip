import 'package:flutter/material.dart';

import '../app_state.dart';
import '../date_tr.dart';
import '../models.dart';
import '../widgets.dart';

/// Maç detay sayfası: skor, goller, istatistikler ve mekan bilgisi.
class MatchDetailScreen extends StatefulWidget {
  final AppState state;
  final MatchEvent match;

  const MatchDetailScreen({super.key, required this.state, required this.match});

  @override
  State<MatchDetailScreen> createState() => _MatchDetailScreenState();
}

class _MatchDetailScreenState extends State<MatchDetailScreen> {
  late Future<MatchDetail> _future;

  @override
  void initState() {
    super.initState();
    _future = widget.state.fetchDetail(widget.match);
  }

  AppState get state => widget.state;

  @override
  Widget build(BuildContext context) {
    final match = widget.match;
    return Scaffold(
      appBar: AppBar(
        title: Text('${match.league.name} • ${match.league.country}'),
        actions: [
          IconButton(
            tooltip: 'Yenile',
            icon: const Icon(Icons.refresh),
            onPressed: () {
              setState(() {
                _future = state.fetchDetail(match);
              });
            },
          ),
        ],
      ),
      body: FutureBuilder<MatchDetail>(
        future: _future,
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting &&
              !snapshot.hasData) {
            return const Center(child: CircularProgressIndicator());
          }
          final detail = snapshot.data ??
              MatchDetail(match: match, incidents: match.incidents);
          return _buildBody(context, detail);
        },
      ),
    );
  }

  Widget _buildBody(BuildContext context, MatchDetail detail) {
    final match = detail.match;
    final theme = Theme.of(context);
    final homeGoals = detail.incidents
        .where((i) => i.isGoal && i.teamId == match.home.team.id)
        .toList();
    final awayGoals = detail.incidents
        .where((i) => i.isGoal && i.teamId == match.away.team.id)
        .toList();
    final cards = detail.incidents.where((i) => !i.isGoal).toList();

    return RefreshIndicator(
      onRefresh: () async {
        final refreshed = await state.fetchDetail(match);
        setState(() => _future = Future.value(refreshed));
      },
      child: ListView(
        padding: const EdgeInsets.only(bottom: 32),
        children: [
          // Skor başlığı
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 20),
            color: theme.colorScheme.primaryContainer.withOpacity(0.35),
            child: Column(
              children: [
                Text(
                  '${formatFullDate(match.date)} • ${formatTime(match.date)}',
                  style: TextStyle(color: theme.colorScheme.onSurfaceVariant),
                ),
                const SizedBox(height: 16),
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(child: _teamHeader(context, match.home, homeGoals)),
                    Column(
                      children: [
                        Text(
                          match.isScheduled
                              ? 'vs'
                              : '${match.home.score ?? 0} - ${match.away.score ?? 0}',
                          style: const TextStyle(
                            fontSize: 34,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        const SizedBox(height: 8),
                        MatchStatusBadge(match: match, large: true),
                      ],
                    ),
                    Expanded(child: _teamHeader(context, match.away, awayGoals)),
                  ],
                ),
                const SizedBox(height: 12),
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    _favButton(match.home),
                    const SizedBox(width: 16),
                    _favButton(match.away),
                  ],
                ),
                if (detail.venue.isNotEmpty || detail.city.isNotEmpty) ...[
                  const SizedBox(height: 12),
                  Text(
                    [
                      if (detail.venue.isNotEmpty) detail.venue,
                      if (detail.city.isNotEmpty) detail.city,
                    ].join(' • '),
                    style: TextStyle(
                        color: theme.colorScheme.onSurfaceVariant, fontSize: 13),
                    textAlign: TextAlign.center,
                  ),
                ],
                if (detail.referee.isNotEmpty)
                  Text(
                    'Hakem: ${detail.referee}',
                    style: TextStyle(
                        color: theme.colorScheme.onSurfaceVariant, fontSize: 13),
                  ),
              ],
            ),
          ),

          // Goller
          if (detail.incidents.where((i) => i.isGoal).isNotEmpty) ...[
            _sectionTitle(context, 'Goller'),
            ...detail.incidents.where((i) => i.isGoal).map(
                  (incident) => _incidentRow(context, incident, match),
                ),
          ],

          // Kartlar
          if (cards.isNotEmpty) ...[
            _sectionTitle(context, 'Kartlar'),
            ...cards.map((incident) => _incidentRow(context, incident, match)),
          ],

          // İstatistikler
          if (detail.stats.isNotEmpty) ...[
            _sectionTitle(context, 'Maç istatistikleri'),
            Card(
              margin: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
              child: Padding(
                padding: const EdgeInsets.all(12),
                child: Column(
                  children: detail.stats
                      .map((s) => _statRow(context, s))
                      .toList(),
                ),
              ),
            ),
          ],

          // İkili geçmiş
          if (detail.headToHead.isNotEmpty) ...[
            _sectionTitle(context, 'İkili karşılaşma geçmişi'),
            ...detail.headToHead.map(
              (game) => ListTile(
                leading: const Icon(Icons.history),
                title: Text(game.label.isNotEmpty ? game.label : 'Karşılaşma'),
                subtitle: game.dateText.isNotEmpty
                    ? Text(game.dateText.substring(0,
                        game.dateText.length > 10 ? 10 : game.dateText.length))
                    : null,
                trailing: Text(
                  game.scoreText,
                  style: const TextStyle(
                      fontWeight: FontWeight.bold, fontFamily: 'monospace'),
                ),
              ),
            ),
          ],

          if (detail.incidents.isEmpty && detail.stats.isEmpty)
            const Padding(
              padding: EdgeInsets.all(24),
              child: Text(
                'Bu maç için detaylı bilgi henüz yayınlanmadı. Maç başladıktan sonra goller ve istatistikler burada görünecek.',
                textAlign: TextAlign.center,
                style: TextStyle(color: Colors.grey),
              ),
            ),
        ],
      ),
    );
  }

  Widget _teamHeader(
      BuildContext context, Competitor competitor, List<MatchIncident> goals) {
    return Column(
      children: [
        TeamLogo(
          url: competitor.team.logoUrl,
          abbreviation: competitor.team.abbreviation,
          size: 64,
        ),
        const SizedBox(height: 8),
        Text(
          competitor.team.displayName,
          textAlign: TextAlign.center,
          style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
        ),
        if (competitor.form.isNotEmpty)
          Padding(
            padding: const EdgeInsets.only(top: 6),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: competitor.form.characters
                  .take(5)
                  .map((c) => _formDot(c))
                  .toList(),
            ),
          ),
      ],
    );
  }

  Widget _formDot(String letter) {
    final color = letter == 'W'
        ? Colors.green
        : letter == 'L'
            ? Colors.red
            : Colors.grey;
    return Container(
      width: 18,
      height: 18,
      margin: const EdgeInsets.symmetric(horizontal: 2),
      decoration: BoxDecoration(color: color, shape: BoxShape.circle),
      child: Center(
        child: Text(
          letter == 'W' ? 'G' : letter == 'L' ? 'M' : 'B',
          style: const TextStyle(
              color: Colors.white, fontSize: 10, fontWeight: FontWeight.bold),
        ),
      ),
    );
  }

  Widget _favButton(Competitor competitor) {
    final fav = state.isFavorite(competitor.team.id);
    return TextButton.icon(
      onPressed: () => state.toggleFavorite(competitor.team, widget.match.league),
      icon: Icon(fav ? Icons.star : Icons.star_border,
          color: fav ? Colors.amber : null),
      label: Text(fav ? 'Takip ediliyor' : 'Takip et'),
    );
  }

  Widget _sectionTitle(BuildContext context, String title) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 20, 16, 6),
      child: Text(
        title,
        style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
      ),
    );
  }

  Widget _incidentRow(BuildContext context, MatchIncident incident, MatchEvent match) {
    final isHome = incident.teamId == match.home.team.id;
    final teamName =
        isHome ? match.home.team.displayName : match.away.team.displayName;
    IconData icon;
    Color color;
    String label;
    if (incident.kind == 'penaltyGoal') {
      icon = Icons.sports_soccer;
      color = Colors.green;
      label = 'Penaltı golü';
    } else if (incident.kind == 'ownGoal') {
      icon = Icons.sports_soccer;
      color = Colors.orange;
      label = 'Kendi kalesine gol';
    } else if (incident.kind == 'goal') {
      icon = Icons.sports_soccer;
      color = Colors.green;
      label = 'Gol';
    } else if (incident.kind == 'redCard') {
      icon = Icons.stop;
      color = Colors.red;
      label = 'Kırmızı kart';
    } else {
      icon = Icons.stop;
      color = Colors.amber.shade700;
      label = 'Sarı kart';
    }
    return ListTile(
      leading: CircleAvatar(
        backgroundColor: color.withOpacity(0.15),
        child: Icon(icon, color: color, size: 18),
      ),
      title: Text(
        incident.athleteName.isNotEmpty
            ? incident.athleteName
            : label,
      ),
      subtitle: Text('$teamName • $label'),
      trailing: Text(
        incident.minute,
        style: const TextStyle(fontWeight: FontWeight.bold, fontFamily: 'monospace'),
      ),
    );
  }

  Widget _statRow(BuildContext context, MatchStatLine stat) {
    final homeNum = stat.homeNumber;
    final awayNum = stat.awayNumber;
    double fraction(double? value, double? other) {
      if (value == null || other == null) return 0.5;
      final total = value + other;
      if (total <= 0) return 0.5;
      return value / total;
    }

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 5),
      child: Column(
        children: [
          Row(
            children: [
              SizedBox(
                width: 44,
                child: Text(stat.homeValue,
                    style: const TextStyle(
                        fontWeight: FontWeight.bold, fontFamily: 'monospace')),
              ),
              Expanded(
                child: Text(
                  stat.label,
                  textAlign: TextAlign.center,
                  style: const TextStyle(color: Colors.grey, fontSize: 12),
                ),
              ),
              SizedBox(
                width: 44,
                child: Text(stat.awayValue,
                    textAlign: TextAlign.right,
                    style: const TextStyle(
                        fontWeight: FontWeight.bold, fontFamily: 'monospace')),
              ),
            ],
          ),
          if (homeNum != null && awayNum != null) ...[
            const SizedBox(height: 3),
            Row(
              children: [
                Expanded(
                  child: Align(
                    alignment: Alignment.centerRight,
                    child: FractionallySizedBox(
                      widthFactor: fraction(homeNum, awayNum),
                      child: Container(
                        height: 5,
                        decoration: BoxDecoration(
                          color: Theme.of(context).colorScheme.primary,
                          borderRadius: BorderRadius.circular(3),
                        ),
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 6),
                Expanded(
                  child: FractionallySizedBox(
                    alignment: Alignment.centerLeft,
                    widthFactor: fraction(awayNum, homeNum),
                    child: Container(
                      height: 5,
                      decoration: BoxDecoration(
                        color: Colors.grey.shade500,
                        borderRadius: BorderRadius.circular(3),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}
