import 'dart:async';
import 'dart:convert';

import 'package:dio/dio.dart';
import 'package:flutter/services.dart';
import 'package:scorebuzz/utils/models/league.dart';
import 'package:scorebuzz/utils/models/match.dart';
import 'package:scorebuzz/utils/models/match_event.dart';
import 'package:scorebuzz/utils/models/match_statistics.dart';
import 'package:scorebuzz/utils/models/player.dart';
import 'package:scorebuzz/utils/models/standing.dart';
import 'package:scorebuzz/utils/models/team.dart';

class ApiResponse<T> {
  final T? data;
  final bool loading;
  final String? error;

  ApiResponse({this.data, this.loading = false, this.error});

  ApiResponse<T> copyWith({T? data, bool? loading, String? error}) {
    return ApiResponse<T>(
      data: data ?? this.data,
      loading: loading ?? this.loading,
      error: error ?? this.error,
    );
  }
}

class ApiService {
  static const String _baseUrl = "https://api.sofascore.com";
  final Dio _dio = Dio(
    BaseOptions(
      baseUrl: _baseUrl,
      headers: {
        'User-Agent':
            'Mozilla/5.0 (Android 14; Mobile; rv:109.0) Gecko/119.0 Firefox/119.0',
        'Content-Type': 'application/json',
      },
    ),
  );

  // Polling management
  final Map<String, Timer> _pollingTimers = {};
  final Map<String, Function> _pollingCallbacks = {};

  ApiService() {
    _dio.interceptors.add(
      InterceptorsWrapper(
        onRequest: (options, handler) {
          return handler.next(options);
        },
        onError: (error, handler) {
          print('API Error: $error');
          return handler.next(error);
        },
      ),
    );
  }

  // ==================== POLLING MANAGEMENT ====================

  void startPolling({
    required String key,
    required Duration interval,
    required Future<void> Function() callback,
  }) {
    stopPolling(key);

    final timer = Timer.periodic(interval, (timer) async {
      try {
        await callback();
      } catch (e) {
        print('Polling error for $key: $e');
      }
    });

    _pollingTimers[key] = timer;
  }

  void stopPolling(String key) {
    _pollingTimers[key]?.cancel();
    _pollingTimers.remove(key);
  }

  void stopAllPolling() {
    _pollingTimers.forEach((key, timer) {
      timer.cancel();
    });
    _pollingTimers.clear();
  }

  // ==================== LEAGUES ====================

  Future<List<League>> getLeagues() async {
    try {
      String jsonString = await rootBundle.loadString('assets/leagues.json');
      final Map<String, dynamic> jsonData = json.decode(jsonString);
      List<dynamic> leaguesData = jsonData['leagues'];

      return leaguesData.map((league) {
        return League(
          id: league['id'],
          name: league['name'],
          image: league['logo'] ?? '',
          country: league['country'] ?? 'Unknown',
          countryFlag: league['countryFlag'] ?? '',
        );
      }).toList();
    } catch (e) {
      throw Exception("Error loading leagues from JSON: $e");
    }
  }

  // ==================== TEAMS ====================

  Future<List<Team>> getPremierLeagueTeams() async {
    try {
      final currentSeasonId = await _getCurrentSeasonId(
        17,
      ); // Premier League ID
      final response = await _dio.get(
        '/mobile/v4/unique-tournament/17/season/$currentSeasonId/events',
      );
      List<dynamic> eventsData = response.data['tournaments'][0]['events'];

      Set<Team> teams = {};

      for (var event in eventsData) {
        var homeTeam = event['homeTeam'];
        var awayTeam = event['awayTeam'];

        teams.add(
          Team(
            id: homeTeam['id'],
            name: homeTeam['name'],
            image: _getTeamLogoUrl(homeTeam['id']),
          ),
        );

        teams.add(
          Team(
            id: awayTeam['id'],
            name: awayTeam['name'],
            image: _getTeamLogoUrl(awayTeam['id']),
          ),
        );
      }

      return teams.toList();
    } catch (e) {
      throw Exception("Error fetching Premier League teams: $e");
    }
  }

