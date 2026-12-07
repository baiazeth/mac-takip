import 'package:flutter/material.dart';

import 'app_state.dart';
import 'date_tr.dart';
import 'models.dart';

/// Takım logosu (yüklenemezse kısaltma harfleriyle avatar).
class TeamLogo extends StatelessWidget {
  final String url;
  final String abbreviation;
  final double size;

  const TeamLogo({
    super.key,
    required this.url,
    required this.abbreviation,
    this.size = 32,
  });

  @override
  Widget build(BuildContext context) {
    final fallback = CircleAvatar(
      radius: size / 2,
      child: Text(
        abbreviation.isEmpty ? '?' : abbreviation,
        style: TextStyle(fontSize: size * 0.32, fontWeight: FontWeight.bold),
      ),
    );
    if (url.isEmpty) return fallback;
    return ClipRRect(
      borderRadius: BorderRadius.circular(6),
      child: Image.network(
        url,
        width: size,
        height: size,
        fit: BoxFit.contain,
        errorBuilder: (context, error, stackTrace) => fallback,
        loadingBuilder: (context, child, progress) {
          if (progress == null) return child;
          return SizedBox(
            width: size,
            height: size,
            child: const Center(
              child: SizedBox(
                width: 16,
                height: 16,
                child: CircularProgressIndicator(strokeWidth: 2),
              ),
            ),
          );
        },
      ),
    );
  }
}

/// Maç durum rozeti: canlı dakika, devre arası, MS, saat vb.
class MatchStatusBadge extends StatelessWidget {
  final MatchEvent match;
  final bool large;

  const MatchStatusBadge({super.key, required this.match, this.large = false});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final fontSize = large ? 15.0 : 12.0;

    if (match.isLive) {
      final label = match.isHalftime ? 'Devre Arası' : match.statusLabel;
      return Container(
        padding: EdgeInsets.symmetric(
            horizontal: large ? 12 : 8, vertical: large ? 6 : 3),
        decoration: BoxDecoration(
          color: match.isHalftime ? Colors.orange : Colors.red,
          borderRadius: BorderRadius.circular(20),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (!match.isHalftime) ...[
              Container(
                width: 7,
                height: 7,
                decoration: const BoxDecoration(
                  color: Colors.white,
                  shape: BoxShape.circle,
                ),
              ),
              const SizedBox(width: 5),
            ],
            Text(
              label,
              style: TextStyle(
                color: Colors.white,
                fontWeight: FontWeight.bold,
                fontSize: fontSize,
              ),
            ),
          ],
        ),
      );
    }

    if (match.isFinished) {
      return Text(
        'MS',
        style: TextStyle(
          color: theme.colorScheme.onSurfaceVariant,
          fontWeight: FontWeight.bold,
          fontSize: fontSize,
        ),
      );
    }

    if (match.statusLabel == 'Ertelendi' || match.statusLabel == 'İptal') {
      return Text(
        match.statusLabel,
        style: TextStyle(
          color: theme.colorScheme.error,
          fontWeight: FontWeight.bold,
          fontSize: fontSize,
        ),
      );
    }

    return Text(
      formatTime(match.date),
      style: TextStyle(
        color: theme.colorScheme.onSurfaceVariant,
        fontWeight: FontWeight.w600,
        fontSize: fontSize,
      ),
    );
  }
}

/// Favori yıldızı düğmesi.
class FavoriteStarButton extends StatelessWidget {
  final TeamRef team;
  final LeagueDef league;
  final AppState state;

  const FavoriteStarButton({
    super.key,
    required this.team,
    required this.league,
    required this.state,
  });

  @override
  Widget build(BuildContext context) {
    final fav = state.isFavorite(team.id);
    return IconButton(
      tooltip: fav ? 'Takibi bırak' : 'Takımını takip et',
      visualDensity: VisualDensity.compact,
      padding: EdgeInsets.zero,
      constraints: const BoxConstraints(minWidth: 32, minHeight: 32),
      icon: Icon(
        fav ? Icons.star : Icons.star_border,
        size: 20,
        color: fav ? Colors.amber : Colors.grey,
      ),
      onPressed: () => state.toggleFavorite(team, league),
    );
  }
}

/// Maç kartı.
class MatchCard extends StatelessWidget {
  final MatchEvent match;
  final AppState state;
  final VoidCallback? onTap;
  final bool showLeague;

