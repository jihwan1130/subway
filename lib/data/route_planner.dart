import 'dart:collection';

import 'package:flutter/foundation.dart';

import 'boarding_direction.dart';
import 'nearby_stations.dart';
import 'seoul_subway.dart';
import 'station_coords.dart';

/// 갈아타지 않고 한 열차로 가는 구간.
@immutable
class RideLeg {
  const RideLeg({
    required this.line,
    required this.from,
    required this.to,
    required this.forward,
  });

  /// 이 구간을 다니는 계통 (지선 포함)
  final SubwayLine line;
  final String from;
  final String to;

  /// 역 번호가 커지는 방향이면 true
  final bool forward;

  int get stops {
    final n = line.stations.length;
    final diff = (line.indexOf(to) - line.indexOf(from)) * (forward ? 1 : -1);
    return line.isLoop ? ((diff % n) + n) % n : diff;
  }

  /// 타서 바로 다음에 서는 역
  String get nextStation {
    final n = line.stations.length;
    final raw = line.indexOf(from) + (forward ? 1 : -1);
    return line.stations[((raw % n) + n) % n];
  }

  /// 타는 역과 내리는 역 사이에 지나는 역들
  List<String> get between {
    final n = line.stations.length;
    final start = line.indexOf(from);
    return <String>[
      for (var k = 1; k < stops; k++)
        line.stations[((start + (forward ? k : -k)) % n + n) % n],
    ];
  }

  String get label => '$from → $to';

  BoardingDirection get direction => BoardingDirection(
    line: line,
    station: from,
    nextStation: nextStation,
    forward: forward,
  );

  /// 순환선에서 반대로 도는 구간. 반대로 갈 수 없으면 null.
  RideLeg? get reversed => line.isLoop && !line.oneWay
      ? RideLeg(line: line, from: from, to: to, forward: !forward)
      : null;

  RideLeg withDestination(String station) =>
      RideLeg(line: line, from: from, to: station, forward: forward);
}

/// 현재 역에서 도착역까지: 한 번에 가거나, 갈아타며 여러 구간으로 간다.
class RoutePlanner {
  RoutePlanner._();

  /// 갈아타는 데 걸리는 시간으로 치는 값 (분): 걷기 + 다음 열차 기다리기.
  /// 5분 정도로 낮추면 몇 분 아끼려고 서너 번 갈아타는 길이 나온다.
  static const double _transferMinutes = 10;

  /// 고를 수 있는 모든 도착역 이름 (ㄱㄴㄷ 순). 환승역은 한 번만 나온다.
  static final List<String> destinations = () {
    final names = <String, String>{};
    for (final line in SeoulSubway.all) {
      for (final s in line.stations) {
        final key = SeoulSubway.stationKey(s, line.apiLineName);
        // 총신대입구(이수)처럼 이름이 둘이면 먼저 나온(긴) 이름, 동명이역은 구분 이름.
        names.putIfAbsent(key, () => key.startsWith('$s(') ? key : s);
      }
    }
    return names.values.toList()..sort();
  }();

  /// [destinations] 이름이나 역 이름을 같은 역끼리 같은 값으로 바꾼다.
  static String keyOf(String name, [String apiLineName = '']) =>
      SeoulSubway.stationKey(name, apiLineName);

  /// [apiLineName] 의 [station] 을 [destinations] 에 있는 이름으로 바꾼다.
  static String labelOf(String station, String apiLineName) {
    final key = keyOf(station, apiLineName);
    return destinations.firstWhere((d) => keyOf(d) == key, orElse: () => key);
  }

  static String _keyAt(SubwayLine line, int i) =>
      keyOf(line.stations[i], line.apiLineName);

  static int? _next(SubwayLine line, int i, bool forward) {
    final n = line.stations.length;
    if (!forward && line.oneWay) return null;
    final j = i + (forward ? 1 : -1);
    if (line.isLoop) return ((j % n) + n) % n;
    return j < 0 || j >= n ? null : j;
  }

  /// 역 사이 이동 시간 어림 (분): 정차 + 거리
  static double _minutes(SubwayLine line, int a, int b) {
    final p = stationCoords['${line.id}|${line.stations[a]}'];
    final q = stationCoords['${line.id}|${line.stations[b]}'];
    if (p == null || q == null) return 2;
    final meters = NearbyStations.distanceMeters(p.$1, p.$2, q.$1, q.$2);
    return 0.7 + meters / 1000 * 1.1;
  }

  /// [apiLineName] 의 [station] 에서 타서 [destination] 까지 가는 구간들.
  ///
  /// 첫 구간은 반드시 지금 고른 호선이다 (이미 그 승강장에 있으므로).
  /// 그 호선으로 한 번에 갈 수 있으면 갈아타지 않는다. 길이 없으면 빈 목록.
  static List<RideLeg> find({
    required String apiLineName,
    required String station,
    required String destination,
  }) {
    final target = keyOf(destination);
    if (keyOf(station, apiLineName) == target) return const <RideLeg>[];
    final direct = _direct(apiLineName, station, target);
    return direct == null
        ? _withTransfers(apiLineName, station, target)
        : <RideLeg>[direct];
  }

