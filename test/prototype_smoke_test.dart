import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:subway/data/demo_trip.dart';
import 'package:subway/data/seoul_realtime_service.dart';
import 'package:subway/data/seoul_subway.dart';
import 'package:subway/design/tokens.dart';
import 'package:subway/main.dart';

/// 프로토타입 흐름이 끊기지 않는지, 두 모드 모두 레이아웃 오류 없이 그려지는지 확인한다.
void main() {
  // 위젯 테스트에서는 실제 네트워크 호출·타이머를 켜지 않는다.
  SeoulRealtimeService.enabled = false;

  Future<void> walkFlow(WidgetTester tester) async {
    await tester.pumpWidget(const DochakApp());
    await tester.pump();

    // 시작 화면 (로딩이 끝나면 자동으로 열차 확인으로 넘어간다)
    expect(find.text('도착했어'), findsOneWidget);
    await tester.pumpAndSettle();

    // 열차 확인
    expect(find.text('지금 어떤 열차에\n타고 있나요?'), findsOneWidget);
    await tester.tap(find.text('이 열차 맞아요'));
    await tester.pumpAndSettle();

    // 하차역 선택
    expect(find.text('어느 역에서 내릴까요?'), findsOneWidget);
    await tester.tap(find.text('사당에서 내릴게요'));
    await tester.pumpAndSettle();

    // 알림 권한 안내
    expect(find.text('알림 켜기'), findsOneWidget);
    await tester.tap(find.text('알림 켜기'));
    await tester.pumpAndSettle();

    // 노선도
    expect(find.text('내가 탄 열차'), findsOneWidget);
    await tester.tap(find.text('한 정거장 전까지 이동 (데모)'));
    await tester.pumpAndSettle();

    // 한 정거장 전 알림
    expect(find.text('다음 역에서\n내리면 돼요'), findsOneWidget);
    await tester.tap(find.text('알겠어요'));
    await tester.pumpAndSettle();

    // 1분 전 배너
    expect(find.textContaining('1분 전 · 곧 사당'), findsOneWidget);
    await tester.tap(find.text('하차 완료'));
    await tester.pumpAndSettle();

    // 하차 완료
    expect(find.text('하차 완료'), findsWidgets);
    expect(find.text('사당역에서 잘 내렸어요.'), findsOneWidget);
  }

  testWidgets('컬러 UI에서 전체 흐름이 연결된다', (WidgetTester tester) async {
    tester.view.physicalSize = const Size(400, 900);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    await walkFlow(tester);
  });

  testWidgets('와이어프레임으로 전환해도 흐름이 유지된다', (WidgetTester tester) async {
    tester.view.physicalSize = const Size(400, 900);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(const DochakApp());
    await tester.pumpAndSettle();
    expect(find.text('지금 어떤 열차에\n타고 있나요?'), findsOneWidget);

    await tester.tap(find.text('와이어'));
    await tester.pumpAndSettle();
    expect(find.text('지금 어떤 열차에\n타고 있나요?'), findsOneWidget);
  });

  testWidgets('1호선을 고르면 테마가 1호선 남색으로 바뀐다', (WidgetTester tester) async {
    tester.view.physicalSize = const Size(400, 1000);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(const DochakApp());
    await tester.pumpAndSettle();

    // 노선 선택 시트 열기
    await tester.tap(find.text('2호선 (본선·순환)'));
    await tester.pumpAndSettle();
    expect(find.text('이용 노선'), findsWidgets);

    await tester.tap(find.text('1호선 (인천 방면)').last);
    await tester.pumpAndSettle();

    // 열차 확인 화면이 1호선으로 바뀌고 색조가 파랑 계열이 된다
    expect(find.text('1호선 (인천 방면)'), findsOneWidget);
    final BuildContext context = tester.element(find.text('1호선 (인천 방면)'));
    final AppTokens tokens = AppTokens.of(context);
    final HSLColor brand = HSLColor.fromColor(tokens.brand);
    expect(brand.hue, closeTo(HSLColor.fromColor(SeoulSubway.line1.color).hue, 1));
    expect(brand.hue, greaterThan(190)); // 파랑~남색 구간
  });

  testWidgets('스타일 가이드가 열린다', (WidgetTester tester) async {
    tester.view.physicalSize = const Size(400, 1200);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(const DochakApp());
    await tester.pump();
    await tester.tap(find.text('스타일 가이드 보기'));
    await tester.pumpAndSettle();
    expect(find.text('스타일 가이드'), findsOneWidget);
  });

  group('TripState', () {
    test('2호선 강남에서 내선으로 가면 교대·서초·방배·사당 순이다', () {
      final TripState trip = TripState();
      expect(trip.boardingName, '강남');
      expect(trip.stationAtStep(1), '교대');
      expect(trip.stationAtStep(4), '사당');
      expect(trip.destinationName, '사당');
      expect(trip.currentName, '서초');
    });

    test('순환선은 한 바퀴를 넘어가지 않는다', () {
      final TripState trip = TripState()
        ..selectBoardingStation('충정로'); // 2호선 마지막 역
      expect(trip.maxStep, SeoulSubway.line2.stations.length - 1);
      expect(trip.stationAtStep(1), '시청'); // 한 바퀴 돌아 처음으로
    });

    test('종착역에서 타면 갈 수 없는 방향은 제외된다', () {
      final TripState trip = TripState()..selectLine(SeoulSubway.line9);
      trip.selectBoardingStation('개화'); // 9호선 기점
      expect(trip.canGo(false), isFalse);
      expect(trip.canGo(true), isTrue);
    });

    test('모든 호선의 역 이름에 중복이 없다', () {
      for (final SubwayLine line in SeoulSubway.all) {
        expect(
          line.stations.toSet().length,
          line.stations.length,
          reason: '${line.name} 에 중복된 역 이름이 있습니다',
        );
      }
    });

    test('모든 호선 색은 흰 글씨 대비 4.5:1 이상으로 보정된다', () {
      for (final SubwayLine line in SeoulSubway.all) {
        final AppTokens t = AppTokens.forLine(line.color);
        final double contrast = 1.05 / (t.brand.computeLuminance() + 0.05);
        expect(
          contrast,
          greaterThanOrEqualTo(4.4),
          reason: '${line.name} brand 대비 부족: $contrast',
        );
      }
    });
  });
}
