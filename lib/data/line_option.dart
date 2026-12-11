import 'package:flutter/foundation.dart';

import 'route_planner.dart';
import 'station_pick.dart';
import 'train_arrivals.dart';

/// 한 호선을 타고 갈 때: 곧 오는 열차와 도착까지 걸리는 시간.
@immutable
class LineOption {
  const LineOption({required this.legs, required this.trains});

  final List<RideLeg> legs;

  /// 들어오는 열차들. null = 열차 정보를 못 불러옴, 빈 목록 = 30분 안에 없음.
  final List<UpcomingTrain>? trains;

  String get lineName => legs.first.line.apiLineName;

  /// 열차 시간을 모를 때 기다린다고 치는 시간 (분)
  static const double _unknownWait = 5;

  /// 첫 열차까지 기다리는 시간 (분). 모르면 null.
  int? get waitMinutes {
    final trains = this.trains?.where((t) => !t.departed);
    if (trains == null || trains.isEmpty) return null;
    final seconds = trains
        .map((t) => t.seconds)
        .reduce((a, b) => a < b ? a : b);
    return (seconds / 60).ceil();
  }

  bool get noTrains => trains != null && trains!.every((t) => t.departed);

  /// 지금부터 도착역까지 (분): 기다림 + 이동 + 환승
  double get totalMinutes =>
      RoutePlanner.minutesOf(legs) +
      (noTrains ? TrainArrivals.window.inMinutes : waitMinutes ?? _unknownWait);

  /// [from] 에 서는 호선마다 열차를 조회해, 먼저 도착하는 순서로.
  static Future<List<LineOption>> compare(
    StationPick from,
    String destination,
  ) async {
    Future<LineOption?> load(String lineName) async {
      final legs = RoutePlanner.find(
        apiLineName: lineName,
        station: RoutePlanner.nameOn(from.label, lineName)!,
        destination: destination,
      );
      if (legs.isEmpty) return null;
      List<UpcomingTrain>? trains;
      try {
        trains = await TrainArrivals.load(
          legs.first.direction,
          destination: legs.first.to,
        );
      } catch (_) {
        trains = null;
      }
      return LineOption(legs: legs, trains: trains);
    }

    final options = <LineOption>[
      ...(await Future.wait(<Future<LineOption?>>[
        for (final line in from.lines) load(line.apiLineName),
      ])).nonNulls,
    ];
    return options..sort((a, b) => a.totalMinutes.compareTo(b.totalMinutes));
  }
}