  // ==================== STANDINGS ====================

  Future<List<Standing>> getStandings(int leagueId) async {
    try {
      final currentSeasonId = await _getCurrentSeasonId(leagueId);
      final standingsResponse = await _dio.get(
        '/mobile/v4/unique-tournament/$leagueId/season/$currentSeasonId/standings',
      );

      List<dynamic> tableRows = standingsResponse.data['tableRows'];

      return tableRows.map((row) {
        var team = row['team'];
        var totalFields = row['totalFields'];

        return Standing(
          id: team['id'],
          position: int.parse(row['position']),
          team: team['name'],
          crest: _getTeamLogoUrl(team['id']),
          played: int.parse(totalFields['matchesTotal']),
          won: int.parse(totalFields['winsTotal']),
          drawn: int.parse(totalFields['drawsTotal']),
          lost: int.parse(totalFields['lossesTotal']),
          goalDifference: _parseGoalDifference(
            totalFields['scoreDiffFormattedTotal'],
          ),
          points: int.parse(totalFields['pointsTotal']),
        );
      }).toList();
    } catch (e) {
      throw Exception("Error fetching standings: $e");
    }
  }

  // ==================== MATCHES/FIXTURES ====================

  Future<List<Match>> getDateFixtures(String date) async {
    try {
      final formattedDate = _formatDateForApi(date);
      final response = await _dio.get(
        '/api/v1/sport/football/scheduled-events/$formattedDate',
      );
      List<dynamic> eventsData = response.data['events'];

      List<Match> matches = eventsData.map((event) {
        return _mapEventToMatch(event);
      }).toList();

      // Fetch odds for each match
      for (var match in matches) {
        /*try {
          final odds = await _getMatchOdds(match.id);
          if (odds != null) {
            match.homeScore = odds['home'];
            match.awayScore = odds['away'];
          }
        } catch (e) {
          print("Error fetching odds for match ${match.id}: $e");
        }*/
        match.homeScore = 0.0;
        match.awayScore = 0.0;
      }

      return matches;
    } catch (e) {
      throw Exception("Error fetching matches with odds: $e");
    }
  }

  Future<List<Match>> getLiveMatches() async {
    try {
      final response = await _dio.get('/api/v1/sport/football/events/live');
      List<dynamic> eventsData = response.data['events'];

      return eventsData.map((event) {
        return _mapEventToMatch(event);
      }).toList();
    } catch (e) {
      throw Exception("Error fetching live matches: $e");
    }
  }

  Future<ApiResponse<List<Match>>> getLiveMatchesWithState() async {
    try {
      final matches = await getLiveMatches();
      return ApiResponse(data: matches);
    } catch (e) {
      return ApiResponse(error: e.toString());
    }
  }

  // ==================== HEAD TO HEAD ====================

  Future<List<Match>> getHeadToHeadMatches(int fixtureId) async {
    try {
      final response = await _dio.get('/mobile/v4/event/$fixtureId/head2head');
      List<dynamic> tournaments = response.data['tournaments'];

      List<Match> matches = [];

      for (var tournament in tournaments) {
        for (var event in tournament['events']) {
          matches.add(_mapEventToMatch(event));
        }
      }

      return matches.take(6).toList();
    } catch (e) {
      throw Exception("Error fetching head-to-head matches: $e");
    }
  }

  // ==================== LINEUPS ====================

