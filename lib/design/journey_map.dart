import 'package:flutter/material.dart';

import '../data/demo_trip.dart';
import '../data/route_planner.dart';
import 'consumer_ui.dart';
import 'rail.dart';
import 'tokens.dart';

/// 여정 화면의 카드 하나: 남은 시간, 지금 위치, 내릴 문, 갈아탄 뒤의 길까지
/// 노선 한 줄기 위에 차례로 보여준다.
class JourneyMap extends StatelessWidget {
  const JourneyMap({
    super.key,
    required this.trip,
    required this.legs,
    required this.current,
    required this.where,
    required this.title,
    required this.subtitle,
    required this.exit,
    required this.noteOf,
    required this.footer,
  });

  final TripState trip;
  final List<RideLeg> legs;

  /// 지금 타고 있는 구간
  final int current;

  /// '지금 남영' / '남영 → 서울역 이동 중'
  final String where;

  /// '신길역까지'
  final String title;

  /// '5호선으로 갈아타요 · 16:29 도착'
  final String subtitle;

  /// 이 구간에서 내릴 문 안내. 내릴 역 바로 아래에 붙는다.
  final Widget exit;

  /// 다음 구간들에 덧붙일 말 (예: '빠른하차 4-1')
  final String? Function(int index) noteOf;

  /// 맨 아래 한 줄 (위치 갱신 상태)
  final Widget footer;

  static const double _rail = 32;

