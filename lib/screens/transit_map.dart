import 'dart:math' as math;
import 'dart:ui' show PathMetric;

import 'package:flutter/material.dart';

import '../data/demo_trip.dart';
import '../data/seoul_subway.dart';
import '../design/consumer_ui.dart';
import '../design/line_sheet.dart';
import '../design/tokens.dart';

/// 하차역 표시에 쓰는 노란색.
const Color _destinationYellow = Color(0xFFFFC83D);

enum LabelSide { above, below, left, right }

enum _Turn { round, square }

/// 호선별 노선도 모양. 열차 안 노선도처럼 줄(row)을 지그재그로 이어 그린다.
class _Shape {
  const _Shape({
    required this.rows,
    this.turn = _Turn.round,
    this.turnStops = 0,
    this.loopStart,
    this.loopRows,
    this.loopTurns,
  });

  /// 줄 수 (1 = 일직선, 2 = U자, 3 = S자)
  final int rows;
  final _Turn turn;

  /// 꺾이는 곳(세로 구간)에 놓을 역 수
  final int turnStops;

  /// 순환선: 맨 왼쪽 위에서 시작할 역, 위·아래 줄 역 수, 오른쪽·왼쪽 세로 역 수
  final String? loopStart;
  final List<int>? loopRows;
  final List<int>? loopTurns;
}

/// 열차 안 노선도를 참고한 호선별 모양.
const Map<String, _Shape> _shapes = <String, _Shape>{
  '1호선': _Shape(rows: 3),
  '2호선': _Shape(
    rows: 2,
    turn: _Turn.square,
    loopStart: '합정',
    loopRows: <int>[17, 19],
    loopTurns: <int>[4, 3],
  ),
  '3호선': _Shape(rows: 2, turn: _Turn.square, turnStops: 2),
  '4호선': _Shape(rows: 3),
  '5호선': _Shape(rows: 2, turn: _Turn.square, turnStops: 2),
  '6호선': _Shape(rows: 2, turn: _Turn.square, turnStops: 2),
  '7호선': _Shape(rows: 2, turn: _Turn.square, turnStops: 4),
  '8호선': _Shape(rows: 2, turnStops: 3),
  '9호선': _Shape(rows: 2, turn: _Turn.square),
  '수인분당선': _Shape(rows: 3),
  '경의중앙선': _Shape(rows: 3),
  '경춘선': _Shape(rows: 2, turnStops: 1),
  '공항철도': _Shape(rows: 2, turn: _Turn.square),
  '신분당선': _Shape(rows: 1),
};

/// 한 호선(지선 포함)의 노선도 좌표.
class LineDiagram {
  LineDiagram._(
    this.size,
    this.positions,
    this.sides,
    this.paths,
    this.transfers,
  );

  final Size size;
  final Map<String, Offset> positions;
  final Map<String, LabelSide> sides;
  final List<(Path, Color)> paths;

  /// 역 → 갈아탈 수 있는 다른 호선들
  final Map<String, List<SubwayLine>> transfers;

  static const double spacing = 60;
  static const double rowGap = 176;
  static const double loopGap = 250;
  static const double squareOut = 44;
  static const double branchDrop = 124;

  static final Map<String, LineDiagram> _cache = <String, LineDiagram>{};

  static const double _sampleGap = 3;

  /// 선로마다 3px 간격으로 찍어 둔 점. 역이 선로의 어디쯤인지 찾는 데 쓴다.
  late final List<(PathMetric, List<Offset>)> _rails =
      <(PathMetric, List<Offset>)>[
        for (final (path, _) in paths)
          for (final metric in path.computeMetrics())
            (
              metric,
              <Offset>[
                for (var d = 0.0; d <= metric.length; d += _sampleGap)
                  metric.getTangentForOffset(d)!.position,
              ],
            ),
      ];

  /// 화면을 그릴 때마다 다시 찾지 않도록 (선로 번호, 역) 별로 기억한다.
  final Map<(int, String), double?> _offsets = <(int, String), double?>{};

  static double? _offsetOf(List<Offset> samples, Offset point) {
    var best = 8.0;
    double? found;
    for (var i = 0; i < samples.length; i++) {
      final d = (samples[i] - point).distance;
      if (d < best) {
        best = d;
        found = i * _sampleGap;
      }
    }
    return found;
  }

  /// 이웃한 두 역 [a] → [b] 사이의 선로와, 그 위를 [t] (0~1) 만큼 간 자리.
  /// 꺾인 곳에서도 선로를 따라간다.
  (Path, Offset)? segment(String a, String b, [double t = 0]) {
    final from = positions[a];
    final to = positions[b];
    if (from == null || to == null) return null;
    for (var rail = 0; rail < _rails.length; rail++) {
      final (metric, samples) = _rails[rail];
      final x = _offsets.putIfAbsent((rail, a), () => _offsetOf(samples, from));
      final y = _offsets.putIfAbsent((rail, b), () => _offsetOf(samples, to));
      if (x == null || y == null) continue;
      final length = metric.length;
      final direct = (x - y).abs();
      final closed = (samples.first - samples.last).distance < 8;
      Offset at(double d) =>
          metric.getTangentForOffset(d.clamp(0.0, length))!.position;
      if (closed && length - direct < direct) {
        // 순환선의 이음매를 넘어가는 구간
        final way = length - direct;
        final raw = x > y ? x + way * t : x - way * t;
        return (
          Path()
            ..addPath(metric.extractPath(0, math.min(x, y)), Offset.zero)
            ..addPath(metric.extractPath(math.max(x, y), length), Offset.zero),
          at((raw % length + length) % length),
        );
      }
      return (
        metric.extractPath(math.min(x, y), math.max(x, y)),
        at(x + (y - x) * t),
      );
    }
    return (
      Path()
        ..moveTo(from.dx, from.dy)
        ..lineTo(to.dx, to.dy),
      Offset.lerp(from, to, t)!,
    );
  }

  static LineDiagram of(SubwayLine line) =>
      _cache.putIfAbsent(line.apiLineName, () => _build(line.apiLineName));

