/// Futbol veri modelleri ve lig tanımları.

/// Desteklenen ligler (ESPN lig kodlarıyla).
class LeagueDef {
  final String code;
  final String name;
  final String country;

  const LeagueDef(this.code, this.name, this.country);
}

const List<LeagueDef> kLeagues = [
  LeagueDef('tur.1', 'Süper Lig', 'Türkiye'),
  LeagueDef('eng.1', 'Premier Lig', 'İngiltere'),
  LeagueDef('esp.1', 'La Liga', 'İspanya'),
  LeagueDef('ita.1', 'Serie A', 'İtalya'),
  LeagueDef('ger.1', 'Bundesliga', 'Almanya'),
  LeagueDef('fra.1', 'Ligue 1', 'Fransa'),
  LeagueDef('uefa.champions', 'Şampiyonlar Ligi', 'Avrupa'),
  LeagueDef('uefa.europa', 'Avrupa Ligi', 'Avrupa'),
  LeagueDef('uefa.europa.conf', 'Konferans Ligi', 'Avrupa'),
  LeagueDef('ned.1', 'Eredivisie', 'Hollanda'),
  LeagueDef('por.1', 'Primeira Liga', 'Portekiz'),
  LeagueDef('bel.1', 'Pro League', 'Belçika'),
  LeagueDef('sco.1', 'Premiership', 'İskoçya'),
  LeagueDef('gre.1', 'Süper Lig', 'Yunanistan'),
  LeagueDef('fifa.world', 'Dünya Kupası', 'Uluslararası'),
];

LeagueDef leagueByCode(String code) {
  for (final league in kLeagues) {
    if (league.code == code) return league;
  }
  return LeagueDef(code, code, '');
}

/// Takım bilgisi.
class TeamRef {
  final String id;
  final String name;
  final String shortName;
  final String abbreviation;
  final String logoUrl;

  const TeamRef({
    required this.id,
    required this.name,
    this.shortName = '',
    this.abbreviation = '',
    this.logoUrl = '',
  });

  String get displayName => name.isNotEmpty ? name : shortName;

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'shortName': shortName,
        'abbreviation': abbreviation,
        'logoUrl': logoUrl,
      };

  factory TeamRef.fromJson(Map<String, dynamic> json) {
    return TeamRef(
      id: json['id'] as String? ?? '',
      name: json['name'] as String? ?? '',
      shortName: json['shortName'] as String? ?? '',
      abbreviation: json['abbreviation'] as String? ?? '',
      logoUrl: json['logoUrl'] as String? ?? '',
    );
  }
}

/// Bir maçtaki takım tarafı (ev sahibi / deplasman).
class Competitor {
  final TeamRef team;
  final int? score;
  final bool isWinner;
  final String form; // örn. "WWDLW"

  const Competitor({
    required this.team,
    this.score,
    this.isWinner = false,
    this.form = '',
  });
}

/// Maç olayı (gol, kart, penaltı vb.)
class MatchIncident {
  final String kind; // goal, penaltyGoal, ownGoal, yellowCard, redCard
  final String minute;
  final String teamId;
  final String athleteName;
  final String detail; // ham açıklama (varsa)

  const MatchIncident({
    required this.kind,
    required this.minute,
    required this.teamId,
    this.athleteName = '',
    this.detail = '',
  });

  bool get isGoal =>
      kind == 'goal' || kind == 'penaltyGoal' || kind == 'ownGoal';
}

/// Tek maç kaydı.
class MatchEvent {
  final String id;
  final LeagueDef league;
  final DateTime date; // yerel saat
  final String statusState; // pre, in, post
  final String statusDetail; // "81'", "Halftime", "Full Time", ...
  final String statusShortDetail;
  final String displayClock;
  final bool completed;
  final String venue;
  final String city;
  final Competitor home;
  final Competitor away;
  final List<MatchIncident> incidents;

  const MatchEvent({
    required this.id,
    required this.league,
    required this.date,
    required this.statusState,
    this.statusDetail = '',
    this.statusShortDetail = '',
    this.displayClock = '',
    this.completed = false,
    this.venue = '',
    this.city = '',
    required this.home,
    required this.away,
    this.incidents = const [],
  });

  bool get isLive => statusState == 'in';
  bool get isFinished => statusState == 'post' || completed;
  bool get isScheduled => statusState == 'pre';

