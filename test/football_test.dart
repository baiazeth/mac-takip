import 'package:flutter_test/flutter_test.dart';
import 'package:mactakip/app_state.dart';
import 'package:mactakip/date_tr.dart';
import 'package:mactakip/espn_api.dart';
import 'package:mactakip/models.dart';

Map<String, dynamic> sampleScoreboard() {
  return {
    'leagues': [],
    'events': [
      {
        'id': '401888235',
        'date': '2026-12-07T17:00:00Z',
        'name': 'Goztepe at Kasimpasa',
        'competitions': [
          {
            'date': '2026-12-07T17:00:00Z',
            'status': {
              'displayClock': "81'",
              'period': 2,
              'type': {
                'id': '26',
                'name': 'STATUS_SECOND_HALF',
                'state': 'in',
                'completed': false,
                'description': 'Second Half',
                'detail': "81'",
                'shortDetail': "81'",
              },
            },
            'venue': {
              'fullName': 'Recep Tayyip Erdogan Stadium',
              'address': {'city': 'Istanbul', 'country': 'Türkiye'},
            },
            'details': [
              {
                'type': {'id': '70', 'text': 'Goal - Header'},
                'clock': {'displayValue': "34'"},
                'team': {'id': '6870'},
                'athletesInvolved': [
                  {'displayName': 'Test Scorer'}
                ],
                'scoreValue': 1,
              },
              {
                'type': {'id': '93', 'text': 'Yellow Card'},
                'clock': {'displayValue': "55'"},
                'team': {'id': '789'},
                'athletesInvolved': [
                  {'displayName': 'Test Defender'}
                ],
                'scoreValue': 0,
              },
            ],
            'competitors': [
              {
                'id': '6870',
                'homeAway': 'home',
                'winner': false,
                'form': 'LWWDW',
                'score': '1',
                'team': {
                  'id': '6870',
                  'abbreviation': 'KAS',
                  'displayName': 'Kasimpasa',
                  'shortDisplayName': 'Kasimpasa',
                  'logo': 'https://example.com/kas.png',
                },
              },
              {
                'id': '789',
                'homeAway': 'away',
                'winner': false,
                'form': 'LWLWW',
                'score': '0',
                'team': {
                  'id': '789',
                  'abbreviation': 'GOZ',
                  'displayName': 'Goztepe',
                  'shortDisplayName': 'Goztepe',
                  'logo': 'https://example.com/goz.png',
                },
              },
            ],
          },
        ],
      },
      {
        'id': '401888240',
        'date': '2026-12-07T20:00:00Z',
        'name': 'Besiktas at Fenerbahce',
        'competitions': [
          {
            'date': '2026-12-07T20:00:00Z',
            'status': {
              'displayClock': '0',
              'period': 0,
              'type': {
                'id': '1',
                'name': 'STATUS_SCHEDULED',
                'state': 'pre',
                'completed': false,
                'description': 'Scheduled',
                'detail': 'Scheduled',
                'shortDetail': 'Scheduled',
              },
            },
            'venue': {'fullName': 'Sukru Saracoglu', 'address': {'city': 'Istanbul'}},
            'competitors': [
              {
                'id': '611',
                'homeAway': 'home',
                'team': {
                  'id': '611',
                  'abbreviation': 'FEN',
                  'displayName': 'Fenerbahce',
                  'shortDisplayName': 'Fenerbahce',
                  'logo': 'https://example.com/fen.png',
                },
              },
              {
                'id': '1895',
                'homeAway': 'away',
                'team': {
                  'id': '1895',
                  'abbreviation': 'BES',
                  'displayName': 'Besiktas',
                  'shortDisplayName': 'Besiktas',
                  'logo': 'https://example.com/bes.png',
                },
              },
            ],
          },
        ],
      },
    ],
  };
}

Map<String, dynamic> sampleStandings() {
  return {
    'children': [
      {
        'abbreviation': '2026-2027',
        'standings': {
          'entries': [
            {
              'team': {
                'id': '432',
                'abbreviation': 'GAL',
                'displayName': 'Galatasaray',
                'logos': [
                  {'href': 'https://example.com/gal.png'}
                ],
              },
              'note': {'color': '#81D6AC', 'description': 'Champions League'},
              'stats': [
                {'name': 'gamesPlayed', 'value': 14.0},
                {'name': 'wins', 'value': 11.0},
                {'name': 'ties', 'value': 2.0},
                {'name': 'losses', 'value': 1.0},
                {'name': 'pointsFor', 'value': 33.0},
                {'name': 'pointsAgainst', 'value': 19.0},
                {'name': 'pointDifferential', 'value': 14.0},
                {'name': 'points', 'value': 35.0},
                {'name': 'rank', 'value': 1.0},
              ],
            },
          ],
        },
      },
    ],
  };
}