  static LineDiagram _build(String apiLineName) {
    final family = SeoulSubway.all
        .where((l) => l.apiLineName == apiLineName)
        .toList();
    final main = family.firstWhere(
      (l) => !l.id.contains('-'),
      orElse: () => family.first,
    );
    final n = main.stations.length;
    final shape =
        _shapes[apiLineName] ?? _Shape(rows: n <= 16 ? 1 : (n <= 40 ? 2 : 3));

    final pos = <String, Offset>{};
    final sides = <String, LabelSide>{};
    final path = Path();
    var stations = List<String>.of(main.stations);
    late final List<int> rowSizes;
    late final List<int> turnSizes;
    final loop = main.isLoop && shape.loopRows != null;
    final gap = loop ? loopGap : rowGap;

    if (loop) {
      final start = stations.indexOf(shape.loopStart!);
      stations = <String>[
        for (var i = 0; i < n; i++) stations[(start + i) % n],
      ];
      rowSizes = shape.loopRows!;
      turnSizes = shape.loopTurns!;
    } else {
      final rows = math.min(shape.rows, math.max(1, n ~/ 4));
      final turnStops = rows > 1 ? shape.turnStops : 0;
      final rest = n - turnStops * (rows - 1);
      rowSizes = <int>[
        for (var i = 0; i < rows; i++) rest ~/ rows + (i < rest % rows ? 1 : 0),
      ];
      turnSizes = List<int>.filled(math.max(0, rows - 1), turnStops);
    }

    final rows = rowSizes.length;
    final width = rowSizes
        .map((s) => (s - 1) * spacing)
        .reduce(math.max)
        .toDouble();
    final out = shape.turn == _Turn.round ? gap / 2 : squareOut;

    // 줄과 꺾이는 곳에 역을 놓는다.
    var cursor = 0;
    final rowEnds = <(Offset, Offset)>[];
    for (var r = 0; r < rows; r++) {
      final size = rowSizes[r];
      final gaps = math.max(1, size - 1);
      final ltr = r.isEven;
      final y = r * gap;
      final middle = loop || (r > 0 && r < rows - 1);
      final sp = middle || gaps * spacing >= width * 0.6 || rows == 1
          ? (rows == 1 ? spacing : width / gaps)
          : spacing;
      final side = loop
          ? (r == 0 ? LabelSide.above : LabelSide.below)
          : (rows > 1 && r == rows - 1 ? LabelSide.below : LabelSide.above);
      Offset? first;
      Offset? last;
      for (var k = 0; k < size; k++) {
        final double x;
        if (ltr) {
          final startX = (r == 0 && rows > 1 && !loop)
              ? width - gaps * sp
              : 0.0;
          x = startX + k * sp;
        } else {
          x = width - k * sp;
        }
        final p = Offset(size == 1 ? (ltr ? width : 0) : x, y);
        pos[stations[cursor]] = p;
        sides[stations[cursor]] = side;
        first ??= p;
        last = p;
        cursor++;
      }
      rowEnds.add((first!, last!));
      // 다음 줄로 꺾이는 세로 구간 (순환선의 닫는 쪽은 아래에서 따로)
      if (r < rows - 1) {
        final count = turnSizes[r];
        final right = ltr;
        for (var k = 0; k < count; k++) {
          final f = (k + 1) / (count + 1);
          pos[stations[cursor]] = _turnPoint(
            shape.turn,
            right: right,
            width: width,
            y0: y,
            y1: y + gap,
            f: f,
            out: out,
          );
          sides[stations[cursor]] = right ? LabelSide.right : LabelSide.left;
          cursor++;
        }
      }
    }
    if (loop) {
      // 아래 줄 끝(왼쪽)에서 위 줄 처음으로 올라가는 세로 구간
      final count = turnSizes.length > 1 ? turnSizes[1] : 0;
      for (var k = 0; k < count; k++) {
        final f = (k + 1) / (count + 1);
        pos[stations[cursor]] = Offset(-squareOut, gap - f * gap);
        sides[stations[cursor]] = LabelSide.left;
        cursor++;
      }
    }

    // 선로
    path.moveTo(rowEnds.first.$1.dx, rowEnds.first.$1.dy);
    for (var r = 0; r < rows; r++) {
      final (a, b) = rowEnds[r];
      path.lineTo(b.dx, b.dy);
      if (r == rows - 1) break;
      final next = rowEnds[r + 1].$1;
      final right = r.isEven;
      if (shape.turn == _Turn.round) {
        final center = Offset(right ? width : 0, b.dy + gap / 2);
        path
          ..lineTo(right ? width : 0, b.dy)
          ..arcTo(
            Rect.fromCircle(center: center, radius: gap / 2),
            -math.pi / 2,
            right ? math.pi : -math.pi,
            false,
          )
          ..lineTo(next.dx, next.dy);
      } else {
        final xe = right ? width + squareOut : -squareOut;
        _roundedPolyline(path, <Offset>[
          b,
          Offset(xe, b.dy),
          Offset(xe, next.dy),
          next,
        ]);
      }
    }
    if (loop) {
      final last = rowEnds.last.$2;
      final first = rowEnds.first.$1;
      _roundedPolyline(path, <Offset>[
        last,
        Offset(-squareOut, last.dy),
        Offset(-squareOut, first.dy),
        first,
      ]);
    }
    final paths = <(Path, Color)>[(path, main.color)];

    // 지선: 갈라지는 역에서 바깥쪽으로 꺾어 한 줄로 붙인다.
    final midY = (rows - 1) * gap / 2;
    for (final branch in family.where((l) => l.id != main.id)) {
      var list = List<String>.of(branch.stations);
      final firstNew = list.indexWhere((s) => !pos.containsKey(s));
      if (firstNew < 0) continue;
      if (firstNew == 0) list = list.reversed.toList();
      final j = list.indexWhere((s) => !pos.containsKey(s));
      if (j <= 0) continue;
      final junction = pos[list[j - 1]]!;
      final extra = list.sublist(j).where((s) => !pos.containsKey(s)).toList();
      final up = junction.dy <= midY;
      final by = junction.dy + (up ? -branchDrop : branchDrop);
      final dir = junction.dx > width / 2 ? -1.0 : 1.0;
      for (var k = 0; k < extra.length; k++) {
        pos[extra[k]] = Offset(junction.dx + dir * spacing * (k + 1), by);
        sides[extra[k]] = up ? LabelSide.above : LabelSide.below;
      }
      final branchPath = Path()..moveTo(junction.dx, junction.dy);
      _roundedPolyline(branchPath, <Offset>[
        junction,
        Offset(junction.dx, by),
        Offset(junction.dx + dir * spacing * extra.length, by),
      ]);
      paths.add((branchPath, branch.color));
    }

    // 바깥 여백을 두고 (0,0) 기준으로 옮긴다.
    final xs = pos.values.map((p) => p.dx);
    final ys = pos.values.map((p) => p.dy);
    final minX = math.min(xs.reduce(math.min), rows > 1 ? -out : 0.0);
    final maxX = math.max(xs.reduce(math.max), rows > 1 ? width + out : 0.0);
    final minY = ys.reduce(math.min);
    final maxY = ys.reduce(math.max);
    const marginX = 120.0;
    const marginTop = 120.0;
    const marginBottom = 120.0;
    final shift = Offset(marginX - minX, marginTop - minY);
    final shifted = pos.map((k, v) => MapEntry(k, v + shift));
    final shiftedPaths = <(Path, Color)>[
      for (final (p, c) in paths) (p.shift(shift), c),
    ];

    // 환승 정보
    final transfers = <String, List<SubwayLine>>{
      for (final name in shifted.keys)
        name: <SubwayLine>[
          for (final l in SeoulSubway.linesAt(name, apiLineName))
            if (l.apiLineName != apiLineName) l,
        ].take(3).toList(),
    };

    return LineDiagram._(
      Size(maxX - minX + marginX * 2, maxY - minY + marginTop + marginBottom),
      shifted,
      sides,
      shiftedPaths,
      transfers,
    );
  }

