import 'package:flutter_test/flutter_test.dart';
import 'package:subway/data/journey_clock.dart';
import 'package:subway/data/seoul_realtime_service.dart';
import 'package:subway/data/seoul_subway.dart';
import 'package:subway/screens/transit_map.dart';

void main() {
  final t0 = DateTime(2026, 12, 11, 9);
  DateTime after(int seconds) => t0.add(Duration(seconds: seconds));

  /// 한 정거장 1분 30초, 4정거장 뒤에 내린다.
  JourneyClock clock(TrainPhase phase, {int step = 0}) => JourneyClock(
    step: step,
    phase: phase,
    at: t0,
    destination: 4,
    hop: (_) => 1.5,
  );

  test('asks again ten seconds before the next stop, then every ten', () {
    final c = clock(TrainPhase.stopped);
    int wait(int seconds, {bool near = false}) => c
        .nextCheck(after(seconds), near: near)
        .difference(after(seconds))
        .inSeconds;
    // 1분 30초 구간: 1분 20초 뒤에 조회
    expect(wait(0), 80);
    // 정보가 40초 늦게 왔으면 그만큼 빨리
    expect(wait(40), 40);
    // 역이 그대로면 10초 간격
    expect(wait(80), 10);
    expect(wait(120), 10);
    // 내릴 때가 가까우면 30초 전부터
    expect(wait(0, near: true), 60);
    // 한참 멈춰 있으면 20초 간격
    expect(wait(90 + 200), 20);
  });

  test('remaining time follows the train, not the boarding time', () {
    final c = clock(TrainPhase.stopped);
    expect(c.remaining(t0, live: true), closeTo(6, 0.01));
    expect(c.remaining(after(60), live: true), closeTo(5, 0.01));
    // 열차가 안 움직이면 남은 시간도 더 줄지 않는다.
    final stuck = c.remaining(after(200), live: true);
    expect(stuck, closeTo(4.8, 0.01));
    expect(c.remaining(after(600), live: true), stuck);
    // 실시간이 아니면 시간대로 흐른다.
    expect(c.remaining(after(200), live: false), closeTo(6 - 200 / 60, 0.01));
    expect(c.stepAt(after(200)), 2);
    expect(c.stepAt(after(9999)), 4);
  });

  test('expected arrival slides only while the train is confirmed live', () {
    final c = clock(TrainPhase.stopped);
    expect(c.expectedAt(4, t0, live: true), after(360));
    expect(c.expectedAt(3, after(60), live: false), after(270));
    // 늦으면 실시간일 때만 뒤로 밀린다: 다음 역까지 18초 + 남은 세 구간
    expect(c.expectedAt(4, after(200), live: true), after(200 + 18 + 270));
    expect(c.expectedAt(4, after(200), live: false), after(360));
  });

  test('a position that never changes stops being trusted', () {
    final c = clock(TrainPhase.stopped, step: 1);
    expect(c.isStuck(after(90 + 170), t0), isFalse);
    expect(c.isStuck(after(90 + 190), t0), isTrue);
    // 서버 기록이 낡았어도 앱이 막 받은 위치면 조금 더 지켜본다.
    expect(c.isStuck(after(280), after(270)), isFalse);
    // 출발역에서는 오래 서 있을 수 있고, 아직 안 온 열차는 따지지 않는다.
    expect(clock(TrainPhase.stopped).isStuck(after(400), t0), isFalse);
    expect(clock(TrainPhase.stopped).isStuck(after(700), t0), isTrue);
    expect(
      clock(TrainPhase.stopped, step: -1).isStuck(after(9999), t0),
      isFalse,
    );
  });

  test('minutes do not bounce', () {
    final m = SteadyMinutes();
    expect(m.update(5.2), 6);
    expect(m.update(4.9), 5);
    expect(m.update(5.3), 5); // 조금 늘어난 건 무시
    expect(m.update(3.1), 4);
    expect(m.update(6.5), 7); // 크게 늦어지면 반영
    expect(m.update(0.1), 1);
  });

  test('the train is drawn between stations only while it runs', () {
    expect(clock(TrainPhase.stopped).between(after(60), live: true), 0);
    final moving = clock(TrainPhase.departed);
    expect(moving.between(t0, live: true), greaterThan(0));
    expect(moving.between(after(30), live: true), closeTo(0.5, 0.02));
    expect(moving.between(after(999), live: true), lessThan(1));
  });

  test('server record time and status are read', () {
    final p = RealtimePosition.fromJson(const <String, dynamic>{
      'trainNo': '1117',
      'statnNm': '동인천',
      'statnTnm': '동인천',
      'updnLine': '1',
      'trainSttus': '3',
      'recptnDt': '2026-12-11 18:39:18',
    });
    expect(p.recordedAt!.toUtc(), DateTime.utc(2026, 12, 11, 9, 39, 18));
    expect(p.statusCode, '3');
    expect(p.isDeparted, isFalse);
  });

  test('every hop of every line lies on the drawn track', () {
    for (final line in SeoulSubway.all) {
      final diagram = LineDiagram.of(line);
      final n = line.stations.length;
      for (var i = 0; i < (line.isLoop ? n : n - 1); i++) {
        final a = line.stations[i];
        final b = line.stations[(i + 1) % n];
        if (a == b) continue;
        final from = diagram.positions[a]!;
        final to = diagram.positions[b]!;
        Offset at(double t) => diagram.segment(a, b, t)!.$2;
        expect((at(0) - from).distance, lessThan(9), reason: '$a → $b');
        expect((at(1) - to).distance, lessThan(9), reason: '$a → $b');
        // 선로를 거꾸로 한 바퀴 돌아가지 않는다.
        final length = diagram
            .segment(a, b)!
            .$1
            .computeMetrics()
            .fold<double>(0, (sum, m) => sum + m.length);
        expect(length, lessThan(700), reason: '${line.name} $a → $b');
      }
    }
  });
}
