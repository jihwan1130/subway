import 'package:flutter/foundation.dart';

import 'boarding_direction.dart';
import 'express_stops.dart';
import 'seoul_realtime_service.dart';
import 'seoul_subway.dart';
import 'station_names.dart';

/// 탑승역에 이 방향으로 들어오는 열차 한 대.
@immutable
class UpcomingTrain {
  const UpcomingTrain({
    required this.trainNo,
    required this.terminal,
    required this.express,
    required this.etaLabel,
    required this.order,
    this.seconds = 0,
    this.departed = false,
  });

  final String trainNo;

  /// 행선지 (예: '인천', '광운대')
  final String terminal;

  /// 급행·ITX·특급
  final bool express;

  /// '2분 후 도착', '곧 도착', '3정거장 전'
  final String etaLabel;

  /// 정렬용 (작을수록 먼저 온다)
  final int order;

  /// 이 역에 들어오기까지 남은 시간 (초, 어림)
  final int seconds;

  /// 이 역을 막 떠났는지. 방금 올라탄 사람만 고를 수 있다.
  final bool departed;
}

/// 실시간 도착정보에서 '내가 고른 방향'으로 오는 열차만 골라낸다.
class TrainArrivals {
  TrainArrivals._();

  /// 서울 실시간 API 의 subwayId
  static const Map<String, String> lineCodes = <String, String>{
    '1호선': '1001',
    '2호선': '1002',
    '3호선': '1003',
    '4호선': '1004',
    '5호선': '1005',
    '6호선': '1006',
    '7호선': '1007',
    '8호선': '1008',
    '9호선': '1009',
    '경의중앙선': '1063',
    '공항철도': '1065',
    '경춘선': '1067',
    '수인분당선': '1075',
    '신분당선': '1077',
  };

  /// 한 방향에 보여줄 최대 열차 수
  static const int maxTrains = 4;

  /// 이 시간 안에 도착하는 열차만 보여준다
  static const Duration window = Duration(minutes: 30);

  /// 도착 시간이 '몇 번째 전역' 으로만 올 때 한 정거장을 이만큼으로 본다
  static const int _secondsPerStop = 120;

  /// 테스트에서 가짜 도착정보로 바꿔 끼울 수 있다.
  static Future<List<RealtimeArrival>> Function(String station) fetch =
      SeoulRealtimeService.fetchArrivals;

  /// 테스트에서 가짜 열차 위치로 바꿔 끼울 수 있다.
  static Future<List<RealtimePosition>> Function(String apiLineName)
  fetchPositions = SeoulRealtimeService.fetchPositions;

  /// 도착정보로 먼저 찾고, 실패하거나 비어 있으면 실시간 위치정보로 다가오는 열차를 찾는다.
  /// (도착정보 API 는 가끔 응답이 없고, 가까운 열차만 알려준다)
  /// [destination] 을 주면 거기까지 가는 열차만 남긴다.
  static Future<List<UpcomingTrain>> load(
    BoardingDirection direction, {
    String? destination,
  }) async {
    // 도착정보는 몇 분 늦을 때가 있어, 실제 위치로 이미 떠난 열차를 가려낸다.
    final locating = fetchPositions(direction.line.apiLineName)
        .then<List<RealtimePosition>?>((p) => p)
        .catchError((Object _) => null);
    Object? arrivalError;
    var trains = const <UpcomingTrain>[];
    try {
      trains = forDirection(
        await fetch(
          StationNames.forServer(direction.station, direction.line.apiLineName),
        ),
        direction,
        destination: destination,
      );
    } catch (e) {
      arrivalError = e;
    }
    final positions = await locating;
    if (positions == null) {
      if (arrivalError != null) throw arrivalError;
      return trains;
    }
    trains = checkDeparted(
      trains,
      positions,
      direction,
      destination: destination,
    );
    if (trains.any((t) => !t.departed)) return trains;
    return <UpcomingTrain>[
      ...trains,
      ...fromPositions(
        positions,
        direction,
        destination: destination,
      ).where((p) => trains.every((t) => t.trainNo != p.trainNo)),
    ];
  }