  static Offset _turnPoint(
    _Turn turn, {
    required bool right,
    required double width,
    required double y0,
    required double y1,
    required double f,
    required double out,
  }) {
    if (turn == _Turn.square) {
      return Offset(right ? width + out : -out, y0 + (y1 - y0) * f);
    }
    final r = (y1 - y0) / 2;
    final center = Offset(right ? width : 0, y0 + r);
    final a = right ? -math.pi / 2 + math.pi * f : -math.pi / 2 - math.pi * f;
    return center + Offset(math.cos(a) * r, math.sin(a) * r);
  }

  /// 꼭짓점을 둥글게 깎은 꺾은선을 [path] 뒤에 잇는다. 현재 점 = points[0].
  static void _roundedPolyline(Path path, List<Offset> points) {
    const radius = 18.0;
    for (var i = 1; i < points.length; i++) {
      final p = points[i];
      if (i == points.length - 1) {
        path.lineTo(p.dx, p.dy);
        break;
      }
      final inDir = p - points[i - 1];
      final outDir = points[i + 1] - p;
      final rIn = math.min(radius, inDir.distance / 2);
      final rOut = math.min(radius, outDir.distance / 2);
      final a = p - inDir / inDir.distance * rIn;
      final b = p + outDir / outDir.distance * rOut;
      path
        ..lineTo(a.dx, a.dy)
        ..quadraticBezierTo(p.dx, p.dy, b.dx, b.dy);
    }
  }
}

/// A schematic uses the app's station sequences, never a generated map bitmap.
class TransitMap extends StatefulWidget {
  const TransitMap({super.key, required this.trip, this.active = false});
  final TripState trip;

  /// 여정 중이면 내 열차와 가는 길을 크게 보여준다.
  final bool active;

  @override
  State<TransitMap> createState() => _TransitMapState();
}

/// 갈림길에서 갈 수 있는 한 방향.
class _Way {
  const _Way(this.line, this.dir, this.station);
  final SubwayLine line;
  final int dir;
  final String station;
}

