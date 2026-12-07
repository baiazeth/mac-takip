import 'dart:convert';
import 'dart:io';

import 'date_tr.dart';
import 'models.dart';

/// ESPN'in herkese açık skorboard API istemcisi.
/// Kimlik doğrulama gerekmez. Ayrıştırma fonksiyonları saftır (test edilebilir).
class EspnApi {
  static const String _base = 'https://site.api.espn.com/apis/site/v2/sports/soccer';
  static const String _baseV2 = 'https://site.api.espn.com/apis/v2/sports/soccer';

  Future<Map<String, dynamic>> _getJson(String url) async {
    final client = HttpClient();
    client.connectionTimeout = const Duration(seconds: 12);
    try {
      final request = await client.getUrl(Uri.parse(url));
      request.headers.set(HttpHeaders.userAgentHeader, 'MacTakip/2.0 (Android)');
      request.headers.set(HttpHeaders.acceptHeader, 'application/json');
      final response = await request.close();
      final body = await response.transform(utf8.decoder).join();
      if (response.statusCode != 200) {
        throw HttpException('HTTP ${response.statusCode}');
      }
      final decoded = jsonDecode(body);
      if (decoded is Map<String, dynamic>) return decoded;
      throw const FormatException('Beklenmeyen API yanıtı');
    } finally {
      client.close(force: true);
    }
  }

  /// Belirli bir günün maçları (lig bazında).
  Future<List<MatchEvent>> fetchScoreboard(LeagueDef league, DateTime date) async {
    final url =
        '$_base/${league.code}/scoreboard?dates=${espnDateParam(date)}&limit=100';
    final json = await _getJson(url);
    return parseScoreboard(json, league);
  }

  /// Maç detayı (özet): goller, kartlar, istatistikler.
  Future<MatchDetail> fetchSummary(MatchEvent match) async {
    final url = '$_base/${match.league.code}/summary?event=${match.id}';
    final json = await _getJson(url);
    return parseSummary(json, match);
  }

  /// Puan durumu.
  Future<List<StandingRow>> fetchStandings(LeagueDef league) async {
    final url = '$_baseV2/${league.code}/standings';
    final json = await _getJson(url);
    return parseStandings(json);
  }

  /// Bir lig için [start] gününden başlayarak [days] günlük maçlar.
  Future<List<MatchEvent>> fetchLeagueRange(
      LeagueDef league, DateTime start, int days) async {
    final results = <MatchEvent>[];
    final futures = <Future<void>>[];
    for (var i = 0; i < days; i++) {
      final day = start.add(Duration(days: i));
      futures.add(() async {
        try {
          results.addAll(await fetchScoreboard(league, day));
        } catch (_) {
          // O gün veri yoksa atla
        }
      }());
    }
    await Future.wait(futures);
    results.sort((a, b) => a.date.compareTo(b.date));
    return results;
  }
}

// ----------------------------------------------------------------------
// Ayrıştırma (saf fonksiyonlar)
// ----------------------------------------------------------------------

Map<String, dynamic>? _asMap(dynamic value) =>
    value is Map<String, dynamic> ? value : null;

List<dynamic> _asList(dynamic value) =>
    value is List<dynamic> ? value : const [];

String _str(dynamic value) => value?.toString() ?? '';

int? _intOrNull(dynamic value) {
  if (value is num) return value.toInt();
  if (value is String) return int.tryParse(value);
  return null;
}

TeamRef parseTeam(Map<String, dynamic> teamJson) {
  var logo = _str(teamJson['logo']);
  if (logo.isEmpty) {
    final logos = _asList(teamJson['logos']);
    if (logos.isNotEmpty) {
      final first = _asMap(logos.first);
      logo = _str(first?['href']);
    }
  }
  return TeamRef(
    id: _str(teamJson['id']),
    name: _str(teamJson['displayName']),
    shortName: _str(teamJson['shortDisplayName']),
    abbreviation: _str(teamJson['abbreviation']),
    logoUrl: logo,
  );
}

Competitor _parseCompetitor(Map<String, dynamic> json) {
  final teamJson = _asMap(json['team']) ?? const <String, dynamic>{};
  return Competitor(
    team: parseTeam(teamJson),
    score: _intOrNull(json['score']),
    isWinner: json['winner'] as bool? ?? false,
    form: _str(json['form']),
  );
}