  /// 떠난 지 이만큼까지는 '방금 출발' 로 남긴다 (정거장)
  static const int _justLeft = 2;

  /// 실제 위치로 보아 이미 이 역을 떠난 열차를 정리한다.
  /// 방금 떠나 아직 [destination] 전이면 '방금 출발' 로 맨 앞에 두고, 나머지는 뺀다.
  static List<UpcomingTrain> checkDeparted(
    List<UpcomingTrain> trains,
    List<RealtimePosition> positions,
    BoardingDirection direction, {
    String? destination,
  }) {
    final left = <UpcomingTrain>[];
    final coming = <UpcomingTrain>[];
    for (final train in trains) {
      final here = train.trainNo.isEmpty
          ? null
          : positions.where((p) => p.trainNo == train.trainNo).firstOrNull;
      final passed = here == null
          ? null
          : _stopsPast(direction, train.terminal, here.currentStationName);
      if (passed == null || passed < 0 || (passed == 0 && !here!.isDeparted)) {
        coming.add(train);
        continue;
      }
      final ride = destination == null
          ? null
          : _stopsPast(direction, train.terminal, destination);
      if (passed > _justLeft || (ride != null && passed >= ride)) continue;
      left.add(
        UpcomingTrain(
          trainNo: train.trainNo,
          terminal: train.terminal,
          express: train.express,
          etaLabel: '방금 출발',
          order: -1,
          departed: true,
        ),
      );
    }
    return <UpcomingTrain>[...left, ...coming];
  }

  /// 탑승역에서 열차가 가는 쪽으로 [station] 이 몇 정거장 앞인지.
  /// 아직 탑승역에 못 왔으면 음수, 그 노선에 없으면 null.
  static int? _stopsPast(
    BoardingDirection direction,
    String terminal,
    String station,
  ) {
    final line = lineFor(direction, terminal);
    final n = line.stations.length;
    final from = line.indexOf(direction.station);
    final at = _indexIn(line, station);
    if (from < 0 || at < 0) return null;
    if (line.isLoop) {
      final steps = (((at - from) * (direction.forward ? 1 : -1)) % n + n) % n;
      return steps > n ~/ 2 ? steps - n : steps;
    }
    final end = _indexIn(line, terminal);
    final forward = end < 0 || end == from ? direction.forward : end > from;
    return (at - from) * (forward ? 1 : -1);
  }

  /// 급행이면 타는 역과 내리는 역에 모두 서는지
  static bool _stopsFor(
    BoardingDirection direction,
    String terminal,
    bool express,
    String? destination,
  ) {
    if (!express) return true;
    final line = direction.line;
    return ExpressStops.stopsAt(line, direction.station, terminal) &&
        (destination == null ||
            ExpressStops.stopsAt(line, destination, terminal));
  }

  /// [terminal] 행 열차가 [destination] 까지 가는지. 행선지를 모르면 간다고 본다.
  /// 순환선은 행선지(성수 등)가 종착이 아닐 수 있어 거르지 않는다.
  static bool reaches(
    BoardingDirection direction,
    String terminal,
    String destination,
  ) {
    final line = lineFor(direction, terminal);
    final to = line.indexOf(destination);
    if (to < 0) return false;
    final from = line.indexOf(direction.station);
    final end = _indexIn(line, terminal);
    if (line.isLoop || from < 0 || end < 0) return true;
    return end > from ? to > from && to <= end : to < from && to >= end;
  }

  static String _plain(String name) => StationNames.plain(
    name
        .replaceAll(RegExp(r'\(.*?\)'), '')
        .replaceAll(RegExp(r'(행|종착)$'), '')
        .trim(),
  );

  static int _indexIn(SubwayLine line, String name) =>
      StationNames.indexOn(line, name);