  /// [station] ([destinations] 의 이름) 에 서는 호선을 모두 견주어 가장 빠른 길.
  static List<RideLeg> best({
    required String station,
    required String destination,
  }) {
    var out = const <RideLeg>[];
    var least = double.infinity;
    for (final line in SeoulSubway.linesAt(station, '')) {
      final legs = find(
        apiLineName: line.apiLineName,
        station: nameOn(station, line.apiLineName)!,
        destination: destination,
      );
      if (legs.isEmpty) continue;
      final value = minutesOf(legs);
      if (value < least) {
        least = value;
        out = legs;
      }
    }
    return out;
  }

  /// [station] ([destinations] 의 이름) 을 [apiLineName] 에서 부르는 이름.
  static String? nameOn(String station, String apiLineName) {
    final key = keyOf(station);
    for (final line in SeoulSubway.all) {
      if (line.apiLineName != apiLineName) continue;
      for (var i = 0; i < line.stations.length; i++) {
        if (_keyAt(line, i) == key) return line.stations[i];
      }
    }
    return null;
  }

  /// [line] 의 이웃한 두 역 사이를 가는 시간 어림 (분)
  static double hopMinutes(SubwayLine line, int from, int to) =>
      _minutes(line, from, to);

  /// 전체 이동 시간 어림 (분): 달리는 시간 + 갈아타는 시간
  static double minutesOf(List<RideLeg> legs) {
    var total = _transferMinutes * (legs.length - 1);
    for (final leg in legs) {
      var i = leg.line.indexOf(leg.from);
      for (var k = 0; k < leg.stops; k++) {
        final next = _next(leg.line, i, leg.forward)!;
        total += _minutes(leg.line, i, next);
        i = next;
      }
    }
    return total;
  }

  static RideLeg? _direct(String apiLineName, String station, String target) {
    RideLeg? best;
    for (final line in SeoulSubway.all) {
      if (line.apiLineName != apiLineName) continue;
      final from = line.indexOf(station);
      if (from < 0) continue;
      for (var to = 0; to < line.stations.length; to++) {
        if (_keyAt(line, to) != target) continue;
        for (final forward in <bool>[true, false]) {
          if (_next(line, from, forward) == null) continue;
          final leg = RideLeg(
            line: line,
            from: station,
            to: line.stations[to],
            forward: forward,
          );
          if (leg.stops <= 0) continue;
          if (best == null || leg.stops < best.stops) best = leg;
        }
      }
    }
    return best;
  }

  /// 같은 역에 서는 (계통 번호, 역 번호)들
  static final Map<String, List<(int, int)>> _platforms = () {
    final out = <String, List<(int, int)>>{};
    for (var l = 0; l < SeoulSubway.all.length; l++) {
      final line = SeoulSubway.all[l];
      for (var i = 0; i < line.stations.length; i++) {
        out.putIfAbsent(_keyAt(line, i), () => <(int, int)>[]).add((l, i));
      }
    }
    return out;
  }();

  static List<RideLeg> _withTransfers(
    String apiLineName,
    String station,
    String target,
  ) => _search(<(int, int), double>{
    for (var l = 0; l < SeoulSubway.all.length; l++)
      if (SeoulSubway.all[l].apiLineName == apiLineName &&
          SeoulSubway.all[l].indexOf(station) >= 0)
        (l, SeoulSubway.all[l].indexOf(station)): 0,
  }, target);