  bool get isHalftime {
    final text = '${statusDetail} ${statusShortDetail}'.toLowerCase();
    return text.contains('halftime') || text.contains('half time');
  }

  /// Durum etiketi (Türkçe).
  String get statusLabel {
    if (isHalftime) return 'Devre Arası';
    if (statusState == 'in') {
      if (statusShortDetail.isNotEmpty) return statusShortDetail;
      if (displayClock.isNotEmpty) return displayClock;
      return statusDetail;
    }
    if (isFinished) return 'MS';
    final lower = statusDetail.toLowerCase();
    if (lower.contains('postponed')) return 'Ertelendi';
    if (lower.contains('cancel')) return 'İptal';
    if (lower.contains('suspended')) return 'Durduruldu';
    if (statusDetail.isNotEmpty) return statusDetail;
    return '';
  }

  bool involvesTeam(String teamId) =>
      home.team.id == teamId || away.team.id == teamId;

  String get scoreText {
    if (isScheduled) return '';
    return '${home.score ?? 0} - ${away.score ?? 0}';
  }

  List<MatchIncident> goalsForTeam(String teamId) =>
      incidents.where((i) => i.isGoal && i.teamId == teamId).toList();

  /// Skorun anlık görüntüsü (gol algılama için).
  ScoreSnapshot get snapshot => ScoreSnapshot(
        homeScore: home.score ?? 0,
        awayScore: away.score ?? 0,
        state: statusState,
      );
}

/// Bir maçın belirli andaki skoru.
class ScoreSnapshot {
  final int homeScore;
  final int awayScore;
  final String state;

  const ScoreSnapshot({
    required this.homeScore,
    required this.awayScore,
    required this.state,
  });
}

/// Bir maç istatistiği satırı (ev sahibi - deplasman).
class MatchStatLine {
  final String name; // possessionPct, totalShots, ...
  final String label; // "Possession", "SHOTS", ...
  final String homeValue;
  final String awayValue;

  const MatchStatLine({
    required this.name,
    required this.label,
    required this.homeValue,
    required this.awayValue,
  });

  double? get homeNumber => double.tryParse(homeValue);
  double? get awayNumber => double.tryParse(awayValue);
}

/// Geçmiş karşılaşma (ikili averaj) kaydı.
class HeadToHeadGame {
  final String dateText;
  final String label; // örn. "Galatasaray - Fenerbahçe" veya rakip adı
  final String scoreText;

  const HeadToHeadGame({
    this.dateText = '',
    this.label = '',
    required this.scoreText,
  });
}

/// Maç detay sayfası verisi.
class MatchDetail {
  final MatchEvent match;
  final List<MatchIncident> incidents;
  final List<MatchStatLine> stats;
  final String venue;
  final String city;
  final String referee;
  final List<HeadToHeadGame> headToHead;

  const MatchDetail({
    required this.match,
    this.incidents = const [],
    this.stats = const [],
    this.venue = '',
    this.city = '',
    this.referee = '',
    this.headToHead = const [],
  });
}

/// Puan durumu satırı.
class StandingRow {
  final int rank;
  final TeamRef team;
  final int played;
  final int won;
  final int drawn;
  final int lost;
  final int goalsFor;
  final int goalsAgainst;
  final int goalDiff;
  final int points;
  final String group; // grup aşamasındaki ligler için (A, B, ...)
  final String note; // örn. "Champions League"
  final String noteColor; // örn. "#81D6AC"

  const StandingRow({
    required this.rank,
    required this.team,
    this.played = 0,
    this.won = 0,
    this.drawn = 0,
    this.lost = 0,
    this.goalsFor = 0,
    this.goalsAgainst = 0,
    this.goalDiff = 0,
    this.points = 0,
    this.group = '',
    this.note = '',
    this.noteColor = '',
  });
}

/// Takip edilen (favori) takım.
class FavoriteTeam {
  final String id;
  final String name;
  final String abbreviation;
  final String logoUrl;
  final String leagueCode;
  final String leagueName;

  const FavoriteTeam({
    required this.id,
    required this.name,
    this.abbreviation = '',
    this.logoUrl = '',
    this.leagueCode = '',
    this.leagueName = '',
  });

