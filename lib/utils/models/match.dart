import 'package:scorebuzz/utils/models/league.dart';
import 'package:scorebuzz/utils/models/team.dart';

class Match {
  final League league;
  final int id;
  final Team home;
  final Team away;
  double? homeScore;
  double? awayScore;
  final String date;
  final int? elapsed;
  final String status;
  final String statusDescription;
  final String? halftimeScore;
  final int? extra; // Extra can be null

  Match({
    required this.league,
    required this.id,
    required this.home,
    required this.away,
    this.homeScore,
    this.awayScore,
    required this.date,
    this.elapsed,
    required this.status,
    required this.statusDescription,
    this.halftimeScore,
    this.extra,
  });
}
