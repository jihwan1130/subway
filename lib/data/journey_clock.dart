import 'dart:math' as math;

/// 열차가 그 역에서 어떤 상태인지 (서버의 trainSttus)
enum TrainPhase {
  /// 역으로 들어오는 중
  entering,

  /// 역에 서 있음
  stopped,

  /// 역을 떠나 다음 역으로 가는 중
  departed,
}

/// 마지막으로 확인한 열차 위치와 그 시각으로 남은 시간·다음 조회 시각을 계산한다.
///
/// 시각은 앱이 받은 때가 아니라 서버가 위치를 기록한 때를 쓴다. 서버 정보는
/// 보통 1분쯤 늦게 오므로, 그만큼을 이미 지난 시간으로 쳐야 실제와 맞는다.
class JourneyClock {
  JourneyClock({
    required this.step,
    required this.phase,
    required this.at,
    required this.destination,
    required this.hop,
  });

  /// 탄 역에서 몇 정거장 째인지. 아직 탄 역에 안 온 열차면 음수.
  final int step;
  final TrainPhase phase;
  final DateTime at;

  /// 내릴 역이 몇 정거장 째인지
  final int destination;

  /// k 번째 역 도착부터 k+1 번째 역 도착까지 (분)
  final double Function(int k) hop;

  /// 역에 서 있는 시간, 들어와서 서기까지의 시간 (분)
  static const double _dwell = 0.5;
  static const double _enter = 0.3;

  static Duration _min(double minutes) =>
      Duration(milliseconds: (minutes * 60000).round());

  double get _toNext => switch (phase) {
    TrainPhase.entering => _enter + hop(step),
    TrainPhase.stopped => hop(step),
    TrainPhase.departed => math.max(0.3, hop(step) - _dwell),
  };

  /// [target] 번째 역에 도착할 예상 시각 ([step] 보다 뒤의 역)
  DateTime arrivalAt(int target) {
    var minutes = _toNext;
    for (var k = step + 1; k < target; k++) {
      minutes += hop(k);
    }
    return at.add(_min(minutes));
  }

  /// 아직 [step] 번째 역에 들어오는 중인지. 실시간이 아니면 들어올 시간이
  /// 지났는지로 판단한다.
  bool isEntering(DateTime now, {required bool live}) =>
      phase == TrainPhase.entering &&
      (live || now.isBefore(at.add(_min(_enter))));

  /// 시간만으로 어림한 지금 위치
  int stepAt(DateTime now) {
    var here = step;
    while (here < destination && !arrivalAt(here + 1).isAfter(now)) {
      here++;
    }
    return here;
  }

  /// [target] 번째 역에 도착할 예상 시각. [live] 면 다음 역에 왔다고 확인되기
  /// 전까지 뒤로 밀린다.
  DateTime expectedAt(int target, DateTime now, {required bool live}) {
    if (target <= step) return now;
    if (!live) return arrivalAt(target);
    final soonest = now.add(_min(0.3));
    final next = arrivalAt(step + 1);
    var minutes = 0.0;
    for (var k = step + 1; k < target; k++) {
      minutes += hop(k);
    }
    return (next.isAfter(soonest) ? next : soonest).add(_min(minutes));
  }

  /// 서버가 같은 위치만 계속 보내서 믿을 수 없는지. [seen] 은 이 위치를 앱이
  /// 처음 받은 때다. 출발역에서는 열차가 오래 서 있기도 하므로 더 기다린다.
  bool isStuck(DateTime now, DateTime seen) {
    if (step < 0 || step >= destination) return false;
    final limit = Duration(minutes: step == 0 ? 10 : 3);
    return now.difference(arrivalAt(step + 1)) > limit &&
        now.difference(seen) > limit;
  }

  /// 내릴 역까지 남은 시간 (분). [live] 면 열차가 다음 역에 왔다고 확인되기 전에는
  /// 그 역을 지난 것으로 치지 않는다. 열차가 늦으면 남은 시간도 줄지 않는다.
  double remaining(DateTime now, {required bool live}) {
    if (step >= destination) return 0;
    final at = expectedAt(destination, now, live: live);
    return math.max(0, at.difference(now).inMilliseconds / 60000);
  }

  /// 지금 역과 다음 역 사이 어디쯤인지 (0 = 역에 있음, 1 = 다음 역).
  double between(DateTime now, {required bool live}) {
    final here = live ? step : stepAt(now);
    if (here >= destination) return 0;
    if (here == step && phase != TrainPhase.departed && live) return 0;
    final end = arrivalAt(here + 1);
    final travel = _min(math.max(0.3, hop(here) - _dwell));
    final gone = 1 - end.difference(now).inMilliseconds / travel.inMilliseconds;
    if (gone <= 0) {
      // '출발' 을 확인했으면 막 떠난 것이라도 역에서 벗어나 보이게 한다.
      return here == step && phase == TrainPhase.departed ? 0.12 : 0;
    }
    // 도착이 확인되기 전에는 다음 역에 닿은 것처럼 그리지 않는다.
    return gone.clamp(0.12, 0.88);
  }

  /// 다음에 서버에 물어볼 때.
  ///
  /// 다음 역 도착 예상 10초 전까지는 묻지 않고, 그때부터는 역이 바뀔 때까지
  /// 10초마다 묻는다. 내릴 때가 가까우면 ([near]) 30초 전부터 묻는다.
  /// 열차가 3분 넘게 늦으면 20초마다로 늦춘다.
  DateTime nextCheck(DateTime now, {required bool near}) {
    const often = Duration(seconds: 10);
    if (step >= destination) return now.add(const Duration(seconds: 20));
    final due = arrivalAt(step + 1);
    final first = due.subtract(near ? const Duration(seconds: 30) : often);
    if (first.difference(now) > often) return first;
    return now.add(
      now.difference(due) > const Duration(minutes: 3)
          ? const Duration(seconds: 20)
          : often,
    );
  }
}

/// 남은 시간을 분 단위로 보여줄 때 숫자가 오르내리지 않게 한다.
/// 줄어드는 것은 바로 반영하고, 늘어나는 것은 2분 넘게 늦어졌을 때만 반영한다.
class SteadyMinutes {
  int? _shown;

  int? get shown => _shown;
  void reset() => _shown = null;

  int update(double minutes) {
    final next = math.max(1, minutes.ceil());
    final shown = _shown;
    if (shown == null || next < shown || next >= shown + 2) _shown = next;
    return _shown!;
  }
}
