import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';

import 'date_tr.dart';
import 'espn_api.dart';
import 'models.dart';
import 'native_bridge.dart';

/// Uygulama durumu: maçlar, favori takımlar, uyarılar ve canlı takip.
class AppState extends ChangeNotifier {
  AppState(this._bridge, this._api);

  final NativeBridge _bridge;
  final EspnApi _api;

  NativeBridge get bridge => _bridge;

  static const String _favoritesKey = 'mt_favorites_v1';
  static const String _alertsKey = 'mt_alerts_v1';
  static const String _settingsKey = 'mt_settings_v1';
  static const int _maxAlerts = 200;

  AppSettings settings = AppSettings();
  List<FavoriteTeam> favorites = [];
  List<AlertEvent> alertHistory = [];

  DateTime selectedDate = stripTime(DateTime.now());
  String leagueFilter = 'all'; // 'all' veya lig kodu

  List<MatchEvent> matches = [];
  bool isLoadingMatches = false;
  String? matchesError;
  DateTime? lastRefreshAt;

  final Map<String, ScoreSnapshot> _snapshot = {};
  bool _snapshotInitialized = false;

  final Map<String, List<StandingRow>> _standingsCache = {};
  final Map<String, List<MatchEvent>> _rangeCache = {};
  final Map<String, MatchDetail> _detailCache = {};

  List<MatchEvent> upcomingFavoriteMatches = [];
  bool isLoadingUpcomingFavorites = false;

  Timer? _pollTimer;

  bool get isSelectedToday => isSameDay(selectedDate, DateTime.now());

  int get liveCount => matches.where((m) => m.isLive).length;

  List<MatchEvent> get filteredMatches {
    if (leagueFilter == 'all') return matches;
    return matches.where((m) => m.league.code == leagueFilter).toList();
  }

  /// Lig koduna göre gruplanmış maçlar (lig sırası korunur).
  Map<LeagueDef, List<MatchEvent>> get groupedMatches {
    final grouped = <LeagueDef, List<MatchEvent>>{};
    for (final league in kLeagues) {
      final leagueMatches =
          filteredMatches.where((m) => m.league.code == league.code).toList();
      if (leagueMatches.isNotEmpty) {
        grouped[league] = leagueMatches;
      }
    }
    return grouped;
  }

  bool isFavorite(String teamId) =>
      favorites.any((f) => f.id == teamId);

  bool matchInvolvesFavorite(MatchEvent match) =>
      isFavorite(match.home.team.id) || isFavorite(match.away.team.id);

  // ------------------------------------------------------------------
  // Yükleme / kaydetme
  // ------------------------------------------------------------------

  Future<void> load() async {
    try {
      final favRaw = await _bridge.getStorage(_favoritesKey);
      if (favRaw != null && favRaw.isNotEmpty) {
        final decoded = jsonDecode(favRaw) as List<dynamic>;
        favorites = decoded
            .whereType<Map<String, dynamic>>()
            .map(FavoriteTeam.fromJson)
            .toList();
      }
    } catch (_) {}

    try {
      final alertsRaw = await _bridge.getStorage(_alertsKey);
      if (alertsRaw != null && alertsRaw.isNotEmpty) {
        final decoded = jsonDecode(alertsRaw) as List<dynamic>;
        alertHistory = decoded
            .whereType<Map<String, dynamic>>()
            .map(AlertEvent.fromJson)
            .toList();
      }
    } catch (_) {}

    try {
      final settingsRaw = await _bridge.getStorage(_settingsKey);
      if (settingsRaw != null && settingsRaw.isNotEmpty) {
        settings =
            AppSettings.fromJson(jsonDecode(settingsRaw) as Map<String, dynamic>);
      }
    } catch (_) {}

    notifyListeners();

    if (settings.notificationsEnabled) {
      await _bridge.requestNotificationPermission();
    }

    await refreshMatches();
    _restartPolling();
  }

  Future<void> _save() async {
    await _bridge.setStorage(
        _favoritesKey, jsonEncode(favorites.map((f) => f.toJson()).toList()));
    await _bridge.setStorage(
        _alertsKey, jsonEncode(alertHistory.take(_maxAlerts).map((a) => a.toJson()).toList()));
    await _bridge.setStorage(_settingsKey, jsonEncode(settings.toJson()));
  }