  /// '광운대행 - 서울방면 (급행)' 이 [nextStation] 쪽으로 가는 열차인지
  static bool _goesTo(String directionLabel, String nextStation) {
    final label = directionLabel.replaceAll(' ', '');
    final m = RegExp(r'-(.+)방면').firstMatch(label);
    if (m == null) return label.contains('$nextStation방면');
    return StationNames.same(m.group(1)!, nextStation);
  }

  /// 실시간 위치정보에서 탑승역으로 '이 방향' 으로 다가오는 열차를 찾는다.
  /// 몇 정거장 전인지로 도착 시간을 어림한다 (한 정거장 약 2분).
  static List<UpcomingTrain> fromPositions(
    List<RealtimePosition> positions,
    BoardingDirection direction, {
    String? destination,
  }) {
    final family =
        SeoulSubway.all
            .where(
              (l) =>
                  l.apiLineName == direction.line.apiLineName &&
                  _indexIn(l, direction.station) >= 0,
            )
            .toList()
          ..sort(
            (a, b) => (a.id == direction.line.id ? 0 : 1).compareTo(
              b.id == direction.line.id ? 0 : 1,
            ),
          );
    final seen = <String>{};
    final out = <(int, UpcomingTrain)>[];
    for (final p in positions) {
      final terminal = _plain(p.terminalStationName);
      if (terminal.isEmpty || terminal == _plain(direction.station)) continue;
      if (destination != null && !reaches(direction, terminal, destination)) {
        continue;
      }
      if (!_stopsFor(direction, terminal, p.express, destination)) continue;
      if (p.trainNo.isNotEmpty && seen.contains(p.trainNo)) continue;
      for (final line in family) {
        final n = line.stations.length;
        final current = _indexIn(line, p.currentStationName);
        final boarding = _indexIn(line, direction.station);
        if (current < 0 || boarding < 0) continue;
        final end = _indexIn(line, terminal);
        final bool forward;
        if (line.isLoop) {
          // 까치산·신설동행 같은 지선 열차는 본선을 돌지 않는다.
          if (end < 0 || p.terminalStationName.endsWith('지선')) continue;
          forward = p.isUpDirection;
        } else {
          if (end < 0 || end == current) continue;
          forward = end > current;
          // 탑승역을 지나서 가는 열차여야 한다
          if (forward ? end <= boarding : end >= boarding) continue;
        }
        final step = forward ? 1 : -1;
        var next = boarding + step;
        if (line.isLoop) next = ((next % n) + n) % n;
        if (next < 0 ||
            next >= n ||
            line.stations[next] != direction.nextStation) {
          continue;
        }
        var stops = (boarding - current) * step;
        if (line.isLoop) stops = ((stops % n) + n) % n;
        if (stops < 0 || (stops == 0 && p.isDeparted)) continue;
        final seconds = stops * _secondsPerStop;
        if (seconds > window.inSeconds) continue;
        seen.add(p.trainNo);
        out.add((
          seconds,
          UpcomingTrain(
            trainNo: p.trainNo,
            terminal: terminal,
            express: p.express,
            etaLabel: stops == 0 ? '곧 도착' : '약 ${stops * 2}분 · $stops정거장 전',
            order: 10 + seconds,
            seconds: seconds,
          ),
        ));
        break;
      }
    }
    out.sort((a, b) => a.$1.compareTo(b.$1));
    return out.take(maxTrains).map((e) => e.$2).toList();
  }