  TeamRef toTeamRef() => TeamRef(
        id: id,
        name: name,
        abbreviation: abbreviation,
        logoUrl: logoUrl,
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'abbreviation': abbreviation,
        'logoUrl': logoUrl,
        'leagueCode': leagueCode,
        'leagueName': leagueName,
      };

  factory FavoriteTeam.fromJson(Map<String, dynamic> json) {
    return FavoriteTeam(
      id: json['id'] as String? ?? '',
      name: json['name'] as String? ?? '',
      abbreviation: json['abbreviation'] as String? ?? '',
      logoUrl: json['logoUrl'] as String? ?? '',
      leagueCode: json['leagueCode'] as String? ?? '',
      leagueName: json['leagueName'] as String? ?? '',
    );
  }

  factory FavoriteTeam.fromTeam(TeamRef team, LeagueDef league) {
    return FavoriteTeam(
      id: team.id,
      name: team.displayName,
      abbreviation: team.abbreviation,
      logoUrl: team.logoUrl,
      leagueCode: league.code,
      leagueName: league.name,
    );
  }
}

/// Uyarı geçmişi kaydı (gol / başlangıç / bitiş).
class AlertEvent {
  final String id;
  final String kind; // goal, kickoff, fulltime
  final String title;
  final String message;
  final DateTime time;

  const AlertEvent({
    required this.id,
    required this.kind,
    required this.title,
    required this.message,
    required this.time,
  });

  Map<String, dynamic> toJson() => {
        'id': id,
        'kind': kind,
        'title': title,
        'message': message,
        'time': time.toIso8601String(),
      };

  factory AlertEvent.fromJson(Map<String, dynamic> json) {
    return AlertEvent(
      id: json['id'] as String? ?? '',
      kind: json['kind'] as String? ?? 'goal',
      title: json['title'] as String? ?? '',
      message: json['message'] as String? ?? '',
      time: DateTime.tryParse(json['time'] as String? ?? '') ?? DateTime.now(),
    );
  }
}

/// Uygulama ayarları.
class AppSettings {
  /// Gol olduğunda uyarı ver.
  bool goalAlerts;

  /// Maç başı/bitişinde uyarı ver (sadece favori takımlar için).
  bool kickoffAlerts;

  /// Uyarıları sadece favori takımların maçlarında göster.
  bool favoriteOnly;

  /// Sistem bildirimi gönder.
  bool notificationsEnabled;

  /// Canlı skor yenileme aralığı (saniye).
  int refreshSeconds;

  AppSettings({
    this.goalAlerts = true,
    this.kickoffAlerts = true,
    this.favoriteOnly = false,
    this.notificationsEnabled = true,
    this.refreshSeconds = 60,
  });

  AppSettings copyWith({
    bool? goalAlerts,
    bool? kickoffAlerts,
    bool? favoriteOnly,
    bool? notificationsEnabled,
    int? refreshSeconds,
  }) {
    return AppSettings(
      goalAlerts: goalAlerts ?? this.goalAlerts,
      kickoffAlerts: kickoffAlerts ?? this.kickoffAlerts,
      favoriteOnly: favoriteOnly ?? this.favoriteOnly,
      notificationsEnabled: notificationsEnabled ?? this.notificationsEnabled,
      refreshSeconds: refreshSeconds ?? this.refreshSeconds,
    );
  }

  Map<String, dynamic> toJson() => {
        'goalAlerts': goalAlerts,
        'kickoffAlerts': kickoffAlerts,
        'favoriteOnly': favoriteOnly,
        'notificationsEnabled': notificationsEnabled,
        'refreshSeconds': refreshSeconds,
      };

  factory AppSettings.fromJson(Map<String, dynamic> json) {
    return AppSettings(
      goalAlerts: json['goalAlerts'] as bool? ?? true,
      kickoffAlerts: json['kickoffAlerts'] as bool? ?? true,
      favoriteOnly: json['favoriteOnly'] as bool? ?? false,
      notificationsEnabled: json['notificationsEnabled'] as bool? ?? true,
      refreshSeconds: (json['refreshSeconds'] as num?)?.toInt() ?? 60,
    );
  }
}

/// Skor değişiminden üretilen tek uyarı.
class GoalAlert {
  final String kind; // goal, kickoff, fulltime
  final MatchEvent match;
  final String title;
  final String message;

  const GoalAlert({
    required this.kind,
    required this.match,
    required this.title,
    required this.message,
  });
}