  /// 이미 열차에 탄 채로 [destination] 까지 가는 길.
  ///
  /// [riding] 은 지금 열차(계통·방향), [passed] 는 탄 역에서 몇 정거장 왔는지,
  /// [lastStep] 은 이 열차가 탄 역에서 몇 정거장까지 가는지.
  /// 첫 구간은 항상 지금 열차이고, 앞으로 설 역에서만 내린다. 길이 없으면 빈 목록.
  /// 급행이면 [stopsAt] 으로 서는 역을 알려준다.
  static List<RideLeg> onboard({
    required RideLeg riding,
    required int passed,
    required int lastStep,
    required String destination,
    bool Function(String station)? stopsAt,
  }) {
    final line = riding.line;
    final target = keyOf(destination);
    final seeds = <(int, int), double>{};
    RideLeg? direct;
    var directMinutes = double.infinity;
    var minutes = 0.0;
    var i = line.indexOf(riding.from);
    for (var step = 1; step <= lastStep; step++) {
      final next = _next(line, i, riding.forward);
      if (next == null) break;
      if (step > passed) minutes += _minutes(line, i, next);
      i = next;
      if (step <= passed) continue;
      if (stopsAt != null && !stopsAt(line.stations[i])) continue;
      final key = _keyAt(line, i);
      if (key == target) {
        direct = riding.withDestination(line.stations[i]);
        directMinutes = minutes;
        break;
      }
      for (final platform in _platforms[key]!) {
        final value = minutes + _transferMinutes;
        if (value < (seeds[platform] ?? double.infinity)) {
          seeds[platform] = value;
        }
      }
    }
    // 이 열차가 서는 역이면 그대로 간다. 순환선에서 한참 돌 때만 다른 길과 견준다.
    if (direct != null &&
        (!line.isLoop || direct.stops - passed <= line.stations.length ~/ 2)) {
      return <RideLeg>[direct];
    }
    final rest = _search(seeds, target);
    if (rest.isEmpty) return <RideLeg>[?direct];
    final key = keyOf(rest.first.from, rest.first.line.apiLineName);
    final alight = line.stations.firstWhere(
      (s) => keyOf(s, line.apiLineName) == key,
    );
    final first = riding.withDestination(alight);
    final total =
        minutesOf(<RideLeg>[first, ...rest]) -
        minutesOf(<RideLeg>[first]) +
        _ridden(first, passed);
    if (direct != null && directMinutes <= total) return <RideLeg>[direct];
    return <RideLeg>[first, ...rest];
  }

  /// [leg] 에서 [passed] 정거장을 지나온 뒤 남은 이동 시간 (분)
  static double _ridden(RideLeg leg, int passed) {
    var total = 0.0;
    var i = leg.line.indexOf(leg.from);
    for (var k = 0; k < leg.stops; k++) {
      final next = _next(leg.line, i, leg.forward)!;
      if (k >= passed) total += _minutes(leg.line, i, next);
      i = next;
    }
    return total;
  }

  /// 다익스트라. 상태 = (계통, 역, 방향). 갈아타기에는 [_transferMinutes] 를 더한다.
  /// [seeds] 는 출발할 수 있는 승강장 (계통, 역) 과 거기까지 이미 든 시간.
  static List<RideLeg> _search(Map<(int, int), double> seeds, String target) {
    const stride = 1000;
    int id(int line, int i, bool forward) =>
        (line * stride + i) * 2 + (forward ? 1 : 0);
    final cost = <int, double>{};
    final previous = <int, int>{};
    final done = <int>{};
    final queue = SplayTreeSet<(double, int)>((a, b) {
      final c = a.$1.compareTo(b.$1);
      return c != 0 ? c : a.$2.compareTo(b.$2);
    });
    void relax(int state, double value, int? from) {
      final old = cost[state];
      if (old != null && old <= value) return;
      if (old != null) queue.remove((old, state));
      cost[state] = value;
      if (from != null) previous[state] = from;
      queue.add((value, state));
    }

    for (final MapEntry(:key, :value) in seeds.entries) {
      relax(id(key.$1, key.$2, true), value, null);
      relax(id(key.$1, key.$2, false), value, null);
    }

    int? end;
    while (queue.isNotEmpty) {
      final (value, state) = queue.first;
      queue.remove(queue.first);
      if (!done.add(state)) continue;
      final forward = state.isOdd;
      final l = state ~/ 2 ~/ stride;
      final i = state ~/ 2 % stride;
      final line = SeoulSubway.all[l];
      final key = _keyAt(line, i);
      if (key == target) {
        end = state;
        break;
      }
      final next = _next(line, i, forward);
      if (next != null) {
        relax(id(l, next, forward), value + _minutes(line, i, next), state);
      }
      // 출발 승강장에서는 갈아타지 않는다: 이미 탈 호선을 정하고 왔다.
      if (previous[state] == null) continue;
      for (final (l2, i2) in _platforms[key]!) {
        for (final f2 in <bool>[true, false]) {
          relax(id(l2, i2, f2), value + _transferMinutes, state);
        }
      }
    }
    if (end == null) return const <RideLeg>[];

    final states = <int>[end];
    while (previous[states.last] != null) {
      states.add(previous[states.last]!);
    }
    final path = states.reversed.toList();
    final legs = <RideLeg>[];
    var start = 0;
    for (var k = 1; k <= path.length; k++) {
      // 계통이나 방향이 바뀌면 (갈아타면) 한 구간이 끝난다.
      bool sameRide(int a, int b) =>
          a.isOdd == b.isOdd && a ~/ 2 ~/ stride == b ~/ 2 ~/ stride;
      if (k < path.length && sameRide(path[k - 1], path[k])) continue;
      final line = SeoulSubway.all[path[start] ~/ 2 ~/ stride];
      if (k - 1 > start) {
        legs.add(
          RideLeg(
            line: line,
            from: line.stations[path[start] ~/ 2 % stride],
            to: line.stations[path[k - 1] ~/ 2 % stride],
            forward: path[start].isOdd,
          ),
        );
      }
      start = k;
    }
    return legs;
  }
}