class _TransitMapState extends State<TransitMap> with TickerProviderStateMixin {
  final _transform = TransformationController();
  late final AnimationController _pulse = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1100),
  );
  late final AnimationController _glide = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 420),
  );
  Animation<Matrix4>? _glideAnimation;

  String? _centeredAt;
  Size _viewport = Size.zero;
  LineDiagram? _diagram;
  String? _lastCurrent;

  /// 호선 고르기 창에서 고른 호선. null 이면 내가 탄 호선.
  String? _viewLineName;

  /// true 면 열차가 움직일 때 노선도가 현재 역을 따라간다.
  bool _following = true;

  // ── 화살표 이동 상태 ──
  /// 지금 따라가고 있는 선로(본선 또는 지선)와 그 선로에서의 진행 방향(+1/-1).
  late SubwayLine _track;
  int _dir = 1;

  /// 화살표로 옮겨 간 역. 빠르게 여러 번 눌러도 이어서 간다.
  String? _at;

  @override
  void initState() {
    super.initState();
    _pulse.repeat(reverse: true);
    _glide.addListener(() {
      final a = _glideAnimation;
      if (a != null) _transform.value = a.value;
    });
    _resetTrack();
  }

  @override
  void dispose() {
    _pulse.dispose();
    _glide.dispose();
    _transform.dispose();
    super.dispose();
  }

  TripState get _trip => widget.trip;

  String get _viewName => _viewLineName ?? _trip.line.apiLineName;
  bool get _viewingRiding => _viewName == _trip.line.apiLineName;

  /// 지금 보고 있는 호선의 본선·지선들.
  List<SubwayLine> get _family =>
      SeoulSubway.all.where((l) => l.apiLineName == _viewName).toList();

  SubwayLine get _viewMain => _family.firstWhere(
    (l) => !l.id.contains('-'),
    orElse: () => _family.first,
  );

  void _resetTrack() {
    if (_viewingRiding) {
      _track = _trip.line;
      _dir = _trip.forward ? 1 : -1;
    } else {
      _track = _viewMain;
      _dir = 1;
    }
    _at = null;
  }

  double get _scale => _transform.value.getMaxScaleOnAxis();

  Matrix4 _matrixFor(Offset scene, double scale) => Matrix4.identity()
    ..translateByDouble(
      _viewport.width / 2 - scene.dx * scale,
      _viewport.height / 2 - scene.dy * scale,
      0,
      1,
    )
    ..scaleByDouble(scale, scale, 1, 1);

  void _glideTo(Offset scene, {double? scale, bool animate = true}) {
    final target = _matrixFor(scene, scale ?? _scale);
    if (!animate) {
      _glide.stop();
      _transform.value = target;
      return;
    }
    _glideAnimation = Matrix4Tween(
      begin: _transform.value,
      end: target,
    ).animate(CurvedAnimation(parent: _glide, curve: Curves.easeOutCubic));
    _glide.forward(from: 0);
  }

  // ── 호선 노선도 ──────────────────────────────────────────────

  /// 지금 보는 노선도에 내 현재 역이 있으면 그 자리.
  Offset? get _currentPoint {
    final trip = _trip;
    if (widget.active && _viewingRiding && trip.isMoving) {
      final on = _diagram!.segment(_trainAt, _trainNext, trip.between);
      if (on != null) return on.$2;
    }
    return _diagram!.positions[widget.active ? _trainAt : trip.currentName];
  }

  /// 열차가 실제로 있는 역과 그다음 역. 아직 타는 역에 안 왔으면 그 앞 역이다.
  String get _trainAt => _trip.stationAtStep(_trip.trainStep);
  String get _trainNext => _trip.stationAtStep(_trip.trainStep + 1);

  /// 열차가 역에 서거나 떠날 때마다 바뀌는 값
  String get _whereKey => '$_trainAt|${_trip.isMoving}';

  /// 처음 보여줄 자리: 현재 역, 없으면 노선 가운데쯤.
  Offset get _homePoint {
    final current = _currentPoint;
    if (current != null) return current;
    final stations = _viewMain.stations;
    return _diagram!.positions[stations[stations.length ~/ 2]] ??
        Offset(_diagram!.size.width / 2, _diagram!.size.height / 2);
  }

  /// 여정 중에는 노선 전체보다 내 열차 주변이 잘 보이게 더 크게 연다.
  double get _fitScale => widget.active && _viewingRiding
      ? 1.25
      : _viewport.height <= 0
      ? 1
      : (_viewport.height / _diagram!.size.height).clamp(0.7, 1.0);

  void _syncDiagram() {
    final diagram = LineDiagram.of(_viewMain);
    final key = _viewName;
    if (!identical(diagram, _diagram) || _centeredAt != key) {
      _diagram = diagram;
      _centeredAt = key;
      _following = _viewingRiding;
      _lastCurrent = _whereKey;
      _resetTrack();
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) {
          _glideTo(_homePoint, scale: _fitScale, animate: false);
        }
      });
      return;
    }
    if (_lastCurrent != _whereKey) {
      _lastCurrent = _whereKey;
      if (_following && _currentPoint != null) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          final point = _currentPoint;
          if (mounted && _following && point != null) {
            _glideTo(point);
          }
        });
      }
    }
  }

  Offset get _viewCenter =>
      _transform.toScene(Offset(_viewport.width / 2, _viewport.height / 2));

  /// 화면 가운데와 가장 가까운 역. 내 현재 역을 보고 있으면 null.
  String? _browsedStation() {
    if (_viewport == Size.zero) return null;
    final center = _viewCenter;
    final current = _currentPoint;
    if (current != null && (current - center).distance < 30) return null;
    return _nearest(_diagram!.positions, center, _trip.currentName);
  }

  static String? _nearest(
    Map<String, Offset> positions,
    Offset center,
    String current,
  ) {
    String? best;
    var bestDistance = double.infinity;
    for (final entry in positions.entries) {
      final d = (entry.value - center).distance;
      if (d < bestDistance) {
        bestDistance = d;
        best = entry.key;
      }
    }
    return best == current ? null : best;
  }

  /// 내가 탄 노선에서 [station] 의 위치
  int _ridingIndexOf(String station) => _trip.line.stations.indexOf(station);

  /// 내가 탄 노선 기준으로 현재 역에서 몇 정거장 앞(+)/뒤(-)인지.
  int? _stopsFromCurrent(String station) {
    final stations = _trip.line.stations;
    final a = stations.indexOf(_trip.currentName);
    final b = _ridingIndexOf(station);
    if (a < 0 || b < 0) return null;
    var diff = (b - a) * (_trip.forward ? 1 : -1);
    if (_trip.line.isLoop) {
      final n = stations.length;
      diff = ((diff % n) + n) % n;
      if (diff > n / 2) diff -= n;
    }
    return diff;
  }

  // ── 화살표 · 갈림길 ──────────────────────────────────────────

  /// 화살표가 출발할 역: 이동 중이면 가던 역, 아니면 화면 가운데 역.
  String get _stepBase {
    if (_glide.isAnimating && _at != null) return _at!;
    final browsed = _browsedStation();
    if (browsed != null && _diagram!.positions.containsKey(browsed)) {
      return browsed;
    }
    if (_currentPoint != null) return _trip.currentName;
    return _nearest(_diagram!.positions, _viewCenter, '') ??
        _viewMain.stations.first;
  }

  /// [station] 이 [_track] 위에 없으면 그 역을 지나는 선로로 갈아탄다.
  void _adoptTrackFor(String station) {
    if (_track.apiLineName == _viewName && _track.stations.contains(station)) {
      return;
    }
    final family = _family;
    _track = family.firstWhere(
      (l) => l.stations.contains(station),
      orElse: () => _viewMain,
    );
  }

  int? _neighborIndex(SubwayLine line, int i, int step) {
    var j = i + step;
    if (line.isLoop) {
      j =
          ((j % line.stations.length) + line.stations.length) %
          line.stations.length;
    }
    if (j < 0 || j >= line.stations.length) return null;
    return j;
  }

  /// [station] 에서 갈 수 있는 모든 방향 (본선·지선 포함, 이웃 역 기준으로 하나씩).
  List<_Way> _waysFrom(String station) {
    final ways = <_Way>[];
    final seen = <String>{};
    final lines = <SubwayLine>[
      if (_track.stations.contains(station)) _track,
      ..._family.where((l) => l.id != _track.id),
    ];
    for (final line in lines) {
      final i = line.stations.indexOf(station);
      if (i < 0) continue;
      for (final step in <int>[1, -1]) {
        final j = _neighborIndex(line, i, step);
        if (j == null) continue;
        final name = line.stations[j];
        if (seen.add(name)) ways.add(_Way(line, step, name));
      }
    }
    return ways;
  }

  /// 갈림길이면 '뒤쪽'을 뺀 갈 수 있는 방향들. 갈림길이 아니면 빈 목록.
  List<_Way> _junctionWays(String station) {
    final onLines = _family.where((l) => l.stations.contains(station)).length;
    if (onLines < 2) return const <_Way>[];
    final ways = _waysFrom(station);
    if (ways.length < 3) return const <_Way>[];
    String? behind;
    final i = _track.stations.indexOf(station);
    if (i >= 0) {
      final j = _neighborIndex(_track, i, -_dir);
      if (j != null) behind = _track.stations[j];
    }
    return ways.where((w) => w.station != behind).toList();
  }

  /// 한 역 옮길 곳. [delta] +1 = 가던 방향, -1 = 반대.
  _Way? _plan(int delta) {
    final base = _stepBase;
    _adoptTrackFor(base);
    final step = _dir * delta;
    final i = _track.stations.indexOf(base);
    if (i < 0) return null;
    final j = _neighborIndex(_track, i, step);
    if (j != null) return _Way(_track, _dir, _track.stations[j]);
    // 선로 끝(지선 끝 등): 다른 선로로 이어지는 쪽이 있으면 그리로.
    final behind = _neighborIndex(_track, i, -step);
    final back = behind == null ? null : _track.stations[behind];
    for (final way in _waysFrom(base)) {
      if (way.station == back) continue;
      return _Way(way.line, delta > 0 ? way.dir : -way.dir, way.station);
    }
    return null;
  }

  void _go(_Way way) {
    final point = _diagram!.positions[way.station];
    if (point == null) return;
    _track = way.line;
    _dir = way.dir;
    _at = way.station;
    _following = _viewingRiding && way.station == _trip.currentName;
    _glideTo(point);
  }

  void _step(int delta) {
    final way = _plan(delta);
    if (way != null) _go(way);
  }

  bool _canStep(int delta) {
    final savedTrack = _track;
    final can = _plan(delta) != null;
    _track = savedTrack;
    return can;
  }

  void _recenter() {
    _following = true;
    if (!_viewingRiding) {
      // 다른 호선을 보고 있었으면 내가 탄 호선으로 돌아간다.
      setState(() => _viewLineName = null);
      return;
    }
    _resetTrack();
    final point = _currentPoint;
    if (point != null) _glideTo(point);
  }

  Future<void> _chooseLine() async {
    final line = await showLineSheet(
      context,
      title: '어떤 호선을 볼까요?',
      selected: _viewName,
      riding: _trip.line.apiLineName,
    );
    if (!mounted || line == null) return;
    _selectLine(line.apiLineName);
  }

  void _selectLine(String apiLineName) {
    setState(() {
      _viewLineName = apiLineName == _trip.line.apiLineName
          ? null
          : apiLineName;
    });
  }

  @override
  Widget build(BuildContext context) {
    final t = AppTokens.of(context);
    final trip = _trip;
    _syncDiagram();
    final double? still = MediaQuery.disableAnimationsOf(context) ? 0.5 : null;
    return Column(
      children: <Widget>[
        Padding(
          padding: const EdgeInsets.fromLTRB(24, 12, 20, 12),
          child: Row(
            children: <Widget>[
              Expanded(
                child: Text(
                  '$_viewName 노선도',
                  style: TextStyle(
                    color: t.ink,
                    fontSize: 26,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ],
          ),
        ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 24),
          child: Container(
            width: double.infinity,
            padding: const EdgeInsets.fromLTRB(18, 12, 18, 12),
            decoration: BoxDecoration(
              color: Color.alphaBlend(
                t.brand.withValues(alpha: 0.26),
                const Color(0xFF0B0F0D),
              ),
              borderRadius: BorderRadius.circular(18),
              border: t.isDark
                  ? Border.all(
                      color: Color.alphaBlend(
                        t.brand.withValues(alpha: 0.45),
                        const Color(0xFF0B0F0D),
                      ),
                    )
                  : null,
            ),
            child: Row(
              children: <Widget>[
                LineDot(trip.line.badge, trip.line.color, size: 28),
                const SizedBox(width: 14),
                Expanded(child: _where(trip)),
                if (widget.active && !trip.arrived) ...<Widget>[
                  const SizedBox(width: 12),
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: <Widget>[
                      Text(
                        '${stationLabel(trip.destinationName)}까지',
                        style: TextStyle(
                          color: Colors.white.withValues(alpha: 0.65),
                          fontSize: 12,
                        ),
                      ),
                      Text(
                        trip.minutesLeftLabel,
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 22,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      Text(
                        '${trip.stopsLeft}정거장',
                        style: TextStyle(
                          color: Colors.white.withValues(alpha: 0.8),
                          fontSize: 13,
                        ),
                      ),
                    ],
                  ),
                ],
              ],
            ),
          ),
        ),
        const SizedBox(height: 10),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 24),
          child: _LineSelector(line: _viewMain, onTap: _chooseLine),
        ),
        const SizedBox(height: 6),
        Expanded(
          child: LayoutBuilder(
            builder: (context, constraints) {
              final size = constraints.biggest;
              if (size != _viewport) {
                final resized = _viewport != Size.zero;
                _viewport = size;
                // 갈림길 칩 등이 생겨 지도 칸 크기가 바뀌면, 현재 역을 따라가던 중일 때
                // 다시 가운데로 맞춘다 (안 그러면 엉뚱한 역이 '보고 있는 역'이 된다).
                if (resized && _following) {
                  WidgetsBinding.instance.addPostFrameCallback((_) {
                    if (!mounted || !_following) return;
                    _glideTo(_currentPoint ?? _homePoint, animate: false);
                  });
                }
              }
              return AnimatedBuilder(
                animation: Listenable.merge(<Listenable>[_pulse, _transform]),
                builder: (context, _) => _map(t, still ?? _pulse.value),
              );
            },
          ),
        ),
        _controls(t),
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 6, 20, 12),
          child: _Legend(lineColor: trip.line.color),
        ),
      ],
    );
  }

  /// 지금 어디인지: 서 있으면 역 이름, 달리는 중이면 '남영 → 서울역'
  Widget _where(TripState trip) {
    final waiting = widget.active && trip.isWaiting;
    final moving = widget.active && trip.isMoving && !waiting;
    final small = TextStyle(
      color: Colors.white.withValues(alpha: 0.65),
      fontSize: 12,
    );
    return Column(
      key: const Key('map-where'),
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Text(
          waiting
              ? '열차가 오고 있어요'
              : moving
              ? '이동 중'
              : widget.active
              ? '지금 이 역이에요'
              : '이번 역',
          style: small,
        ),
        FittedBox(
          fit: BoxFit.scaleDown,
          alignment: Alignment.centerLeft,
          child: Text(
            waiting
                ? '${towardLabel(trip.boardingName)} 오는 중'
                : moving
                ? '${trip.currentName} → ${trip.nextStationName}'
                : trip.currentName,
            style: const TextStyle(
              color: Colors.white,
              fontSize: 22,
              fontWeight: FontWeight.w800,
            ),
          ),
        ),
        Text(
          waiting ? '열차는 지금 $_trainAt' : '다음 역 ${trip.nextStationName}',
          style: small.copyWith(
            color: Colors.white.withValues(alpha: 0.8),
            fontSize: 13,
          ),
        ),
      ],
    );
  }

  /// 여정 중 노선도에 겹쳐 그릴 것: 지나온 길, 남은 길, 열차 자리.
  _Ride? _rideOn(LineDiagram diagram) {
    final trip = _trip;
    if (!widget.active || !_viewingRiding) return null;
    // 깜빡임 때문에 초당 수십 번 불리므로 여정이 그대로면 다시 만들지 않는다.
    final key =
        '${trip.line.id}|${trip.boardingIndex}|${trip.forward}|'
        '${trip.progress}|${trip.destOffset}|${trip.trainStep}|${trip.between}';
    if (key == _rideKey) return _ride;
    _rideKey = key;
    return _ride = _buildRide(diagram);
  }

  String? _rideKey;
  _Ride? _ride;

  _Ride _buildRide(LineDiagram diagram) {
    final trip = _trip;
    final passed = <Path>[];
    final ahead = <Path>[];
    for (var k = 0; k < trip.destOffset; k++) {
      final on = diagram.segment(
        trip.stationAtStep(k),
        trip.stationAtStep(k + 1),
      );
      if (on != null) (k < trip.progress ? passed : ahead).add(on.$1);
    }
    return _Ride(
      passed: passed,
      ahead: ahead,
      train: _currentPoint,
      moving: trip.isMoving,
      stations: <String>{
        for (var k = trip.progress; k <= trip.destOffset; k++)
          trip.stationAtStep(k),
      },
    );
  }

  Widget _map(AppTokens t, double pulse) {
    final trip = _trip;
    final browsed = _browsedStation();
    final diagram = _diagram!;
    final canvas = SizedBox(
      width: diagram.size.width,
      height: diagram.size.height,
      child: CustomPaint(
        painter: _DiagramPainter(
          diagram: diagram,
          ride: _rideOn(diagram),
          current: trip.currentName,
          next: _viewingRiding ? trip.nextStationName : '',
          destination: _viewingRiding ? trip.destinationName : '',
          browsed: browsed,
          pulse: pulse,
          tokens: t,
        ),
      ),
    );
    final offset = browsed == null ? null : _stopsFromCurrent(browsed);
    return Stack(
      children: <Widget>[
        Positioned.fill(
          child: ClipRect(
            child: InteractiveViewer(
              key: const Key('line-map'),
              transformationController: _transform,
              constrained: false,
              minScale: 0.45,
              maxScale: 2.5,
              boundaryMargin: const EdgeInsets.all(400),
              onInteractionStart: (_) {
                _glide.stop();
                _following = false;
                _at = null;
              },
              child: canvas,
            ),
          ),
        ),
        Positioned(
          top: 6,
          left: 16,
          right: 16,
          child: IgnorePointer(
            child: Center(
              child: browsed == null
                  ? const SizedBox.shrink()
                  : _BrowsingPill(
                      key: const Key('map-browsing'),
                      station: browsed,
                      detail: offset == null || offset == 0
                          ? null
                          : '현재 역에서 ${offset.abs()}정거장 ${offset > 0 ? '앞' : '뒤'}',
                    ),
            ),
          ),
        ),
      ],
    );
  }

  /// 갈림길 선택 + 이전 역 / 현재 위치 / 다음 역.
  Widget _controls(AppTokens t) => AnimatedBuilder(
    animation: Listenable.merge(<Listenable>[_transform, _glide]),
    builder: (context, _) {
      final away = _browsedStation() != null || !_viewingRiding;
      final junction = _junctionWays(_stepBase);
      return Padding(
        padding: const EdgeInsets.fromLTRB(16, 6, 16, 0),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            if (junction.isNotEmpty)
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: _JunctionChips(
                  key: const Key('map-junction'),
                  station: _stepBase,
                  ways: junction,
                  track: _track,
                  dir: _dir,
                  onSelected: _go,
                ),
              ),
            Row(
              children: <Widget>[
                _ArrowButton(
                  key: const Key('map-step-back'),
                  icon: Icons.chevron_left,
                  tooltip: '이전 역 보기',
                  onPressed: _canStep(-1) ? () => _step(-1) : null,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: away
                      ? FilledButton.icon(
                          key: const Key('map-recenter'),
                          onPressed: _recenter,
                          style: FilledButton.styleFrom(
                            backgroundColor: t.brand,
                            foregroundColor: t.onBrand,
                            minimumSize: const Size.fromHeight(48),
                          ),
                          icon: const Icon(Icons.my_location, size: 18),
                          label: const Text('현재 위치로'),
                        )
                      : FilledButton.tonalIcon(
                          key: const Key('map-recenter'),
                          onPressed: _recenter,
                          style: FilledButton.styleFrom(
                            minimumSize: const Size.fromHeight(48),
                          ),
                          icon: const Icon(Icons.my_location, size: 18),
                          label: const Text('현재 위치'),
                        ),
                ),
                const SizedBox(width: 8),
                _ArrowButton(
                  key: const Key('map-step-forward'),
                  icon: Icons.chevron_right,
                  tooltip: '다음 역 보기',
                  onPressed: _canStep(1) ? () => _step(1) : null,
                ),
              ],
            ),
          ],
        ),
      );
    },
  );
}

