import 'seoul_subway.dart';

/// A direction is identified by its adjacent station, including branch lines.
class BoardingDirection {
  const BoardingDirection({
    required this.line,
    required this.station,
    required this.nextStation,
    required this.forward,
  });

  final SubwayLine line;
  final String station;
  final String nextStation;
  final bool forward;

  String get label => '$station → $nextStation';

  static List<BoardingDirection> from(SubwayLine selected, String station) {
    final result = <BoardingDirection>[];
    final neighbors = <String>{};
    final lines = <SubwayLine>[
      selected,
      ...SeoulSubway.all.where(
        (line) =>
            line.id != selected.id && line.apiLineName == selected.apiLineName,
      ),
    ];
    for (final line in lines) {
      final index = line.indexOf(station);
      if (index < 0) continue;
      for (final forward in <bool>[true, false]) {
        // 한 방향 구간(응암순환)은 거꾸로 탈 수 없다.
        if (!forward && line.oneWay) continue;
        var next = index + (forward ? 1 : -1);
        if (line.isLoop) next %= line.stations.length;
        if (next < 0 || next >= line.stations.length) continue;
        final name = line.stations[next];
        if (!neighbors.add(name)) continue;
        result.add(
          BoardingDirection(
            line: line,
            station: station,
            nextStation: name,
            forward: forward,
          ),
        );
      }
    }
    return result;
  }

  static List<String> stationsFor(SubwayLine selected) {
    return <String>{
      for (final line in SeoulSubway.all)
        if (line.apiLineName == selected.apiLineName) ...line.stations,
    }.toList();
  }
}
