import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:subway/data/app_preferences.dart';
import 'package:subway/data/door_side_data.dart';
import 'package:subway/data/exit_guide.dart';
import 'package:subway/data/seoul_realtime_service.dart';
import 'package:subway/data/seoul_subway.dart';
import 'package:subway/design/car_interior.dart';
import 'package:subway/main.dart';

void main() {
  setUp(() {
    SeoulRealtimeService.enabled = false;
    SharedPreferences.setMockInitialValues(<String, Object>{});
    QuickExits.parse('{}');
  });

  ExitGuide guide(
    SubwayLine line,
    String station, {
    bool forward = true,
    bool? express,
  }) => ExitGuide(
    line: line,
    station: station,
    forward: forward,
    express: express,
  );

  test('every station of every line has a door-side row', () {
    for (final line in SeoulSubway.all) {
      for (final name in line.stations) {
        expect(
          doorSideData[line.id]?[name],
          isNotNull,
          reason: '${line.id} $name',
        );
      }
    }
    // 데이터에만 있고 노선에는 없는 역도 없어야 한다
    for (final entry in doorSideData.entries) {
      final line = SeoulSubway.all.firstWhere((l) => l.id == entry.key);
      expect(entry.value.keys, everyElement(isIn(line.stations)));
    }
  });

  test('door side depends on station, direction and platform', () {
    // 신도림 → 명학: 1번 승강장, 오른쪽
    final myeonghak = guide(SeoulSubway.line1GyeongbuBranch, '명학');
    expect(myeonghak.side, DoorSide.right);
    expect(myeonghak.nextStation, '금정');
    expect(myeonghak.cars, 10);
    // 상대식 = 오른쪽, 섬식 = 왼쪽 (2호선은 우측통행)
    expect(guide(SeoulSubway.line2, '강남').side, DoorSide.right);
    // 종착역에서는 어느 선로로 들어올지 몰라 추측하지 않는다
    final last = guide(SeoulSubway.line1, '인천');
    expect(last.doors, isEmpty);
    expect(last.nextStation, isNull);
    // 급행·완행이 다른 문을 쓰는 역
    expect(guide(SeoulSubway.line1, '부천').varies, isTrue);
    expect(guide(SeoulSubway.line1, '부천', express: false).side, DoorSide.right);
    expect(guide(SeoulSubway.line1, '부천', express: true).side, DoorSide.left);
  });

  test('official quick exits match line, station and direction', () {
    QuickExits.parse('{"1호선|서울|시청":[["10-4","계단"],["9-2","에스컬레이터"]]}');
    final up = guide(SeoulSubway.line1, '서울역', forward: false);
    expect(up.officialExits.map((e) => '${e.at}'), <String>['10-4', '9-2']);
    expect(guide(SeoulSubway.line1, '서울역').officialExits, isEmpty);
  });

  test('the bundled official data lines up with the app stations', () {
    final source = File('assets/quick_exits.json').readAsStringSync();
    QuickExits.parse(source);
    final known = <String>{
      for (final line in SeoulSubway.all)
        for (final station in line.stations)
          for (final forward in <bool>[true, false])
            guide(line, station, forward: forward).key,
    };
    final keys = (jsonDecode(source) as Map<String, dynamic>).keys;
    expect(keys.where((k) => !known.contains(k)), isEmpty);
    expect(guide(SeoulSubway.line2, '강남').officialExits, isNotEmpty);
    // 이름이 바뀐 역과 종착역도 연결된다
    expect(guide(SeoulSubway.line4, '당고개').officialExits, isNotEmpty);
    expect(guide(SeoulSubway.line3, '오금').officialExits, isNotEmpty);
  });

  test('missing stations were filled in', () {
    expect(
      SeoulSubway.line1GyeongbuBranch.indexOf('명학') -
          SeoulSubway.line1GyeongbuBranch.indexOf('신도림'),
      8, // 구로·가산디지털단지·독산·금천구청·석수·관악·안양·명학
    );
  });

  testWidgets('the route shows quick exits where they are known', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(320, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(const DochakApp());
    await tester.pumpAndSettle();
    QuickExits.parse(
      '{"5호선|마포|공덕":[["4-1","계단"],["4-1","엘리베이터"],["6-2","계단"]]}',
    );
    await tester.tap(find.byKey(const Key('choose-destination')));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const Key('station-search')), '마포');
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('station-마포')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('열차 확인하기'));
    await tester.pumpAndSettle();
    // 5호선 마포만 자료가 있고, 1호선 신길은 없으므로 줄을 만들지 않는다.
    expect(find.text('빠른하차 4-1 · 6-2'), findsOneWidget);
    expect(find.textContaining('빠른하차'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  test('saved exits persist', () async {
    final prefs = AppPreferences();
    await prefs.load();
    await prefs.saveExit('1호선|명학|금정', const CarDoor(3, 2));
    final again = AppPreferences();
    await again.load();
    expect(again.savedExit('1호선|명학|금정'), const CarDoor(3, 2));
    await again.saveExit('1호선|명학|금정', null);
    expect(again.savedExit('1호선|명학|금정'), isNull);
  });

  Future<void> tapText(WidgetTester tester, String text) async {
    await tester.ensureVisible(find.text(text));
    await tester.pumpAndSettle();
    await tester.tap(find.text(text));
    await tester.pumpAndSettle();
  }

  for (final size in const <Size>[Size(390, 844), Size(320, 640)]) {
    testWidgets(
      'Sindorim to Myeonghak: one car shows the side to get off at $size',
      (tester) async {
        tester.view.physicalSize = size;
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.reset);
        await tester.pumpWidget(
          const DochakApp(initialLine: SeoulSubway.line1GyeongbuBranch),
        );
        // 시작 화면의 출발 애니메이션이 끝나야 홈이 열린다
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const Key('choose-destination')));
        await tester.pumpAndSettle();
        await tester.enterText(find.byKey(const Key('station-search')), '명학');
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const ValueKey('station-명학')));
        await tester.pumpAndSettle();
        await tapText(tester, '열차 확인하기');
        // 내릴 문 안내는 열차에 탄 뒤 여정 화면에서 본다.
        expect(find.byKey(const Key('exit-summary')), findsNothing);
        await tapText(tester, '탑승했어요');
        expect(find.text('오른쪽 문으로 내려요'), findsOneWidget);

        await tester.ensureVisible(find.byKey(const Key('exit-summary')));
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const Key('exit-summary')));
        await tester.pumpAndSettle();
        expect(find.text('명학역에서\n오른쪽 문으로 내려요'), findsOneWidget);
        await tester.scrollUntilVisible(
          find.byKey(const Key('exit-here')),
          150,
          scrollable: find.byType(Scrollable).first,
        );
        expect(find.text('금정 방면'), findsOneWidget);
        // 오른쪽으로 내리면 안내가 열차 오른쪽에 있다.
        final here = tester.getRect(find.text('이쪽으로\n내려요'));
        final car = tester.getRect(find.byType(CarInterior));
        expect(here.center.dx, greaterThan(car.center.dx));
        expect(here.right, lessThanOrEqualTo(car.right));
        await tapText(tester, '확인했어요');

        expect(find.text('오른쪽 문으로 내려요'), findsOneWidget);
        expect(tester.takeException(), isNull);
      },
    );
  }
}