/// 지금 보는 호선. 누르면 호선 고르기 창이 뜬다.
class _LineSelector extends StatelessWidget {
  const _LineSelector({required this.line, required this.onTap});

  final SubwayLine line;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final t = AppTokens.of(context);
    return SoftPanel(
      padding: 0,
      child: AppRow(
        key: const Key('map-choose-line'),
        padding: const EdgeInsets.symmetric(
          horizontal: AppTokens.s16,
          vertical: 10,
        ),
        leading: LineDot(line.badge, line.color, size: 28),
        title: line.apiLineName,
        trailing: Row(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            Text('호선 변경', style: AppType.caption.copyWith(color: t.inkSub)),
            const SizedBox(width: AppTokens.s4),
            Icon(Icons.expand_more, color: t.inkSub, size: 22),
          ],
        ),
        onTap: onTap,
      ),
    );
  }
}

/// 갈림길에서 어느 쪽으로 볼지 고르는 칩. 지금 가던 쪽이 진하게 표시된다.
class _JunctionChips extends StatelessWidget {
  const _JunctionChips({
    super.key,
    required this.station,
    required this.ways,
    required this.track,
    required this.dir,
    required this.onSelected,
  });

  final String station;
  final List<_Way> ways;
  final SubwayLine track;
  final int dir;
  final ValueChanged<_Way> onSelected;

