import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart' show TimeOfDay;

import 'seoul_subway.dart';
import 'station_search.dart';

/// 노선도에 그릴 한 칸.
class TripStop {
  const TripStop({
    required this.step,
    required this.name,
    required this.eta,
    required this.isBoarding,
    required this.isCurrent,
    required this.isDestination,
  });

  final int step;
  final String name;
  final String eta;
  final bool isBoarding;
  final bool isCurrent;
  final bool isDestination;
}

/// Selected journey and verified train position. ETA helpers are estimates only.
class TripState extends ChangeNotifier {
  SubwayLine _line = SeoulSubway.line2;
  int _boardingIndex = SeoulSubway.line2.indexOf('강남');

  /// true 면 역 번호가 커지는 방향으로 이동
  bool _forward = true;

  /// 탑승역에서 하차역까지의 정거장 수
  int _destOffset = 4;

  /// 탑승역에서 현재까지 이동한 정거장 수
  int _progress = 2;

  bool _alertOneStopBefore = true;
  bool _alertOneMinuteBefore = true;
  bool _notificationAllowed = false;
  bool _showOneMinuteBanner = false;

  /// 실시간 위치 API로 특정 열차를 골라 추적 중이면 그 열차 번호가 들어간다.
  /// null 이면 데모(가짜) 이동 상태라는 뜻이다.
  String? _trackedTrainNo;
  DateTime? _positionUpdatedAt;

  /// 실제로 확인한 마지막 위치. 시간으로 어림해 앞서간 만큼은 되돌릴 수 있다.
  int _confirmed = 0;
  bool _estimated = false;

  int? _minutesLeft;
  DateTime? _arriveAt;
  double _between = 0;
  int? _trainStep;
  bool _entering = false;

  /// 지금 역과 다음 역 사이 어디쯤인지 (0 = 역에 서 있음)
  double get between => arrived ? 0 : _between;
  bool get isMoving => between > 0;

  /// 열차가 실제로 있는 곳 (탄 역에서 몇 정거장 째). 아직 안 온 열차면 음수다.
  int get trainStep => _trainStep ?? _progress;

  /// 탄다고 한 역에 열차가 아직 들어오지 않았는지
  bool get isWaiting =>
      _progress == 0 && (trainStep < 0 || (trainStep == 0 && _entering));

  /// 지금 어디인지 짧게.
  /// '용산으로 오는 중 · 2정거장 전' / '곧 용산 도착' / '지금 용산' / '용산 → 남영 이동 중'
  String get whereLabel {
    if (isWaiting) {
      final away = -trainStep;
      return away > 1 || (away == 1 && !isMoving)
          ? '${towardLabel(boardingName)} 오는 중 · $away정거장 전'
          : '곧 $boardingName 도착';
    }
    if (_entering && !arrived) return '곧 $currentName 도착';
    return isMoving
        ? '$currentName → $nextStationName 이동 중'
        : '지금 $currentName';
  }

  /// 열차 위치로 계산한 남은 시간을 반영한다.
  void updateClock({
    required int minutesLeft,
    required DateTime arriveAt,
    required double between,
    int? trainStep,
    bool entering = false,
  }) {
    if (minutesLeft == _minutesLeft &&
        arriveAt == _arriveAt &&
        trainStep == _trainStep &&
        entering == _entering &&
        (between - _between).abs() < 0.02) {
      return;
    }
    _minutesLeft = minutesLeft;
    _arriveAt = arriveAt;
    _between = between;
    _trainStep = trainStep;
    _entering = entering;
    notifyListeners();
  }

  void _clearClock() {
    _minutesLeft = null;
    _arriveAt = null;
    _between = 0;
    _trainStep = null;
    _entering = false;
  }

  /// 지금 위치가 실시간 정보가 아니라 걸린 시간으로 어림한 것인지
  bool get isEstimated => _estimated;
  String? get trackedTrainNo => _trackedTrainNo;
  bool get isTrackingLiveTrain => _trackedTrainNo != null;

  /// 탑승 시각. 사용자가 고르지 않으면 현재 시각을 그대로 쓴다.
  TimeOfDay _boardingTime = TimeOfDay.now();
  static const int _minutesPerStop = 2;

  TimeOfDay get boardingTime => _boardingTime;

