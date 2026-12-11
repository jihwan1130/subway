import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import 'door_side_data.dart';
import 'seoul_subway.dart';

/// 열차 진행 방향을 보고 섰을 때 열리는 문.
enum DoorSide {
  left('왼쪽'),
  right('오른쪽');

  const DoorSide(this.label);
  final String label;
}

/// 열차가 설 수 있는 승강장 하나와 그때 열리는 문.
@immutable
class PlatformDoor {
  const PlatformDoor(this.platform, this.side, {this.expressOnly = false});

  /// '1', '내', '상1' 등. 번호를 모르면 빈 문자열.
  final String platform;
  final DoorSide side;
  final bool expressOnly;

  String get label {
    final name = switch (platform) {
      '' => '승강장',
      '내' => '내선 승강장',
      '외' => '외선 승강장',
      '상' => '상행 승강장',
      '하' => '하행 승강장',
      _ when platform.startsWith('상') => '상행 ${platform.substring(1)}',
      _ => '$platform번 승강장',
    };
    return expressOnly ? '$name(급행)' : name;
  }
}

/// 칸-문 위치. 1-1 이 진행 방향 맨 앞이다.
@immutable
class CarDoor {
  const CarDoor(this.car, this.door);

  final int car;
  final int door;

  static CarDoor? parse(String text) {
    final m = RegExp(r'^\s*(\d+)\s*-\s*(\d+)\s*$').firstMatch(text);
    if (m == null) return null;
    return CarDoor(int.parse(m.group(1)!), int.parse(m.group(2)!));
  }

  @override
  String toString() => '$car-$door';

  @override
  bool operator ==(Object other) =>
      other is CarDoor && other.car == car && other.door == door;

  @override
  int get hashCode => Object.hash(car, door);
}

/// 빠른하차 한 곳 (예: 1-1 계단).
@immutable
class QuickExit {
  const QuickExit(this.at, this.facility, {this.mine = false});

  final CarDoor at;

  /// '계단', '에스컬레이터', '엘리베이터' …
  final String facility;

  /// 사용자가 직접 저장한 위치
  final bool mine;
}

/// 하차역 한 곳에 대한 안내: 어느 문이 열리고, 어느 칸이 빠른지.
class ExitGuide {
  ExitGuide({
    required this.line,
    required this.station,
    required this.forward,
    bool? express,
  }) : doors = _doors(line, station, forward, express);

  final SubwayLine line;
  final String station;
  final bool forward;

  /// 열차가 설 수 있는 승강장들. 비어 있으면 모르는 역이다.
  final List<PlatformDoor> doors;

  /// 어느 승강장에 서든 열리는 문이 같으면 그 방향, 아니면 null.
  DoorSide? get side {
    final sides = doors.map((d) => d.side).toSet();
    return sides.length == 1 ? sides.single : null;
  }

  /// 승강장에 따라 열리는 문이 다른 역인지.
  bool get varies => doors.isNotEmpty && side == null;

  /// 하차역 다음 역. 종착역이면 null.
  String? get nextStation {
    final n = line.stations.length;
    var i = line.indexOf(station);
    if (i < 0) return null;
    i += forward ? 1 : -1;
    if (line.isLoop) i = (i + n) % n;
    return i < 0 || i >= n ? null : line.stations[i];
  }

  /// 같은 역이라도 진행 방향이 다르면 칸 번호가 뒤집히므로 다음 역까지 키에 넣는다.
  String get key => keyFor(line.apiLineName, station, nextStation ?? '');

  static String keyFor(String line, String station, String next) =>
      '$line|${plain(station)}|${plain(next)}';

  /// 이름이 바뀐 역. 공식 빠른하차 데이터는 새 이름을 쓴다.
  static const Map<String, String> _renamed = <String, String>{
    '당고개': '불암산',
    '뚝섬유원지': '자양',
  };

  /// 공식 데이터('서울역')와 앱 데이터('총신대입구(이수)')의 이름 차이를 없앤다.
  static String plain(String name) {
    final s = name.replaceAll(RegExp(r'\(.*?\)|\s'), '');
    final short = s.length > 2 && s.endsWith('역')
        ? s.substring(0, s.length - 1)
        : s;
    return _renamed[short] ?? short;
  }

  /// 공식 빠른하차 정보. 없는 역이면 빈 목록.
  /// 편성보다 큰 칸 번호(원본 오류)는 뺀다.
  List<QuickExit> get officialExits => <QuickExit>[
    for (final e in QuickExits._data[key] ?? const <QuickExit>[])
      if (e.at.car <= cars) e,
  ];

  /// 한 편성의 칸 수.
  int get cars => switch (line.id) {
    '1-gwangmyeong' || '2-seongsu' || 'gyeongui-seoul' => 4,
    '2-sinjeong' => 6,
    _ => switch (line.apiLineName) {
      '1호선' || '2호선' || '3호선' || '4호선' => 10,
      '5호선' || '6호선' || '7호선' || '경의중앙선' || '경춘선' => 8,
      _ => 6,
    },
  };

  static List<PlatformDoor> _doors(
    SubwayLine line,
    String station,
    bool forward,
    bool? express,
  ) {
    final pair = doorSideData[line.id]?[station];
    if (pair == null) return const <PlatformDoor>[];
    final all = <PlatformDoor>[
      for (final m in RegExp(
        r'(\S*?)([LR])(\*?)(?:\s|$)',
      ).allMatches(forward ? pair.$1 : pair.$2))
        PlatformDoor(
          m.group(1)!,
          m.group(2) == 'L' ? DoorSide.left : DoorSide.right,
          expressOnly: m.group(3) == '*',
        ),
    ];
    // 급행인지 알면 설 수 없는 승강장을 뺀다.
    if (express == null) return all;
    final matching = all.where((d) => d.expressOnly == express).toList();
    return matching.isEmpty ? all : matching;
  }
}

/// 서울교통공사 빠른하차정보(getFstExit)를 앱에 넣은 것.
/// `node tool/fetch_quick_exits.js` 가 assets/quick_exits.json 을 만든다.
class QuickExits {
  QuickExits._();

  static Map<String, List<QuickExit>> _data = const {};
  static Future<void>? _loading;

  static Future<void> load() => _loading ??= _load();

  static Future<void> _load() async {
    try {
      parse(await rootBundle.loadString('assets/quick_exits.json'));
    } catch (_) {
      // 파일이 없거나 깨져도 문 방향 안내는 그대로 쓸 수 있다.
    }
  }

  /// 형식: {"1호선|서울|시청": [["10-4","계단"], …]}
  @visibleForTesting
  static void parse(String source) {
    final json = jsonDecode(source) as Map<String, dynamic>;
    _data = <String, List<QuickExit>>{
      for (final MapEntry(:key, :value) in json.entries)
        key: <QuickExit>[
          for (final row in value as List<dynamic>)
            if (CarDoor.parse('${(row as List<dynamic>)[0]}') case final at?)
              QuickExit(at, '${row[1]}'),
        ],
    };
  }
}