  Future<List<Player>> getLineups(int fixtureId) async {
    try {
      final response = await _dio.get('/mobile/v4/event/$fixtureId/lineups');
      List<Player> players = [];

      // Predefined positions for two teams
      final List<Offset> firstTeamPositions = [
        Offset(0.5, 0.07),
        Offset(0.1, 0.2),
        Offset(0.4, 0.2),
        Offset(0.6, 0.2),
        Offset(0.9, 0.2),
        Offset(0.2, 0.35),
        Offset(0.4, 0.35),
        Offset(0.6, 0.35),
        Offset(0.8, 0.35),
        Offset(0.4, 0.45),
        Offset(0.6, 0.45),
      ];

      final List<Offset> secondTeamPositions = [
        Offset(0.5, 0.95),
        Offset(0.1, 0.8),
        Offset(0.4, 0.8),
        Offset(0.6, 0.8),
        Offset(0.9, 0.8),
        Offset(0.2, 0.65),
        Offset(0.4, 0.65),
        Offset(0.6, 0.65),
        Offset(0.8, 0.65),
        Offset(0.35, 0.55),
        Offset(0.6, 0.55),
      ];

      int firstTeamIndex = 0, secondTeamIndex = 0;
      Team? firstTeam, secondTeam;

      // Process home team lineup
      if (response.data['home'] != null) {
        for (var playerData in response.data['home']) {
          if (!playerData['substitute']) {
            var player = playerData['player'];
            var teamData = _extractTeamFromLineup(playerData, true);

            Team team = Team(
              id: teamData['id'],
              name: teamData['name'],
              image: _getTeamLogoUrl(teamData['id']),
            );

            if (firstTeam == null) firstTeam = team;

            players.add(
              _mapPlayerData(
                playerData: playerData,
                player: player,
                team: team,
                positions: firstTeamPositions,
                index: firstTeamIndex,
                isHome: true,
              ),
            );

            firstTeamIndex++;
          }
        }
      }

      // Process away team lineup
      if (response.data['away'] != null) {
        for (var playerData in response.data['away']) {
          if (!playerData['substitute']) {
            var player = playerData['player'];
            var teamData = _extractTeamFromLineup(playerData, false);

            Team team = Team(
              id: teamData['id'],
              name: teamData['name'],
              image: _getTeamLogoUrl(teamData['id']),
            );

            if (secondTeam == null) secondTeam = team;

            players.add(
              _mapPlayerData(
                playerData: playerData,
                player: player,
                team: team,
                positions: secondTeamPositions,
                index: secondTeamIndex,
                isHome: false,
              ),
            );

            secondTeamIndex++;
          }
        }
      }

      return players;
    } catch (e) {
      throw Exception("Error fetching lineups: $e");
    }
  }

  // ==================== STATISTICS ====================

  Future<List<MatchStatistics>> getMatchStatistics(int fixtureId) async {
    try {
      final response = await _dio.get('/mobile/v4/event/$fixtureId/statistics');

      if (response.data == null || response.data['periods'] == null) {
        throw Exception("No statistics data found for fixture $fixtureId");
      }

      List<dynamic> periodsData = response.data['periods'];
      if (periodsData.isEmpty) {
        throw Exception("No statistics data found for fixture $fixtureId");
      }

      List<dynamic> groups = periodsData[0]['groups'];
      List<MatchStatistics> matchStats = [];

      for (var group in groups) {
        for (var statItem in group['statisticsItems']) {
          matchStats.add(
            MatchStatistics(
              type: statItem['name'],
              home: statItem['homeValue'],
              away: statItem['awayValue'],
            ),
          );
        }
      }

      return matchStats;
    } catch (e) {
      throw Exception("Error fetching match statistics: $e");
    }
  }

  // ==================== MATCH EVENTS/INCIDENTS ====================

  Future<List<MatchEvent>> getMatchSummary(int fixtureId) async {
    try {
      final response = await _dio.get('/api/v1/event/$fixtureId/incidents');
      List<dynamic> incidentsData = response.data['incidents'];

      return incidentsData
          .where(
            (incident) =>
                incident['incidentType'] == 'goal' ||
                incident['incidentType'] == 'card' ||
                incident['incidentType'] == 'substitution',
          )
          .map((incident) {
            return MatchEvent(
              time: incident['time']?.toString() ?? '0',
              teamId: incident['isHome'] == true
                  ? _extractHomeTeamId(incident)
                  : _extractAwayTeamId(incident),
              playerName: incident['player'] != null
                  ? incident['player']['name']
                  : '',
              eventType: _mapIncidentType(incident['incidentType']),
              eventDetail: _getEventDetail(incident),
              assistPlayer: incident['assist1'] != null
                  ? incident['assist1']['name']
                  : '',
            );
          })
          .toList();
    } catch (e) {
      throw Exception("Error fetching match summary: $e");
    }
  }