  SubwayLine get line => _line;
  bool get forward => _forward;
  int get boardingIndex => _boardingIndex;
  int get destOffset => _destOffset;
  int get progress => _progress;

  bool get alertOneStopBefore => _alertOneStopBefore;
  bool get alertOneMinuteBefore => _alertOneMinuteBefore;
  bool get notificationAllowed => _notificationAllowed;
  bool get showOneMinuteBanner => _showOneMinuteBanner;

  // ── 역 계산 ───────────────────────────────────────────────────

  /// 탑승역에서 [step] 정거장 뒤의 역 번호. 순환선은 한 바퀴 안에서 돈다.
  int indexAtStep(int step) {
    final int n = _line.stations.length;
    final int raw = _boardingIndex + (_forward ? step : -step);
    if (_line.isLoop) return ((raw % n) + n) % n;
    return raw.clamp(0, n - 1);
  }

  String stationAtStep(int step) => _line.stations[indexAtStep(step)];

  /// 현재 방향으로 더 갈 수 있는 최대 정거장 수
  int get maxStep {
    final int n = _line.stations.length;
    if (_line.isLoop) return n - 1;
    return _forward ? n - 1 - _boardingIndex : _boardingIndex;
  }

  String get boardingName => _line.stations[_boardingIndex];
  String get destinationName => stationAtStep(_destOffset);
  String get currentName => stationAtStep(_progress);

  /// 이 방향의 종착역
  String get terminalName {
    if (_line.isLoop) {
      // 역 번호가 커지는 쪽이 내선순환이다.
      return _forward
          ? (_line.inboundLabel ?? '내선')
          : (_line.outboundLabel ?? '외선');
    }
    return _forward ? _line.stations.last : _line.stations.first;
  }

  /// 방향 표시 이름 (예: '사당 방면', '내선순환')
  String get directionLabel =>
      _line.isLoop ? '$terminalName순환' : '$terminalName 방면';

  String get nextStationName =>
      stationAtStep(_progress + 1 <= maxStep ? _progress + 1 : _progress);

  int get stopsLeft => (_destOffset - _progress).clamp(0, maxStep);
  bool get arrived => _progress >= _destOffset;

  /// 내리지 못하고 지나쳤는지
  bool get passedStop => _progress > _destOffset;
  String get minutesLeftLabel =>
      '${_minutesLeft ?? stopsLeft * _minutesPerStop}분';

  /// 예시 도착 시각 (탑승 시각 + 정거장 × 2분)
  String etaAtStep(int step) {
    final int total =
        _boardingTime.hour * 60 + _boardingTime.minute + step * _minutesPerStop;
    final int h = (total ~/ 60) % 24;
    final int m = total % 60;
    return '${h.toString().padLeft(2, '0')}:${m.toString().padLeft(2, '0')}';
  }

  String get boardingEta => etaAtStep(0);

  /// 탑승 시각을 '오후 06:32' 형태로
  String get boardingClockLabel {
    final int h = _boardingTime.hour;
    final String ampm = h < 12 ? '오전' : '오후';
    final int h12 = h % 12 == 0 ? 12 : h % 12;
    return '$ampm ${h12.toString().padLeft(2, '0')}:'
        '${_boardingTime.minute.toString().padLeft(2, '0')}';
  }

  String get destinationEta {
    final at = _arriveAt;
    if (at == null) return etaAtStep(_destOffset);
    return '${at.hour.toString().padLeft(2, '0')}:'
        '${at.minute.toString().padLeft(2, '0')}';
  }

  /// 하차역으로 고를 수 있는 역들 (탑승역 다음 역부터 종점까지)
  /// [query] 는 한글·초성(ㅅㄱ)·영어(singil) 모두 된다.
  List<TripStop> selectableStops({String query = ''}) {
    final List<TripStop> out = <TripStop>[];
    for (int step = 1; step <= maxStep; step++) {
      final String name = stationAtStep(step);
      out.add(
        TripStop(
          step: step,
          name: name,
          eta: etaAtStep(step),
          isBoarding: false,
          isCurrent: step == _progress,
          isDestination: step == _destOffset,
        ),
      );
    }
    if (query.trim().isEmpty) return out;
    return StationSearch.filter(out, query, (stop) => stop.name);
  }