  const MatchCard({
    super.key,
    required this.match,
    required this.state,
    this.onTap,
    this.showLeague = false,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Card(
      margin: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(12),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (showLeague)
                Padding(
                  padding: const EdgeInsets.only(bottom: 6),
                  child: Text(
                    '${match.league.name} • ${formatTime(match.date)}',
                    style: TextStyle(
                      fontSize: 11,
                      color: theme.colorScheme.onSurfaceVariant,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              Row(
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  SizedBox(
                    width: 72,
                    child: Center(child: MatchStatusBadge(match: match)),
                  ),
                  Expanded(
                    child: Column(
                      children: [
                        _teamRow(context, match.home, match.away.score),
                        const SizedBox(height: 6),
                        _teamRow(context, match.away, match.home.score),
                      ],
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _teamRow(BuildContext context, Competitor competitor, int? opponentScore) {
    final isWinner = competitor.isWinner;
    final hasScore = !match.isScheduled && competitor.score != null;
    final scorerNames = match
        .goalsForTeam(competitor.team.id)
        .map((g) => g.athleteName)
        .where((n) => n.isNotEmpty)
        .toList();
    return Row(
      children: [
        TeamLogo(
          url: competitor.team.logoUrl,
          abbreviation: competitor.team.abbreviation,
          size: 26,
        ),
        const SizedBox(width: 8),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                competitor.team.displayName,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontWeight:
                      isWinner || !match.isFinished ? FontWeight.w600 : FontWeight.normal,
                ),
              ),
              if (scorerNames.isNotEmpty)
                Text(
                  scorerNames.join(', '),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontSize: 11, color: Colors.grey),
                ),
            ],
          ),
        ),
        FavoriteStarButton(
          team: competitor.team,
          league: match.league,
          state: state,
        ),
        SizedBox(
          width: 28,
          child: Text(
            hasScore ? '${competitor.score}' : '',
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 17,
              fontWeight: FontWeight.bold,
              color: isWinner ? Theme.of(context).colorScheme.primary : null,
            ),
          ),
        ),
      ],
    );
  }
}

/// Lig bölüm başlığı.
class LeagueSectionHeader extends StatelessWidget {
  final LeagueDef league;
  final int matchCount;
  final int liveCount;

  const LeagueSectionHeader({
    super.key,
    required this.league,
    required this.matchCount,
    this.liveCount = 0,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 4),
      child: Row(
        children: [
          Icon(Icons.emoji_events_outlined,
              size: 18, color: theme.colorScheme.primary),
          const SizedBox(width: 6),
          Text(
            league.name,
            style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
          ),
          const SizedBox(width: 6),
          Text(
            league.country,
            style: TextStyle(
                fontSize: 12, color: theme.colorScheme.onSurfaceVariant),
          ),
          const Spacer(),
          if (liveCount > 0)
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
              decoration: BoxDecoration(
                color: Colors.red,
                borderRadius: BorderRadius.circular(12),
              ),
              child: Text(
                'CANLI $liveCount',
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 11,
                  fontWeight: FontWeight.bold,
                ),
              ),
            )
          else
            Text(
              '$matchCount maç',
              style: TextStyle(
                  fontSize: 12, color: theme.colorScheme.onSurfaceVariant),
            ),
        ],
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

/// Puan durumu tablosu.
class StandingsTable extends StatelessWidget {
  final List<StandingRow> rows;
  final AppState state;
  final LeagueDef league;

  const StandingsTable({
    super.key,
    required this.rows,
    required this.state,
    required this.league,
  });

  Color? _noteColor(String hex) {
    if (hex.isEmpty) return null;
    final cleaned = hex.replaceAll('#', '');
    final value = int.tryParse(cleaned, radix: 16);
    if (value == null) return null;
    return Color(0xFF000000 | value);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    String? currentGroup;
    final children = <Widget>[];

    Widget headerRow() {
      const style = TextStyle(
          fontSize: 11, fontWeight: FontWeight.bold, color: Colors.grey);
      return const Padding(
        padding: EdgeInsets.symmetric(horizontal: 12, vertical: 6),
        child: Row(
          children: [
            SizedBox(width: 28, child: Text('#', style: style)),
            Expanded(child: Text('TAKIM', style: style)),
            SizedBox(width: 30, child: Text('O', style: style, textAlign: TextAlign.center)),
            SizedBox(width: 30, child: Text('G', style: style, textAlign: TextAlign.center)),
            SizedBox(width: 30, child: Text('B', style: style, textAlign: TextAlign.center)),
            SizedBox(width: 30, child: Text('M', style: style, textAlign: TextAlign.center)),
            SizedBox(width: 36, child: Text('AV', style: style, textAlign: TextAlign.center)),
            SizedBox(width: 34, child: Text('P', style: style, textAlign: TextAlign.center)),
            SizedBox(width: 32),
          ],
        ),
      );
    }

    children.add(headerRow());
    for (final row in rows) {
      if (row.group.isNotEmpty && row.group != currentGroup) {
        currentGroup = row.group;
        children.add(
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 12, 12, 4),
            child: Text(
              'Grup ${row.group}',
              style: TextStyle(
                fontWeight: FontWeight.bold,
                color: theme.colorScheme.primary,
              ),
            ),
          ),
        );
      }
      final accent = _noteColor(row.noteColor);
      final gdText = row.goalDiff > 0 ? '+${row.goalDiff}' : '${row.goalDiff}';
      final cellStyle = const TextStyle(fontSize: 13);
      final centerStyle = cellStyle.copyWith(fontFamily: 'monospace');
      children.add(
        Container(
          decoration: BoxDecoration(
            border: Border(
              left: BorderSide(
                color: accent ?? Colors.transparent,
                width: 4,
              ),
            ),
          ),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
            child: Row(
              children: [
                SizedBox(
                  width: 28,
                  child: Text(
                    '${row.rank}',
                    style: TextStyle(
                      fontWeight: FontWeight.bold,
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
                ),
                TeamLogo(
                  url: row.team.logoUrl,
                  abbreviation: row.team.abbreviation,
                  size: 24,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    row.team.displayName,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontWeight: FontWeight.w600),
                  ),
                ),
                SizedBox(width: 30, child: Text('${row.played}', style: centerStyle, textAlign: TextAlign.center)),
                SizedBox(width: 30, child: Text('${row.won}', style: centerStyle, textAlign: TextAlign.center)),
                SizedBox(width: 30, child: Text('${row.drawn}', style: centerStyle, textAlign: TextAlign.center)),
                SizedBox(width: 30, child: Text('${row.lost}', style: centerStyle, textAlign: TextAlign.center)),
                SizedBox(width: 36, child: Text(gdText, style: centerStyle, textAlign: TextAlign.center)),
                SizedBox(
                  width: 34,
                  child: Text(
                    '${row.points}',
                    style: centerStyle.copyWith(fontWeight: FontWeight.bold),
                    textAlign: TextAlign.center,
                  ),
                ),
                FavoriteStarButton(team: row.team, league: league, state: state),
              ],
            ),
          ),
        ),
      );
    }
    return Column(children: children);
  }
}