  static String _lineLabel(SubwayLine line) {
    if (!line.id.contains('-')) return '본선';
    final name = line.name
        .replaceFirst(line.apiLineName, '')
        .replaceAll(RegExp(r'[()]'), '')
        .trim();
    return name.isEmpty ? '지선' : name;
  }

  @override
  Widget build(BuildContext context) {
    final t = AppTokens.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        Row(
          children: <Widget>[
            Icon(Icons.call_split, size: 16, color: t.inkSub),
            const SizedBox(width: 4),
            Expanded(
              child: Text(
                '$station 갈림길 · 어느 쪽으로 볼까요?',
                overflow: TextOverflow.ellipsis,
                style: AppType.caption.copyWith(color: t.inkSub, fontSize: 12),
              ),
            ),
          ],
        ),
        const SizedBox(height: 6),
        Wrap(
          spacing: 6,
          runSpacing: 6,
          children: <Widget>[for (final way in ways) _chip(t, way)],
        ),
      ],
    );
  }

  Widget _chip(AppTokens t, _Way way) {
    final on = way.line.id == track.id && way.dir == dir;
    return Material(
      color: on ? t.brandSoft : t.surface,
      shape: StadiumBorder(side: BorderSide(color: on ? t.brand : t.border)),
      child: InkWell(
        key: ValueKey('junction-${way.station}'),
        customBorder: const StadiumBorder(),
        onTap: () => onSelected(way),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
          child: Text(
            '${way.station} 방면 · ${_lineLabel(way.line)}',
            style: AppType.chip.copyWith(
              fontSize: 12.5,
              color: on ? t.inkOnTint : t.ink,
            ),
          ),
        ),
      ),
    );
  }
}