  /// 노선도에 그릴 구간. 역이 많은 노선은 가운데를 접어서 보여준다.
  /// 반환값의 null 은 '생략된 구간'을 뜻한다.
  List<TripStop?> timelineStops() {
    final Set<int> keep = <int>{0, _destOffset, _progress};
    for (int s = _destOffset - 3; s < _destOffset; s++) {
      if (s > 0) keep.add(s);
    }
    for (final int s in <int>[_progress - 1, _progress + 1]) {
      if (s > 0 && s < _destOffset) keep.add(s);
    }

    final List<int> steps =
        keep.where((int s) => s >= 0 && s <= _destOffset).toList()..sort();

    final List<TripStop?> out = <TripStop?>[];
    int? previous;
    for (final int step in steps) {
      if (previous != null && step - previous > 1) out.add(null);
      out.add(
        TripStop(
          step: step,
          name: stationAtStep(step),
          eta: etaAtStep(step),
          isBoarding: step == 0,
          isCurrent: step == _progress,
          isDestination: step == _destOffset,
        ),
      );
      previous = step;
    }
    return out;
  }

  // ── 변경 ──────────────────────────────────────────────────────

  /// Start a fresh selection even when the same station/direction is reused.
  void prepareBoarding({
    required SubwayLine line,
    required String station,
    required bool forward,
  }) {
    final index = line.indexOf(station);
    if (index < 0) throw ArgumentError.value(station, 'station');
    _line = line;
    _boardingIndex = index;
    _forward = forward;
    if (!canGo(_forward)) _forward = !_forward;
    _progress = 0;
    _confirmed = 0;
    _estimated = false;
    _clearClock();
    _destOffset = maxStep.clamp(1, 4);
    _boardingTime = TimeOfDay.now();
    _trackedTrainNo = null;
    _showOneMinuteBanner = false;
    notifyListeners();
  }

  void selectLine(SubwayLine line) {
    if (line.id == _line.id) return;
    _line = line;
    // 노선이 바뀌면 탑승역·하차역을 그 노선 기준으로 다시 잡는다.
    _boardingIndex = (line.stations.length * 0.4).round();
    _forward = true;
    _progress = 0;
    _confirmed = 0;
    _estimated = false;
    _clearClock();
    _destOffset = maxStep >= 4 ? 4 : maxStep;
    _showOneMinuteBanner = false;
    _trackedTrainNo = null;
    notifyListeners();
  }

  void selectBoardingStation(String name) {
    final int i = _line.indexOf(name);
    if (i < 0 || i == _boardingIndex) return;
    _boardingIndex = i;
    if (!_line.isLoop && maxStep == 0) _forward = !_forward;
    _progress = 0;
    _confirmed = 0;
    _estimated = false;
    _clearClock();
    _destOffset = maxStep >= 4 ? 4 : maxStep;
    _showOneMinuteBanner = false;
    _trackedTrainNo = null;
    notifyListeners();
  }

  void setBoardingTime(TimeOfDay time) {
    if (time == _boardingTime) return;
    _boardingTime = time;
    notifyListeners();
  }

  void setForward(bool value) {
    if (value == _forward) return;
    _forward = value;
    _progress = 0;
    _confirmed = 0;
    _estimated = false;
    _clearClock();
    _destOffset = maxStep >= 4 ? 4 : maxStep;
    _showOneMinuteBanner = false;
    _trackedTrainNo = null;
    notifyListeners();
  }

  /// 실시간 위치 API에서 고른 실제 열차를 기준으로 탑승역·방향을 맞추고
  /// 그 열차 번호로 추적을 시작한다. [currentIndex] 는 그 열차가 지금
  /// 있는 역의 노선상 인덱스, [movingForward] 는 역 번호가 커지는 방향으로
  /// 가고 있는지 여부다.
  void startTrackingTrain({
    required String trainNo,
    required int currentIndex,
    required bool movingForward,
    bool preserveBoarding = false,
  }) {
    _trackedTrainNo = trainNo;
    _positionUpdatedAt = DateTime.now();
    if (!preserveBoarding) _boardingIndex = currentIndex;
    _forward = movingForward;
    _progress = 0;
    _confirmed = 0;
    _estimated = false;
    _clearClock();
    _destOffset = maxStep >= 4 ? 4 : maxStep;
    _showOneMinuteBanner = false;
    notifyListeners();
  }