  // ==================== MATCH DETAILS ====================

  Future<Map<String, dynamic>?> getMatchDetails(int fixtureId) async {
    try {
      final response = await _dio.get('/mobile/v4/event/$fixtureId/details');
      return response.data;
    } catch (e) {
      print("Error fetching match details: $e");
      return null;
    }
  }

  // ==================== HELPER METHODS ====================

  Match _mapEventToMatch(Map<String, dynamic> event) {
    League league = League(
      id: event['tournament']['uniqueTournament']['id'],
      name: event['tournament']['uniqueTournament']['name'],
      image: _getTournamentLogoUrl(
        event['tournament']['uniqueTournament']['id'],
      ),
      country: event['tournament']['category']['name'],
      countryFlag: event['tournament']['category']['flag'] ?? '',
    );

    Team home = Team(
      id: event['homeTeam']['id'],
      name: event['homeTeam']['name'],
      image: _getTeamLogoUrl(event['homeTeam']['id']),
    );

    Team away = Team(
      id: event['awayTeam']['id'],
      name: event['awayTeam']['name'],
      image: _getTeamLogoUrl(event['awayTeam']['id']),
    );

    return Match(
      league: league,
      id: event['id'],
      home: home,
      away: away,
      homeScore: event['homeScore']['current']?.toDouble(),
      awayScore: event['awayScore']['current']?.toDouble(),
      date: DateTime.fromMillisecondsSinceEpoch(
        event['startTimestamp'] * 1000,
      ).toIso8601String(),
      elapsed: _calculateElapsedTime(
        event['startTimestamp'],
        event['time']?['currentPeriodStartTimestamp'],
      ),
      status:
          event['status']['type'], //_getShortStatus(event['status']['type']),
      statusDescription: event['status']['description'],
      halftimeScore:
          event['homeScore']['period1'] != null &&
              event['awayScore']['period1'] != null
          ? '${event['homeScore']['period1']}-${event['awayScore']['period1']}'
          : null,
      extra: event['status']['type'],
    );
  }

  Player _mapPlayerData({
    required Map<String, dynamic> playerData,
    required Map<String, dynamic> player,
    required Team team,
    required List<Offset> positions,
    required int index,
    required bool isHome,
  }) {
    Offset gridOffset = index < positions.length
        ? positions[index]
        : Offset.zero;

    return Player(
      name: _formatPlayerName(player['name']),
      position: playerData['positionName'] ?? player['position'] ?? '',
      shirtNumber: _parseShirtNumber(
        playerData['jerseyNumber'] ??
            playerData['shirtNumber'] ??
            player['number'] ??
            player['shirtNumber'],
      ),
      team: team,
      grid: gridOffset,
    );
  }

  // Helper method to safely parse shirt number
  int _parseShirtNumber(dynamic numberValue) {
    if (numberValue == null) return 0;

    try {
      if (numberValue is int) return numberValue;
      if (numberValue is String) {
        return int.tryParse(numberValue) ?? 0;
      }
      return 0;
    } catch (e) {
      return 0;
    }
  }

  Future<Map<String, double>?> _getMatchOdds(int fixtureId) async {
    try {
      final response = await _dio.get('/mobile/v4/event/$fixtureId/odds');
      var oddsData = response.data;

      var fullTimeOdds = oddsData['odds']?.firstWhere(
        (odd) => odd['name'] == 'Full time',
        orElse: () => null,
      );

      if (fullTimeOdds != null && fullTimeOdds['regular'] != null) {
        var regularOdds = fullTimeOdds['regular'][0]['odds'];
        var homeOdd = regularOdds.firstWhere(
          (odd) => odd['choice'] == '1',
          orElse: () => null,
        );
        var awayOdd = regularOdds.firstWhere(
          (odd) => odd['choice'] == '2',
          orElse: () => null,
        );

        return {
          'home': double.tryParse(homeOdd?['decimalValue'] ?? '') ?? 0.0,
          'away': double.tryParse(awayOdd?['decimalValue'] ?? '') ?? 0.0,
        };
      }
    } catch (e) {
      print("Error fetching odds: $e");
    }
    return null;
  }

