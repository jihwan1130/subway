import 'seoul_realtime_service.dart';
import 'seoul_subway.dart';

/// 특정 노선에서 실제로 운행 중인 열차 한 대를, 사용자가 고른 탑승역
/// 기준 "가장 가까운 후보"로 보여주기 위해 가공한 값.
class LiveTrainCandidate {
  const LiveTrainCandidate({
    required this.trainNo,
    required this.currentStationName,
    required this.terminalStationName,
    required this.currentIndex,
    required this.movingForward,
    required this.stopsFromBoarding,
    required this.segmentLabel,
  });

  final String trainNo;
  final String currentStationName;
  final String terminalStationName;

  /// 이 노선(SubwayLine.stations) 안에서 현재 위치의 인덱스.
  final int currentIndex;

  /// 역 번호가 커지는 방향으로 가고 있는지.
  final bool movingForward;

  /// 탑승역에서 몇 정거장 떨어져 있는지 (방향 무관 절댓값).
  final int stopsFromBoarding;

  /// 예: '금정 → 명학 이동중', '명학 도착'
  final String segmentLabel;
}

/// 실시간 위치 API로 특정 노선·탑승역 근처에서 실제로 운행 중인 열차를 찾는다.
class TrainTracking {
  TrainTracking._();

  /// [boardingStationName] 기준 [maxStopsAway] 정거장 이내에 있는 열차만 후보로 본다.
  /// 탑승역에서 가까운 순으로 정렬해 돌려준다.
  static Future<List<LiveTrainCandidate>> findNearbyTrains({
    required SubwayLine line,
    required String boardingStationName,
    int maxStopsAway = 5,
  }) async {
    final int boardingIndex = line.indexOf(boardingStationName);
    if (boardingIndex < 0) return const <LiveTrainCandidate>[];

    final List<RealtimePosition> positions =
        await SeoulRealtimeService.fetchPositions(line.apiLineName);

    final List<LiveTrainCandidate> out = <LiveTrainCandidate>[];
    for (final RealtimePosition p in positions) {
      final int curIndex = line.indexOf(p.currentStationName);
      if (curIndex < 0) continue; // 다른 지선 소속이라 이 노선 목록엔 없음

      final int difference = (curIndex - boardingIndex).abs();
      final int stops = line.isLoop && difference > line.stations.length ~/ 2
          ? line.stations.length - difference
          : difference;
      if (stops > maxStopsAway) continue;

      final int terminalIndex = line.indexOf(p.terminalStationName);
      // Shared junctions do not make a branch train a main-loop train.
      if (terminalIndex < 0 &&
          SeoulSubway.all.any(
            (other) =>
                other.apiLineName == line.apiLineName &&
                other.id != line.id &&
                other.stations.contains(p.terminalStationName),
          )) {
        continue;
      }
      // The API documents 0 as inbound on loop lines. A terminal station
      // cannot establish direction on a loop (including across its boundary).
      final bool movingForward = line.isLoop
          ? p.isUpDirection
          : terminalIndex >= 0 && terminalIndex != curIndex
          ? terminalIndex > curIndex
          : !p.isUpDirection;

      out.add(
        LiveTrainCandidate(
          trainNo: p.trainNo,
          currentStationName: p.currentStationName,
          terminalStationName: p.terminalStationName,
          currentIndex: curIndex,
          movingForward: movingForward,
          stopsFromBoarding: stops,
          segmentLabel: _segmentLabel(line, p, curIndex, movingForward),
        ),
      );
    }

    out.sort((a, b) => a.stopsFromBoarding.compareTo(b.stopsFromBoarding));
    return out;
  }

  static String _segmentLabel(
    SubwayLine line,
    RealtimePosition p,
    int curIndex,
    bool movingForward,
  ) {
    if (!p.isDeparted) return '${p.currentStationName} ${p.statusLabel}';

    int nextIndex = curIndex + (movingForward ? 1 : -1);
    if (line.isLoop) nextIndex %= line.stations.length;
    if (nextIndex < 0 || nextIndex >= line.stations.length) {
      return '${p.currentStationName} ${p.statusLabel}';
    }
    final String nextStation = line.stations[nextIndex];
    return '${p.currentStationName} → $nextStation 이동중';
  }
}