class _ArrowButton extends StatelessWidget {
  const _ArrowButton({
    super.key,
    required this.icon,
    required this.tooltip,
    required this.onPressed,
  });
  final IconData icon;
  final String tooltip;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) => IconButton.filledTonal(
    tooltip: tooltip,
    onPressed: onPressed,
    style: IconButton.styleFrom(minimumSize: const Size(56, 48)),
    icon: Icon(icon, size: 28),
  );
}

/// 범례: ● 현재 ● 하차 ○ 보는 중 ◎ 환승
class _Legend extends StatelessWidget {
  const _Legend({required this.lineColor});
  final Color lineColor;

  @override
  Widget build(BuildContext context) {
    final t = AppTokens.of(context);
    final style = TextStyle(fontSize: 11, color: t.inkSub);
    Widget dot(Color fill, Color ring) => Container(
      width: 10,
      height: 10,
      decoration: BoxDecoration(
        color: fill,
        shape: BoxShape.circle,
        border: Border.all(color: ring, width: 2),
      ),
    );
    return Wrap(
      alignment: WrapAlignment.center,
      crossAxisAlignment: WrapCrossAlignment.center,
      spacing: 6,
      runSpacing: 4,
      children: <Widget>[
        dot(t.brand, t.brand),
        Text('현재', style: style),
        const SizedBox(width: 4),
        dot(_destinationYellow, t.brandStrong),
        Text('하차', style: style),
        const SizedBox(width: 4),
        dot(t.surface, t.inkMuted),
        Text('보는 중', style: style),
        const SizedBox(width: 4),
        dot(t.surface, t.ink),
        Text('환승역', style: style),
      ],
    );
  }
}

/// 사용자가 둘러보고 있는 역을 알려주는 회색 알약.
class _BrowsingPill extends StatelessWidget {
  const _BrowsingPill({super.key, required this.station, this.detail});
  final String station;
  final String? detail;

  @override
  Widget build(BuildContext context) {
    final t = AppTokens.of(context);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
      decoration: BoxDecoration(
        color: t.surface,
        borderRadius: BorderRadius.circular(AppTokens.rChip),
        border: Border.all(color: t.borderStrong),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          Icon(Icons.visibility_outlined, size: 16, color: t.inkSub),
          const SizedBox(width: 6),
          Flexible(
            child: Text(
              detail == null ? '보고 있는 역 · $station' : '$station · $detail',
              overflow: TextOverflow.ellipsis,
              style: AppType.captionStrong.copyWith(color: t.inkSub),
            ),
          ),
        ],
      ),
    );
  }
}

/// 호선 노선도: 선로, 역, 비스듬한 역 이름, 환승 배지, 현재/보는 중 표시.
/// 노선도에 겹쳐 그리는 내 여정
class _Ride {
  const _Ride({
    required this.passed,
    required this.ahead,
    required this.train,
    required this.moving,
    required this.stations,
  });

  final List<Path> passed;
  final List<Path> ahead;
  final Offset? train;
  final bool moving;

  /// 지금 역부터 내릴 역까지. 나머지 역은 흐리게 그린다.
  final Set<String> stations;
}

/// 내 열차: 깜빡이는 원 안의 열차 그림과 '지금 여기' 말풍선.
/// [bubble] 은 말풍선을 둘 쪽 (역 이름과 겹치지 않는 쪽).
void _paintTrain(
  Canvas canvas,
  Offset p,
  Offset bubble,
  AppTokens t,
  double pulse,
) {
  canvas.drawCircle(
    p,
    20 + pulse * 14,
    Paint()..color = t.brand.withValues(alpha: 0.35 * (1 - pulse)),
  );
  canvas.drawCircle(p, 20, Paint()..color = t.surface);
  canvas.drawCircle(p, 17, Paint()..color = t.brand);
  final icon = TextPainter(
    text: TextSpan(
      text: String.fromCharCode(Icons.train.codePoint),
      style: TextStyle(
        fontFamily: Icons.train.fontFamily,
        package: Icons.train.fontPackage,
        fontSize: 22,
        height: 1,
        color: t.onBrand,
      ),
    ),
    textDirection: TextDirection.ltr,
  )..layout();
  icon.paint(canvas, p - Offset(icon.width / 2, icon.height / 2));

  final text = TextPainter(
    text: TextSpan(
      text: '지금 여기',
      style: TextStyle(
        color: t.surface,
        fontSize: 14,
        height: 1.2,
        fontWeight: FontWeight.w800,
        fontFamily: AppType.family,
        fontFamilyFallback: AppType.fallback,
      ),
    ),
    textDirection: TextDirection.ltr,
  )..layout();
  final size = Size(text.width + 20, text.height + 12);
  final center =
      p +
      Offset(
        bubble.dx * (30 + size.width / 2),
        bubble.dy * (30 + size.height / 2),
      );
  final fill = Paint()..color = t.ink;
  final side = Offset(bubble.dy, bubble.dx) * 6;
  final base = p + bubble * 31;
  canvas.drawPath(
    Path()
      ..moveTo(p.dx + bubble.dx * 23, p.dy + bubble.dy * 23)
      ..lineTo(base.dx + side.dx, base.dy + side.dy)
      ..lineTo(base.dx - side.dx, base.dy - side.dy)
      ..close(),
    fill,
  );
  canvas.drawRRect(
    RRect.fromRectAndRadius(
      Rect.fromCenter(center: center, width: size.width, height: size.height),
      const Radius.circular(10),
    ),
    fill,
  );
  text.paint(canvas, center - Offset(text.width / 2, text.height / 2));
}

class _DiagramPainter extends CustomPainter {
  _DiagramPainter({
    required this.diagram,
    required this.ride,
    required this.current,
    required this.next,
    required this.destination,
    required this.browsed,
    required this.pulse,
    required this.tokens,
  });

  final LineDiagram diagram;

  /// 여정 중이 아니거나 다른 호선을 보는 중이면 null
  final _Ride? ride;
  final String current;
  final String next;
  final String destination;
  final String? browsed;
  final double pulse;
  final AppTokens tokens;

  static const double _labelAngle = -0.7; // 약 40도