  @override
  void dispose() {
    _pollTimer?.cancel();
    super.dispose();
  }

  // ------------------------------------------------------------------
  // Canlı takip (polling)
  // ------------------------------------------------------------------

  void _restartPolling() {
    _pollTimer?.cancel();
    final seconds = settings.refreshSeconds;
    if (seconds <= 0) return;
    _pollTimer = Timer.periodic(Duration(seconds: seconds), (_) {
      if (isSelectedToday && !isLoadingMatches) {
        refreshMatches(silent: true);
      }
    });
  }

  /// Skor değişimlerini algılar. Saf fonksiyondur, test edilebilir.
  static List<GoalAlert> detectAlerts(
    Map<String, ScoreSnapshot> previous,
    List<MatchEvent> current,
    AppSettings settings,
    Set<String> favoriteTeamIds,
  ) {
    final alerts = <GoalAlert>[];
    for (final match in current) {
      final old = previous[match.id];
      if (old == null) continue;
      final involvesFavorite = favoriteTeamIds.contains(match.home.team.id) ||
          favoriteTeamIds.contains(match.away.team.id);
      final homeName = match.home.team.displayName;
      final awayName = match.away.team.displayName;
      final scoreLine =
          '$homeName ${match.home.score ?? 0} - ${match.away.score ?? 0} $awayName';

      final homeGoals = (match.home.score ?? 0) > old.homeScore;
      final awayGoals = (match.away.score ?? 0) > old.awayScore;
      if ((homeGoals || awayGoals) &&
          settings.goalAlerts &&
          (!settings.favoriteOnly || involvesFavorite)) {
        alerts.add(GoalAlert(
          kind: 'goal',
          match: match,
          title: 'GOL!',
          message: '$scoreLine (${match.league.name})',
        ));
      }

      if (settings.kickoffAlerts && involvesFavorite) {
        if (old.state == 'pre' && match.statusState == 'in') {
          alerts.add(GoalAlert(
            kind: 'kickoff',
            match: match,
            title: 'Maç başladı',
            message: '$homeName - $awayName (${match.league.name})',
          ));
        } else if (old.state == 'in' && match.statusState == 'post') {
          alerts.add(GoalAlert(
            kind: 'fulltime',
            match: match,
            title: 'Maç bitti',
            message: '$scoreLine (${match.league.name})',
          ));
        }
      }
    }
    return alerts;
  }

  void _processAlerts(List<MatchEvent> fetched) {
    final favoriteIds = favorites.map((f) => f.id).toSet();
    final alerts = detectAlerts(_snapshot, fetched, settings, favoriteIds);
    // Anlık görüntüyü güncelle
    for (final match in fetched) {
      _snapshot[match.id] = match.snapshot;
    }
    if (!_snapshotInitialized) {
      _snapshotInitialized = true;
      return;
    }
    for (final alert in alerts) {
      final event = AlertEvent(
        id: '${DateTime.now().microsecondsSinceEpoch}-${alert.match.id}-${alert.kind}',
        kind: alert.kind,
        title: alert.title,
        message: alert.message,
        time: DateTime.now(),
      );
      alertHistory.insert(0, event);
      if (settings.notificationsEnabled) {
        _bridge.notify(alert.title, alert.message);
      }
    }
    if (alerts.isNotEmpty) {
      if (alertHistory.length > _maxAlerts) {
        alertHistory.removeRange(_maxAlerts, alertHistory.length);
      }
      _save();
    }
  }

  // ------------------------------------------------------------------
  // Maçlar
  // ------------------------------------------------------------------

  Future<void> refreshMatches({bool silent = false}) async {
    if (!silent) {
      isLoadingMatches = true;
      matchesError = null;
      notifyListeners();
    }
    try {
      final futures = kLeagues.map((league) async {
        try {
          return await _api.fetchScoreboard(league, selectedDate);
        } catch (_) {
          return <MatchEvent>[];
        }
      });
      final results = await Future.wait(futures);
      final all = results.expand((list) => list).toList();
      all.sort((a, b) {
        final byLeague = kLeagues
            .indexWhere((l) => l.code == a.league.code)
            .compareTo(kLeagues.indexWhere((l) => l.code == b.league.code));
        if (byLeague != 0) return byLeague;
        return a.date.compareTo(b.date);
      });
      matches = all;
      lastRefreshAt = DateTime.now();
      if (isSelectedToday) {
        _processAlerts(all);
      }
    } catch (e) {
      if (!silent) {
        matchesError =
            'Maçlar yüklenemedi. İnternet bağlantını kontrol edip tekrar dene.';
      }
    } finally {
      isLoadingMatches = false;
      notifyListeners();
    }
  }