  /// 같은 호선 + 같은 방향(예: '구로방면')만, 먼저 오는 순으로 [window] 안에
  /// 도착하는 열차를 최대 [maxTrains] 대까지. 도착 시간을 알 수 없는 열차와
  /// 이 역에서 운행을 마치는 열차(탈 수 없음)는 뺀다.
  static List<UpcomingTrain> forDirection(
    List<RealtimeArrival> arrivals,
    BoardingDirection direction, {
    String? destination,
  }) {
    final code = lineCodes[direction.line.apiLineName];
    final seen = <String>{};
    final out = <UpcomingTrain>[];
    for (final a in arrivals) {
      if (code != null && a.lineName.isNotEmpty && a.lineName != code) continue;
      if (!_goesTo(a.directionLabel, direction.nextStation)) continue;
      final terminal = _terminal(a);
      if (terminal.isEmpty || StationNames.same(terminal, direction.station)) {
        continue;
      }
      if (destination != null && !reaches(direction, terminal, destination)) {
        continue;
      }
      final express = RegExp('급행|ITX|특급').hasMatch(a.trainKind);
      if (!_stopsFor(direction, terminal, express, destination)) continue;
      final eta = _etaSeconds(a);
      if (eta == null || eta > window.inSeconds) continue;
      if (a.trainNo.isNotEmpty && !seen.add(a.trainNo)) continue;
      out.add(
        UpcomingTrain(
          trainNo: a.trainNo,
          terminal: terminal,
          express: express,
          etaLabel: _eta(a),
          order: _order(a),
          seconds: eta,
        ),
      );
    }
    out.sort((x, y) => x.order.compareTo(y.order));
    return out.take(maxTrains).toList();
  }

  /// 몇 초 뒤 도착하는지 (모르면 null)
  static int? _etaSeconds(RealtimeArrival a) {
    switch (a.arrivalCode) {
      case '0':
      case '1':
        return 0;
      case '4':
      case '5':
        return _secondsPerStop;
    }
    if (a.secondsLeft > 0) return a.secondsLeft;
    final m = _nth.firstMatch(a.message);
    if (m != null) return int.parse(m.group(1)!) * _secondsPerStop;
    return null;
  }

  /// '인천행 - 구로방면' → '인천' (bstatnNm 이 있으면 그걸 우선)
  static String _terminal(RealtimeArrival a) {
    final named = a.destinationName.replaceAll(RegExp(r'\(.*?\)'), '').trim();
    if (named.isNotEmpty) return named.replaceAll(RegExp(r'(행|종착)$'), '');
    final m = RegExp(r'^(.+?)행').firstMatch(a.directionLabel.trim());
    return m?.group(1)?.trim() ?? '';
  }

  static final RegExp _nth = RegExp(r'\[(\d+)\]번째 전역');

  static String _eta(RealtimeArrival a) {
    switch (a.arrivalCode) {
      case '0':
        return '곧 도착';
      case '1':
        return '지금 도착';
      case '4':
      case '5':
        return '전역 도착';
    }
    if (a.secondsLeft > 0) {
      final minutes = (a.secondsLeft / 60).ceil();
      return minutes <= 1 ? '1분 안에 도착' : '$minutes분 후 도착';
    }
    final m = _nth.firstMatch(a.message);
    if (m != null) return '${m.group(1)}정거장 전';
    return a.message.isEmpty ? '도착 예정' : a.message;
  }

  static int _order(RealtimeArrival a) {
    switch (a.arrivalCode) {
      case '1':
        return 0;
      case '0':
        return 1;
      case '5':
      case '4':
        return 2;
    }
    if (a.secondsLeft > 0) return 10 + a.secondsLeft;
    final m = _nth.firstMatch(a.message);
    if (m != null) return 10 + int.parse(m.group(1)!) * _secondsPerStop;
    return 1 << 20;
  }

  /// 고른 열차의 행선지로, 탑승역에서 그 열차가 실제로 다니는 노선(지선 포함)을 고른다.
  /// 예: 1호선 신도림 → '신창' 행이면 경부선 계통. 모르면 [direction.line].
  static SubwayLine lineFor(BoardingDirection direction, String terminal) {
    bool has(SubwayLine l, String name) => _indexIn(l, name) >= 0;
    final family = SeoulSubway.all.where(
      (l) =>
          l.apiLineName == direction.line.apiLineName &&
          has(l, direction.station) &&
          has(l, terminal),
    );
    return family.firstWhere(
      (l) => l.id == direction.line.id,
      orElse: () => family.firstOrNull ?? direction.line,
    );
  }
}