MatchEvent makeMatch({
  String id = 'm1',
  int? homeScore = 1,
  int? awayScore = 0,
  String state = 'in',
  String homeId = 'H',
  String awayId = 'A',
}) {
  return MatchEvent(
    id: id,
    league: leagueByCode('tur.1'),
    date: DateTime(2026, 12, 7, 20, 0),
    statusState: state,
    statusDetail: state == 'in' ? "60'" : '',
    statusShortDetail: state == 'in' ? "60'" : '',
    completed: state == 'post',
    home: Competitor(
      team: TeamRef(id: homeId, name: 'Ev Sahibi', abbreviation: 'EVS'),
      score: homeScore,
    ),
    away: Competitor(
      team: TeamRef(id: awayId, name: 'Deplasman', abbreviation: 'DEP'),
      score: awayScore,
    ),
  );
}

void main() {
  group('parseScoreboard', () {
    test('canlı maçı ve gol olayını ayrıştırır', () {
      final matches = parseScoreboard(sampleScoreboard(), leagueByCode('tur.1'));
      expect(matches.length, 2);

      final live = matches.first;
      expect(live.home.team.displayName, 'Kasimpasa');
      expect(live.away.team.displayName, 'Goztepe');
      expect(live.home.score, 1);
      expect(live.away.score, 0);
      expect(live.isLive, isTrue);
      expect(live.statusLabel, "81'");
      expect(live.venue, 'Recep Tayyip Erdogan Stadium');
      expect(live.city, 'Istanbul');

      final goals = live.incidents.where((i) => i.isGoal).toList();
      expect(goals.length, 1);
      expect(goals.first.minute, "34'");
      expect(goals.first.athleteName, 'Test Scorer');
      expect(goals.first.teamId, '6870');

      final cards = live.incidents.where((i) => !i.isGoal).toList();
      expect(cards.length, 1);
      expect(cards.first.kind, 'yellowCard');
    });

    test('planlanmış maçta skor boştur', () {
      final matches = parseScoreboard(sampleScoreboard(), leagueByCode('tur.1'));
      final scheduled = matches[1];
      expect(scheduled.isScheduled, isTrue);
      expect(scheduled.home.score, isNull);
      expect(scheduled.scoreText, '');
    });
  });

  group('parseStandings', () {
    test('puan durumu satırını ayrıştırır', () {
      final rows = parseStandings(sampleStandings());
      expect(rows.length, 1);
      final row = rows.first;
      expect(row.rank, 1);
      expect(row.team.displayName, 'Galatasaray');
      expect(row.team.logoUrl, 'https://example.com/gal.png');
      expect(row.played, 14);
      expect(row.won, 11);
      expect(row.drawn, 2);
      expect(row.lost, 1);
      expect(row.points, 35);
      expect(row.goalDiff, 14);
      expect(row.note, 'Champions League');
    });
  });

  group('detectAlerts', () {
    final previous = {
      'm1': const ScoreSnapshot(homeScore: 1, awayScore: 0, state: 'in'),
    };

    test('gol algılanır', () {
      final alerts = AppState.detectAlerts(
        previous,
        [makeMatch(homeScore: 2, awayScore: 0)],
        AppSettings(),
        {},
      );
      expect(alerts.length, 1);
      expect(alerts.first.kind, 'goal');
      expect(alerts.first.title, 'GOL!');
      expect(alerts.first.message, contains('Ev Sahibi 2 - 0 Deplasman'));
    });

    test('skor değişmezse uyarı yok', () {
      final alerts = AppState.detectAlerts(
        previous,
        [makeMatch(homeScore: 1, awayScore: 0)],
        AppSettings(),
        {},
      );
      expect(alerts, isEmpty);
    });

    test('sadece favoriler ayarı gol uyarısını filtreler', () {
      final settings = AppSettings(favoriteOnly: true);
      final noFav = AppState.detectAlerts(
        previous,
        [makeMatch(homeScore: 2)],
        settings,
        {'OTHER'},
      );
      expect(noFav, isEmpty);

      final withFav = AppState.detectAlerts(
        previous,
        [makeMatch(homeScore: 2)],
        settings,
        {'H'},
      );
      expect(withFav.length, 1);
    });

    test('maç başı uyarısı favori takım için üretilir', () {
      final prev = {
        'm1': const ScoreSnapshot(homeScore: 0, awayScore: 0, state: 'pre'),
      };
      final alerts = AppState.detectAlerts(
        prev,
        [makeMatch(homeScore: 0, awayScore: 0, state: 'in')],
        AppSettings(),
        {'A'},
      );
      expect(alerts.length, 1);
      expect(alerts.first.kind, 'kickoff');
    });

    test('gol uyarıları kapalıyken gol bildirimi üretilmez', () {
      final alerts = AppState.detectAlerts(
        previous,
        [makeMatch(homeScore: 3)],
        AppSettings(goalAlerts: false),
        {},
      );
      expect(alerts, isEmpty);
    });
  });

  group('date_tr', () {
    test('espnDateParam', () {
      expect(espnDateParam(DateTime(2026, 1, 5)), '20260105');
      expect(espnDateParam(DateTime(2026, 12, 31)), '20261231');
    });

    test('Türkçe tarih biçimi', () {
      final text = formatFullDate(DateTime(2026, 12, 7));
      expect(text, contains('7 Aralık 2026'));
      expect(formatTime(DateTime(2026, 12, 7, 20, 5)), '20:05');
    });
  });
}