  @override
  void paint(Canvas canvas, Size size) {
    final ride = this.ride;
    for (final (path, color) in diagram.paths) {
      canvas.drawPath(
        path,
        Paint()
          // 여정 중에는 내가 가는 길만 또렷하게 남긴다.
          ..color = ride == null ? color : color.withValues(alpha: 0.22)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 8
          ..strokeCap = StrokeCap.round
          ..strokeJoin = StrokeJoin.round,
      );
    }
    if (ride != null) {
      Paint pen(Color color, double width) => Paint()
        ..color = color
        ..style = PaintingStyle.stroke
        ..strokeWidth = width
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round;
      for (final path in ride.ahead) {
        canvas.drawPath(path, pen(diagram.paths.first.$2, 12));
      }
      for (final path in ride.passed) {
        canvas.drawPath(path, pen(tokens.borderStrong, 8));
      }
    }

    for (final entry in diagram.positions.entries) {
      final name = entry.key;
      final p = entry.value;
      final side = diagram.sides[name] ?? LabelSide.above;
      final transfers = diagram.transfers[name] ?? const <SubwayLine>[];
      final faded = ride != null && !ride.stations.contains(name);
      // 여정 중에는 동그라미 대신 열차 그림으로 현재 위치를 그린다.
      final isCurrent = name == current && ride == null;
      final isHere = name == current && ride != null;
      final isDestination = name == destination && !isCurrent;
      final isNext = name == next && !isCurrent && !isDestination;
      final isBrowsed = name == browsed;

      // 환승 배지: 이름 반대쪽에 쌓는다.
      if (!faded) _badges(canvas, p, side, transfers);

      if (isBrowsed) {
        canvas.drawCircle(
          p,
          20,
          Paint()
            ..color = tokens.inkMuted.withValues(alpha: 0.10 + 0.22 * pulse),
        );
        canvas.drawCircle(
          p,
          15,
          Paint()
            ..color = tokens.inkMuted.withValues(alpha: 0.35 + 0.65 * pulse)
            ..style = PaintingStyle.stroke
            ..strokeWidth = 3,
        );
      }

      if (isCurrent) {
        canvas.drawCircle(
          p,
          15 + pulse * 12,
          Paint()..color = tokens.brand.withValues(alpha: 0.30 * (1 - pulse)),
        );
        canvas.drawCircle(
          p,
          15,
          Paint()..color = tokens.brand.withValues(alpha: 0.25),
        );
        canvas.drawCircle(p, 10, Paint()..color = tokens.brand);
        canvas.drawCircle(
          p,
          3.5 + pulse * 1.2,
          Paint()..color = tokens.onBrand,
        );
      } else if (isDestination) {
        canvas.drawCircle(p, 9, Paint()..color = _destinationYellow);
        canvas.drawCircle(
          p,
          9,
          Paint()
            ..color = tokens.brandStrong
            ..style = PaintingStyle.stroke
            ..strokeWidth = 3,
        );
      } else {
        final transfer = transfers.isNotEmpty;
        final r = transfer ? 7.5 : 6.0;
        canvas.drawCircle(p, r, Paint()..color = tokens.surface);
        canvas.drawCircle(
          p,
          r,
          Paint()
            ..color = isBrowsed
                ? tokens.inkSub
                : transfer
                ? tokens.ink
                : (diagram.paths.first.$2)
            ..style = PaintingStyle.stroke
            ..strokeWidth = isNext ? 3.5 : 2.5,
        );
      }

      _label(
        canvas,
        name,
        p,
        side,
        emphasized: isCurrent || isHere || isBrowsed || isDestination,
        color: isCurrent || isHere
            ? tokens.brandStrong
            : isBrowsed
            ? tokens.inkSub
            : faded
            ? tokens.inkMuted.withValues(alpha: 0.6)
            : tokens.ink,
      );
    }

    final train = ride?.train;
    if (train != null) {
      final side = diagram.sides[current] ?? LabelSide.above;
      _paintTrain(
        canvas,
        train,
        switch (side) {
          LabelSide.above => const Offset(0, 1),
          LabelSide.below => const Offset(0, -1),
          LabelSide.right => const Offset(-1, 0),
          LabelSide.left => const Offset(1, 0),
        },
        tokens,
        pulse,
      );
    }
  }

  void _badges(
    Canvas canvas,
    Offset p,
    LabelSide side,
    List<SubwayLine> lines,
  ) {
    for (var i = 0; i < lines.length; i++) {
      final d = 20.0 + i * 19;
      final c = switch (side) {
        LabelSide.above => p + Offset(0, d),
        LabelSide.below => p - Offset(0, d),
        LabelSide.right => p - Offset(d, 0),
        LabelSide.left => p + Offset(d, 0),
      };
      final line = lines[i];
      canvas.drawCircle(c, 8.5, Paint()..color = line.color);
      final text = line.badge.length <= 2
          ? line.badge
          : line.badge.substring(0, 1);
      final tp = TextPainter(
        text: TextSpan(
          text: text,
          style: TextStyle(
            color: Colors.white,
            fontSize: text.length > 1 ? 8 : 10,
            fontWeight: FontWeight.w800,
            fontFamily: AppType.family,
            fontFamilyFallback: AppType.fallback,
            height: 1,
          ),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      tp.paint(canvas, c - Offset(tp.width / 2, tp.height / 2));
    }
  }

  void _label(
    Canvas canvas,
    String name,
    Offset p,
    LabelSide side, {
    required bool emphasized,
    required Color color,
  }) {
    final tp = TextPainter(
      text: TextSpan(
        text: name,
        style: TextStyle(
          fontSize: emphasized ? 15 : 12.5,
          fontWeight: emphasized ? FontWeight.w800 : FontWeight.w600,
          color: color,
          fontFamily: AppType.family,
          fontFamilyFallback: AppType.fallback,
        ),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    final ring = emphasized ? 18.0 : 11.0;
    switch (side) {
      case LabelSide.above:
        canvas
          ..save()
          ..translate(p.dx + 2, p.dy - ring)
          ..rotate(_labelAngle);
        tp.paint(canvas, Offset(0, -tp.height / 2));
        canvas.restore();
      case LabelSide.below:
        canvas
          ..save()
          ..translate(p.dx - 2, p.dy + ring)
          ..rotate(_labelAngle);
        tp.paint(canvas, Offset(-tp.width, -tp.height / 2));
        canvas.restore();
      case LabelSide.right:
        tp.paint(canvas, Offset(p.dx + ring + 2, p.dy - tp.height / 2));
      case LabelSide.left:
        tp.paint(
          canvas,
          Offset(p.dx - ring - 2 - tp.width, p.dy - tp.height / 2),
        );
    }
  }

  @override
  bool shouldRepaint(covariant _DiagramPainter old) => true;
}