/// Olay listesini (details) maç olaylarına çevirir.
List<MatchIncident> parseIncidents(dynamic raw) {
  final incidents = <MatchIncident>[];
  for (final item in _asList(raw)) {
    final map = _asMap(item);
    if (map == null) continue;
    final type = _asMap(map['type']) ?? const <String, dynamic>{};
    final typeText = _str(type['text']).toLowerCase();
    final scoreValue = _intOrNull(map['scoreValue']) ?? 0;

    String? kind;
    if (typeText.contains('own goal') || typeText.contains('kendi kalesine')) {
      kind = 'ownGoal';
    } else if (typeText.contains('penalty') && typeText.contains('goal')) {
      kind = 'penaltyGoal';
    } else if (typeText.contains('goal') || scoreValue == 1) {
      kind = 'goal';
    } else if (typeText.contains('red card')) {
      kind = 'redCard';
    } else if (typeText.contains('yellow card') ||
        typeText.contains('yellow-red')) {
      kind = 'yellowCard';
    }
    if (kind == null) continue;

    final clock = _asMap(map['clock']) ?? const <String, dynamic>{};
    final team = _asMap(map['team']) ?? const <String, dynamic>{};
    var athlete = '';
    final athletes = _asList(map['athletesInvolved']);
    if (athletes.isNotEmpty) {
      final first = _asMap(athletes.first);
      athlete = _str(first?['displayName']);
      if (athlete.isEmpty) athlete = _str(first?['shortName']);
    }
    incidents.add(MatchIncident(
      kind: kind,
      minute: _str(clock['displayValue']),
      teamId: _str(team['id']),
      athleteName: athlete,
      detail: _str(type['text']),
    ));
  }
  return incidents;
}

List<MatchEvent> parseScoreboard(Map<String, dynamic> json, LeagueDef league) {
  final matches = <MatchEvent>[];
  for (final eventRaw in _asList(json['events'])) {
    final event = _asMap(eventRaw);
    if (event == null) continue;
    final competitions = _asList(event['competitions']);
    if (competitions.isEmpty) continue;
    final comp = _asMap(competitions.first);
    if (comp == null) continue;

    Competitor? home;
    Competitor? away;
    for (final cRaw in _asList(comp['competitors'])) {
      final c = _asMap(cRaw);
      if (c == null) continue;
      final parsed = _parseCompetitor(c);
      if (_str(c['homeAway']) == 'away') {
        away = parsed;
      } else {
        home = parsed;
      }
    }
    if (home == null || away == null) continue;

    final status = _asMap(comp['status']) ?? _asMap(event['status']) ?? const {};
    final statusType = _asMap(status['type']) ?? const <String, dynamic>{};
    final venue = _asMap(comp['venue']) ?? const <String, dynamic>{};
    final address = _asMap(venue['address']) ?? const <String, dynamic>{};
    final date = DateTime.tryParse(_str(event['date']))?.toLocal() ??
        DateTime.tryParse(_str(comp['date']))?.toLocal() ??
        DateTime.now();

    matches.add(MatchEvent(
      id: _str(event['id']),
      league: league,
      date: date,
      statusState: _str(statusType['state']),
      statusDetail: _str(statusType['detail']),
      statusShortDetail: _str(statusType['shortDetail']),
      displayClock: _str(status['displayClock']),
      completed: statusType['completed'] as bool? ?? false,
      venue: _str(venue['fullName']),
      city: _str(address['city']),
      home: home,
      away: away,
      incidents: parseIncidents(comp['details']),
    ));
  }
  matches.sort((a, b) => a.date.compareTo(b.date));
  return matches;
}

List<StandingRow> parseStandings(Map<String, dynamic> json) {
  final rows = <StandingRow>[];
  final children = _asList(json['children']);
  final groups = children.isEmpty ? [json] : children;
  final multipleGroups = groups.length > 1;

  for (final childRaw in groups) {
    final child = _asMap(childRaw);
    if (child == null) continue;
    final groupName = multipleGroups
        ? (_str(child['abbreviation']).isNotEmpty
            ? _str(child['abbreviation'])
            : _str(child['name']))
        : '';
    final standings = _asMap(child['standings']) ?? child;
    final entries = _asList(standings['entries']);
    for (var i = 0; i < entries.length; i++) {
      final entry = _asMap(entries[i]);
      if (entry == null) continue;
      final teamJson = _asMap(entry['team']) ?? const <String, dynamic>{};
      final statsByName = <String, int>{};
      for (final sRaw in _asList(entry['stats'])) {
        final s = _asMap(sRaw);
        if (s == null) continue;
        final name = _str(s['name']);
        final value = _intOrNull(s['value']);
        if (name.isNotEmpty && value != null) statsByName[name] = value;
      }
      final note = _asMap(entry['note']) ?? const <String, dynamic>{};
      final gf = statsByName['pointsFor'] ?? 0;
      final ga = statsByName['pointsAgainst'] ?? 0;
      rows.add(StandingRow(
        rank: statsByName['rank'] ?? (i + 1),
        team: parseTeam(teamJson),
        played: statsByName['gamesPlayed'] ?? 0,
        won: statsByName['wins'] ?? 0,
        drawn: statsByName['ties'] ?? 0,
        lost: statsByName['losses'] ?? 0,
        goalsFor: gf,
        goalsAgainst: ga,
        goalDiff: statsByName['pointDifferential'] ?? (gf - ga),
        points: statsByName['points'] ?? 0,
        group: groupName,
        note: _str(note['description']),
        noteColor: _str(note['color']),
      ));
    }
  }
  rows.sort((a, b) {
    final byGroup = a.group.compareTo(b.group);
    if (byGroup != 0) return byGroup;
    return a.rank.compareTo(b.rank);
  });
  return rows;
}