  /// 추적 중인 열차의 실시간 위치를 반영해 진행 상태를 갱신한다.
  void updateTrackedPosition(int currentIndex) {
    if (_trackedTrainNo == null) return;
    if (currentIndex < 0 || currentIndex >= _line.stations.length) return;
    final int n = _line.stations.length;
    int steps;
    if (_line.isLoop) {
      final int diff = currentIndex - _boardingIndex;
      steps = _forward ? ((diff % n) + n) % n : ((-diff % n) + n) % n;
    } else {
      steps = _forward
          ? currentIndex - _boardingIndex
          : _boardingIndex - currentIndex;
    }
    // Ignore stale/reversed positions and implausible loop wraparounds.
    final elapsed = DateTime.now().difference(
      _positionUpdatedAt ?? DateTime.now(),
    );
    final maximumAdvance = 5 + elapsed.inMinutes * 3;
    if (steps < _confirmed || steps - _confirmed > maximumAdvance) return;
    _progress = steps.clamp(0, maxStep);
    _confirmed = _progress;
    _estimated = false;
    _positionUpdatedAt = DateTime.now();
    notifyListeners();
  }

  void stopTrackingTrain() {
    if (_trackedTrainNo == null) return;
    _trackedTrainNo = null;
    notifyListeners();
  }

  /// 사용자가 알려준 현재 역. 어림이 앞서갔을 수 있어 뒤로도 고칠 수 있다.
  void setManualPosition(int step) {
    if (_trackedTrainNo != null || step < 0 || step > _destOffset) return;
    _progress = step;
    _confirmed = step;
    _estimated = false;
    notifyListeners();
  }

  /// 실시간 위치를 모를 때 걸린 시간으로 어림한 위치. 앞으로만 간다.
  void estimatePosition(int step) {
    if (step <= _progress || step > _destOffset) return;
    _progress = step;
    _estimated = true;
    notifyListeners();
  }

  /// 이 방향으로 갈 수 있는 역이 있는지 (종착역에서 탔을 때 방지)
  bool canGo(bool forwardValue) {
    if (_line.isLoop) return true;
    return forwardValue
        ? _boardingIndex < _line.stations.length - 1
        : _boardingIndex > 0;
  }

  String terminalFor(bool forwardValue) {
    if (_line.isLoop) {
      return '${forwardValue ? _line.inboundLabel : _line.outboundLabel}순환';
    }
    return forwardValue ? _line.stations.last : _line.stations.first;
  }

  String nextStationFor(bool forwardValue) {
    final int n = _line.stations.length;
    int raw = _boardingIndex + (forwardValue ? 1 : -1);
    if (_line.isLoop) raw = ((raw % n) + n) % n;
    if (raw < 0 || raw >= n) return '-';
    return _line.stations[raw];
  }

  void selectDestinationStep(int step) {
    if (step <= 0 || step > maxStep || step == _destOffset) return;
    _destOffset = step;
    if (_progress >= _destOffset) _progress = 0;
    _clearClock();
    notifyListeners();
  }

  void toggleOneStopBefore(bool value) {
    _alertOneStopBefore = value;
    notifyListeners();
  }

  void toggleOneMinuteBefore(bool value) {
    _alertOneMinuteBefore = value;
    notifyListeners();
  }

  void allowNotification() {
    _notificationAllowed = true;
    notifyListeners();
  }

  /// 데모 이동: 하차역 한 정거장 전까지 단번에 이동시킨다.
  void advanceToOneStopBefore() {
    _progress = _destOffset - 1;
    notifyListeners();
  }

  void setOneMinuteBanner(bool value) {
    _showOneMinuteBanner = value;
    notifyListeners();
  }

  void completeArrival() {
    _progress = _destOffset;
    _showOneMinuteBanner = false;
    notifyListeners();
  }

  /// 프로토타입을 처음 상태로 되돌린다.
  void reset() {
    _line = SeoulSubway.line2;
    _boardingIndex = SeoulSubway.line2.indexOf('강남');
    _forward = true;
    _destOffset = 4;
    _progress = 2;
    _boardingTime = TimeOfDay.now();
    _trackedTrainNo = null;
    _alertOneStopBefore = true;
    _alertOneMinuteBefore = true;
    _notificationAllowed = false;
    _showOneMinuteBanner = false;
    notifyListeners();
  }
}