  Future<void> setSelectedDate(DateTime date) async {
    selectedDate = stripTime(date);
    notifyListeners();
    await refreshMatches();
  }

  void setLeagueFilter(String code) {
    leagueFilter = code;
    notifyListeners();
  }

  // ------------------------------------------------------------------
  // Puan durumu / aralık / detay (önbellekli)
  // ------------------------------------------------------------------

  Future<List<StandingRow>> fetchStandings(LeagueDef league) async {
    final cached = _standingsCache[league.code];
    if (cached != null) return cached;
    final rows = await _api.fetchStandings(league);
    _standingsCache[league.code] = rows;
    return rows;
  }

  Future<List<MatchEvent>> fetchLeagueRange(
      LeagueDef league, DateTime start, int days) async {
    final key = '${league.code}|${espnDateParam(stripTime(start))}|$days';
    final cached = _rangeCache[key];
    if (cached != null) return cached;
    final result = await _api.fetchLeagueRange(league, stripTime(start), days);
    _rangeCache[key] = result;
    return result;
  }

  Future<MatchDetail> fetchDetail(MatchEvent match) async {
    final cached = _detailCache[match.id];
    if (cached != null) return cached;
    try {
      final detail = await _api.fetchSummary(match);
      _detailCache[match.id] = detail;
      return detail;
    } catch (_) {
      final fallback = MatchDetail(match: match, incidents: match.incidents);
      _detailCache[match.id] = fallback;
      return fallback;
    }
  }

  /// Favori takımların önümüzdeki 7 gündeki maçları.
  Future<void> refreshUpcomingFavorites() async {
    if (favorites.isEmpty) {
      upcomingFavoriteMatches = [];
      notifyListeners();
      return;
    }
    isLoadingUpcomingFavorites = true;
    notifyListeners();
    try {
      final leagueCodes = favorites.map((f) => f.leagueCode).toSet();
      final favIds = favorites.map((f) => f.id).toSet();
      final all = <MatchEvent>[];
      for (final code in leagueCodes) {
        if (code.isEmpty) continue;
        final league = leagueByCode(code);
        // Önbelleği bayat say: her açılışta taze çek
        _rangeCache.removeWhere((key, _) => key.startsWith('$code|'));
        final range = await fetchLeagueRange(
            league, stripTime(DateTime.now()), 7);
        all.addAll(range.where((m) =>
            favIds.contains(m.home.team.id) ||
            favIds.contains(m.away.team.id)));
      }
      all.sort((a, b) => a.date.compareTo(b.date));
      upcomingFavoriteMatches = all;
    } catch (_) {
      upcomingFavoriteMatches = [];
    } finally {
      isLoadingUpcomingFavorites = false;
      notifyListeners();
    }
  }

  // ------------------------------------------------------------------
  // Favoriler / ayarlar / geçmiş
  // ------------------------------------------------------------------

  void toggleFavorite(TeamRef team, LeagueDef league) {
    final index = favorites.indexWhere((f) => f.id == team.id);
    if (index >= 0) {
      favorites.removeAt(index);
    } else {
      favorites.add(FavoriteTeam.fromTeam(team, league));
    }
    notifyListeners();
    _save();
  }

  bool removeFavorite(String teamId) {
    final before = favorites.length;
    favorites.removeWhere((f) => f.id == teamId);
    if (favorites.length != before) {
      notifyListeners();
      _save();
      return true;
    }
    return false;
  }

  void updateSettings(AppSettings newSettings) {
    settings = newSettings;
    notifyListeners();
    _save();
    _restartPolling();
    if (newSettings.notificationsEnabled) {
      _bridge.requestNotificationPermission();
    }
  }

  void clearAlertHistory() {
    alertHistory.clear();
    notifyListeners();
    _save();
  }

  void clearCaches() {
    _standingsCache.clear();
    _rangeCache.clear();
    _detailCache.clear();
    notifyListeners();
  }
}