MatchDetail parseSummary(Map<String, dynamic> json, MatchEvent base) {
  // İstatistikler: boxscore.teams
  final statsByName = <String, MatchStatLine>{};
  final boxscore = _asMap(json['boxscore']) ?? const <String, dynamic>{};
  Map<String, dynamic>? homeStats;
  Map<String, dynamic>? awayStats;
  for (final tRaw in _asList(boxscore['teams'])) {
    final t = _asMap(tRaw);
    if (t == null) continue;
    if (_str(t['homeAway']) == 'away') {
      awayStats = t;
    } else {
      homeStats = t;
    }
  }
  Map<String, Map<String, String>> indexStats(Map<String, dynamic>? teamJson) {
    final result = <String, Map<String, String>>{};
    if (teamJson == null) return result;
    for (final sRaw in _asList(teamJson['statistics'])) {
      final s = _asMap(sRaw);
      if (s == null) continue;
      result[_str(s['name'])] = {
        'label': _str(s['label']),
        'value': _str(s['displayValue']),
      };
    }
    return result;
  }

  final homeIndex = indexStats(homeStats);
  final awayIndex = indexStats(awayStats);
  const statOrder = [
    'possessionPct',
    'totalShots',
    'shotsOnTarget',
    'wonCorners',
    'foulsCommitted',
    'offsides',
    'saves',
    'yellowCards',
    'redCards',
    'accuratePasses',
    'totalPasses',
  ];
  for (final name in statOrder) {
    final h = homeIndex[name];
    final a = awayIndex[name];
    if (h == null && a == null) continue;
    statsByName[name] = MatchStatLine(
      name: name,
      label: (h?['label'] ?? a?['label'] ?? name),
      homeValue: h?['value'] ?? '',
      awayValue: a?['value'] ?? '',
    );
  }
  // Sıralamada olmayan diğer istatistikleri de ekle
  for (final name in homeIndex.keys) {
    if (statsByName.containsKey(name)) continue;
    final h = homeIndex[name]!;
    final a = awayIndex[name];
    statsByName[name] = MatchStatLine(
      name: name,
      label: h['label'] ?? name,
      homeValue: h['value'] ?? '',
      awayValue: a?['value'] ?? '',
    );
  }

  // Olaylar (goller/kartlar): olası konumları dene
  var incidents = parseIncidents(json['details']);
  if (incidents.isEmpty) {
    final header = _asMap(json['header']) ?? const <String, dynamic>{};
    final comps = _asList(header['competitions']);
    if (comps.isNotEmpty) {
      incidents = parseIncidents(_asMap(comps.first)?['details']);
    }
  }
  if (incidents.isEmpty) {
    incidents = base.incidents;
  }

  // Mekan + hakem
  final gameInfo = _asMap(json['gameInfo']) ?? const <String, dynamic>{};
  final venue = _asMap(gameInfo['venue']) ?? const <String, dynamic>{};
  final address = _asMap(venue['address']) ?? const <String, dynamic>{};
  final refereeRaw = gameInfo['referee'];
  final referee = refereeRaw is Map
      ? _str(_asMap(refereeRaw)?['displayName'])
      : _str(refereeRaw);

  // İkili karşılaşma geçmişi (varsa)
  final h2h = <HeadToHeadGame>[];
  for (final itemRaw in _asList(json['headToHeadGames'])) {
    final item = _asMap(itemRaw);
    if (item == null) continue;
    final score = _str(item['score']);
    if (score.isEmpty) continue;
    final opponent = _asMap(item['opponent']);
    final label = opponent != null
        ? _str(opponent['displayName'])
        : _str(item['name']);
    h2h.add(HeadToHeadGame(
      dateText: _str(item['gameDate'] ?? item['date']),
      label: label,
      scoreText: score,
    ));
  }

  return MatchDetail(
    match: base,
    incidents: incidents,
    stats: statsByName.values.toList(),
    venue: _str(venue['fullName']).isNotEmpty
        ? _str(venue['fullName'])
        : base.venue,
    city: _str(address['city']).isNotEmpty ? _str(address['city']) : base.city,
    referee: referee,
    headToHead: h2h,
  );
}