  @override
  Widget build(BuildContext context) {
    final t = AppTokens.of(context);
    return Container(
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        color: t.surface,
        borderRadius: BorderRadius.circular(AppTokens.rCard),
      ),
      // 테두리는 위에 덧그려 초록 머리 부분과 모서리가 어긋나지 않게 한다.
      foregroundDecoration: BoxDecoration(
        borderRadius: BorderRadius.circular(AppTokens.rCard),
        border: Border.all(color: t.border, width: t.borderWidth),
      ),
      child: Material(
        color: Colors.transparent,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            _header(t),
            Padding(
              padding: const EdgeInsets.fromLTRB(
                AppTokens.s16,
                AppTokens.s12,
                AppTokens.s16,
                AppTokens.s8,
              ),
              child: Column(children: _rows(t)),
            ),
            const RowDivider(),
            Padding(
              padding: const EdgeInsets.fromLTRB(
                AppTokens.s16,
                AppTokens.s4,
                AppTokens.s8,
                AppTokens.s4,
              ),
              child: footer,
            ),
          ],
        ),
      ),
    );
  }

  Widget _header(AppTokens t) => Container(
    color: t.brand,
    padding: const EdgeInsets.symmetric(
      horizontal: AppTokens.s20,
      vertical: AppTokens.s16,
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Container(
          key: const Key('where-now'),
          padding: const EdgeInsets.fromLTRB(10, 6, 14, 6),
          decoration: BoxDecoration(
            color: t.brandDeep,
            borderRadius: BorderRadius.circular(AppTokens.rChip),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              Icon(Icons.train, size: 18, color: t.onBrand),
              const SizedBox(width: 6),
              Flexible(
                child: Text(
                  where,
                  style: AppType.bodyStrong.copyWith(color: t.onBrand),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: AppTokens.s12),
        Text(title, style: AppType.bodyStrong.copyWith(color: t.onBrandSub)),
        const SizedBox(height: 2),
        FittedBox(
          fit: BoxFit.scaleDown,
          child: Text(
            '${trip.minutesLeftLabel} · ${trip.stopsLeft}정거장',
            style: AppType.hero.copyWith(color: t.onBrand),
          ),
        ),
        const SizedBox(height: AppTokens.s4),
        Text(subtitle, style: AppType.caption.copyWith(color: t.onBrandSub)),
      ],
    ),
  );

  List<Widget> _rows(AppTokens t) {
    final line = trip.line.color;
    final keep = <int>{0, trip.progress, trip.destOffset};
    if (trip.progress > 0) keep.add(trip.progress - 1);
    if (trip.progress < trip.destOffset) keep.add(trip.progress + 1);
    final steps = keep.toList()..sort();
    return <Widget>[
      // 지나온 구간: 한 줄씩만
      for (var i = 0; i < current; i++) ...<Widget>[
        _stop(
          t,
          name: legs[i].from,
          above: i == 0 ? null : t.border,
          below: t.border,
          dot: t.border,
          passed: true,
        ),
        HiddenStops(
          key: ValueKey('passed-$i'),
          width: _rail,
          color: t.border,
          names: legs[i].between,
          passed: true,
          child: Text(
            '${legs[i].line.apiLineName} ${legs[i].stops}정거장 · 지나왔어요',
            style: AppType.caption.copyWith(color: t.inkMuted),
          ),
        ),
      ],
      // 지금 탄 구간
      for (var k = 0; k < steps.length; k++) ...<Widget>[
        if (k > 0 && steps[k] - steps[k - 1] > 1)
          HiddenStops(
            // 열차가 움직여도 펼친 상태가 유지되게 앞·뒤로만 구분한다.
            key: ValueKey(
              steps[k] <= trip.progress ? 'behind-$current' : 'ahead-$current',
            ),
            width: _rail,
            color: steps[k] <= trip.progress ? t.border : line,
            names: <String>[
              for (var step = steps[k - 1] + 1; step < steps[k]; step++)
                trip.stationAtStep(step),
            ],
            passed: steps[k] <= trip.progress,
            child: Text(
              '${steps[k] - steps[k - 1] - 1}개 역',
              style: AppType.caption.copyWith(color: t.inkMuted),
            ),
          ),
        _stop(
          t,
          name: trip.stationAtStep(steps[k]),
          above: k == 0
              ? (current == 0 ? null : t.border)
              : steps[k] <= trip.progress
              ? t.border
              : line,
          below: steps[k] == trip.destOffset
              ? (current + 1 < legs.length
                    ? legs[current + 1].line.color
                    : null)
              : steps[k] < trip.progress
              ? t.border
              : line,
          dot: steps[k] < trip.progress ? t.border : line,
          here: steps[k] == trip.progress,
          passed: steps[k] < trip.progress,
          strong: steps[k] == trip.destOffset,
          chip: steps[k] == trip.progress
              ? (trip.isWaiting ? '오는 중' : '현재')
              : steps[k] == trip.destOffset
              ? (current + 1 < legs.length ? '환승' : '하차')
              : null,
          note: steps[k] == trip.destOffset
              ? trip.destinationEta
              : steps[k] == 0
              ? '탑승'
              : null,
        ),
        if (steps[k] == trip.progress && steps[k] < trip.destOffset)
          _between(
            t,
            color: line,
            child: RideLabel(
              legs[current],
              text: '${trip.line.apiLineName} ${trip.nextStationName} 방면',
            ),
          ),
        if (steps[k] == trip.destOffset)
          _between(
            t,
            color: current + 1 < legs.length
                ? legs[current + 1].line.color
                : null,
            child: exit,
          ),
      ],
      // 갈아탄 뒤의 구간
      for (var i = current + 1; i < legs.length; i++) ...<Widget>[
        HiddenStops(
          key: ValueKey('next-$i-${legs[i].label}'),
          width: _rail,
          color: legs[i].line.color,
          names: legs[i].between,
          child: RideLabel(legs[i], note: noteOf(i)),
        ),
        _stop(
          t,
          name: legs[i].to,
          above: legs[i].line.color,
          below: i + 1 < legs.length ? legs[i + 1].line.color : null,
          dot: legs[i].line.color,
          chip: i + 1 < legs.length ? '환승' : '하차',
        ),
      ],
    ];
  }

  /// 역과 역 사이의 한 줄
  Widget _between(
    AppTokens t, {
    required Color? color,
    required Widget child,
  }) => RailRow(
    width: _rail,
    above: color,
    below: null,
    child: Padding(
      padding: const EdgeInsets.symmetric(vertical: AppTokens.s4),
      child: child,
    ),
  );

  Widget _stop(
    AppTokens t, {
    required String name,
    required Color? above,
    required Color? below,
    required Color dot,
    bool here = false,
    bool passed = false,
    bool strong = false,
    String? chip,
    String? note,
  }) => RailRow(
    width: _rail,
    above: above,
    below: below,
    node: Container(
      width: here ? 28 : 16,
      height: here ? 28 : 16,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: here ? dot : t.surface,
        shape: BoxShape.circle,
        border: Border.all(color: dot, width: 4),
      ),
      child: here ? Icon(Icons.train, color: t.onBrand, size: 15) : null,
    ),
    child: Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        children: <Widget>[
          Expanded(
            child: Row(
              children: <Widget>[
                Flexible(
                  child: Text(
                    name,
                    style:
                        (here || strong
                                ? AppType.stationMd
                                : AppType.bodyStrong)
                            .copyWith(color: passed ? t.inkMuted : t.ink),
                  ),
                ),
                if (chip != null) ...<Widget>[
                  const SizedBox(width: AppTokens.s8),
                  JourneyChip(chip),
                ],
              ],
            ),
          ),
          if (note != null) ...<Widget>[
            const SizedBox(width: AppTokens.s8),
            Text(note, style: AppType.caption.copyWith(color: t.inkSub)),
          ],
        ],
      ),
    ),
  );
}
