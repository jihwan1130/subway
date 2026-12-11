import 'package:flutter/foundation.dart';

import 'app_preferences.dart';
import 'route_planner.dart';
import 'seoul_subway.dart';
import 'station_search.dart';

/// 역 고르기 목록의 한 줄: 역 + 어느 호선으로 볼지.
///
/// 현재 역 목록에서 신도림은 '신도림 1', '신도림 2', '신도림 1·2' 세 줄이 된다.
/// 호선이 하나면 그 호선으로 정한 것이고, 여럿이면 앱이 빠른 쪽을 안내한다.
@immutable
class StationPick {
  const StationPick(this.label, this.lines);

  /// [RoutePlanner.destinations] 의 이름
  final String label;

  /// 비어 있으면 호선이 뜻이 없는 목록 (이미 탄 열차가 설 역들)
  final List<SubwayLine> lines;

  /// 서는 호선 모두
  StationPick.all(this.label) : lines = SeoulSubway.linesAt(label, '');

  /// 여러 호선 중 빠른 쪽을 앱이 고른다.
  bool get auto => lines.length > 1;

  /// 목록에서 이 줄을 가리키는 이름: '신도림', '신도림-2호선'
  String get id =>
      lines.length == 1 && SeoulSubway.linesAt(label, '').length > 1
      ? '$label-${lines.first.apiLineName}'
      : label;

  /// 즐겨찾기에 남기는 형태. 여러 호선이면 '1호선·2호선'.
  FavoriteStation get favorite => FavoriteStation(
    lines.map((l) => l.apiLineName).join('·'),
    lines.length == 1
        ? RoutePlanner.nameOn(label, lines.first.apiLineName) ?? label
        : label,
  );

  /// [favorite] 의 반대. 없는 호선·역이면 null.
  static StationPick? of(FavoriteStation favorite) {
    final names = favorite.line.split('·');
    final label = RoutePlanner.labelOf(favorite.station, names.first);
    final lines = SeoulSubway.linesAt(
      label,
      '',
    ).where((l) => names.contains(l.apiLineName)).toList();
    return lines.isEmpty ? null : StationPick(label, lines);
  }

  /// 현재 역 목록: 환승역은 호선마다 한 줄씩, 그리고 모두 묶은 한 줄.
  static final List<StationPick> boarding = <StationPick>[
    for (final label in RoutePlanner.destinations) ...<StationPick>[
      for (final line in SeoulSubway.linesAt(label, ''))
        StationPick(label, <SubwayLine>[line]),
      if (SeoulSubway.linesAt(label, '').length > 1) StationPick.all(label),
    ],
  ];

  static final RegExp _withLines = RegExp(
    r'^(.*[^0-9,\s])\s*([0-9][0-9,\s]*)$',
  );

  /// 이름으로 찾기. '신도림 2', 'sindorim 1,2' 처럼 뒤에 호선을 붙여도 된다.
  static List<StationPick> search(List<StationPick> picks, String query) {
    final q = query.trim();
    if (q.isEmpty) return picks;
    // '종로3' 처럼 숫자가 역 이름의 일부면 이름으로 찾는다.
    final named = picks.any((p) => StationSearch.matches(p.label, q));
    final m = named ? null : _withLines.firstMatch(q);
    if (m == null) return _byName(picks, q);
    final wanted = RegExp('[0-9]').allMatches(m[2]!).map((d) => d[0]!).toSet();
    final found = _byName(picks, m[1]!.trim()).where((p) {
      final badges = p.lines.map((l) => l.badge).toSet();
      return badges.containsAll(wanted);
    }).toList();
    // 역 순서는 그대로 두고, 같은 역 안에서는 적은 호선과 똑같은 줄을 먼저.
    return <StationPick>[
      for (final label in <String>{for (final p in found) p.label}) ...[
        ...found.where(
          (p) => p.label == label && p.lines.length == wanted.length,
        ),
        ...found.where(
          (p) => p.label == label && p.lines.length != wanted.length,
        ),
      ],
    ];
  }

  /// 이름이 딱 맞는 역 → 그 글자로 시작하는 역 → 나머지 순서.
  static List<StationPick> _byName(List<StationPick> picks, String q) {
    final found = StationSearch.filter(picks, q, (p) => p.label);
    return <StationPick>[
      ...found.where((p) => p.label == q),
      ...found.where((p) => p.label != q && p.label.startsWith(q)),
      ...found.where((p) => !p.label.startsWith(q)),
    ];
  }

  @override
  bool operator ==(Object other) =>
      other is StationPick && other.favorite == favorite;

  @override
  int get hashCode => favorite.hashCode;
}