  Future<int> _getCurrentSeasonId(int tournamentId) async {
    try {
      final response = await _dio.get(
        '/mobile/v4/unique-tournament/$tournamentId/seasons',
      );
      final seasons = response.data['seasons'] as List;

      // Find current/active season
      final currentSeason = seasons.firstWhere(
        (season) => season['active'] == true,
        orElse: () => seasons.firstWhere(
          (season) => season['year']?.contains('25/26') == true,
          orElse: () => seasons.first,
        ),
      );

      return currentSeason['id'];
    } catch (e) {
      // Fallback to known season IDs based on tournament
      switch (tournamentId) {
        case 17: // Premier League
          return 76986;
        case 155: // Argentine League
          return 77826;
        default:
          return 76986;
      }
    }
  }

  // ==================== UTILITY METHODS ====================

  String _formatDateForApi(String date) {
    return date.replaceAll('/', '-');
  }

  String _getTeamLogoUrl(int teamId) {
    return 'https://api.sofascore.com/api/v1/team/$teamId/image';
  }

  String _getTournamentLogoUrl(int tournamentId) {
    return 'https://api.sofascore.com/api/v1/unique-tournament/$tournamentId/image';
  }

  int _parseGoalDifference(String diff) {
    try {
      return int.parse(diff.replaceAll('+', ''));
    } catch (e) {
      return 0;
    }
  }

  int? _calculateElapsedTime(
    int startTimestamp,
    int? currentPeriodStartTimestamp,
  ) {
    if (currentPeriodStartTimestamp == null) return null;
    final now = DateTime.now().millisecondsSinceEpoch ~/ 1000;
    return (now - currentPeriodStartTimestamp) ~/ 60;
  }

  String _getShortStatus(Map<String, dynamic> status) {
    switch (status['code']) {
      case 0:
        return 'NS';
      case 100:
        return 'FT';
      case 60:
        return 'HT';
      case 70:
        return 'ET';
      default:
        return status['type'] == 'inprogress' ? 'LIVE' : 'NS';
    }
  }

  String _formatPlayerName(String name) {
    List<String> nameParts = name.split(" ");
    if (nameParts.length > 1) {
      return "${nameParts.first[0]}. ${nameParts.last}";
    }
    return name;
  }

  Map<String, dynamic> _extractTeamFromLineup(
    Map<String, dynamic> playerData,
    bool isHome,
  ) {
    return {
      'id': playerData['teamId'] ?? (isHome ? 1 : 2),
      'name': playerData['teamName'] ?? (isHome ? 'Home Team' : 'Away Team'),
    };
  }

  int _extractHomeTeamId(Map<String, dynamic> incident) {
    return incident['isHome'] == true ? 1 : 2;
  }

  int _extractAwayTeamId(Map<String, dynamic> incident) {
    return incident['isHome'] == true ? 2 : 1;
  }

  String _mapIncidentType(String incidentType) {
    switch (incidentType) {
      case 'goal':
        return 'Goal';
      case 'card':
        return 'Card';
      case 'substitution':
        return 'Substitution';
      default:
        return 'Unknown';
    }
  }

  String _getEventDetail(Map<String, dynamic> incident) {
    switch (incident['incidentType']) {
      case 'goal':
        return 'Goal';
      case 'card':
        return incident['reason'] ?? 'Foul';
      case 'substitution':
        return 'Substitution';
      default:
        return '';
    }
  }

  // ==================== LEAGUE EXTRACTION (Like React) ====================

  List<League> extractLeaguesFromMatches(List<Match> matches) {
    final leagueMap = <int, League>{};

    for (var match in matches) {
      if (!leagueMap.containsKey(match.league.id)) {
        leagueMap[match.league.id] = match.league;
      }
    }

    return leagueMap.values.toList();
  }

  // Cleanup
  void dispose() {
    stopAllPolling();
  }
}
