import 'package:flutter/material.dart';

import '../data/demo_trip.dart';
import 'components.dart';
import 'tokens.dart';

enum StopState { passed, current, upcoming, destination, done }

/// 세로 노선도. 상태는 색 외에 점 모양 + 텍스트 배지로도 구분한다.
///
/// [stops] 안의 null 은 '중간 역 생략' 구간을 뜻한다.
class RouteTimeline extends StatelessWidget {
  const RouteTimeline({
    super.key,
    required this.stops,
    required this.progress,
    this.arrived = false,
  });

  final List<TripStop?> stops;
  final int progress;
  final bool arrived;

  StopState _stateFor(TripStop stop) {
    if (arrived && stop.isDestination) return StopState.done;
    if (stop.isCurrent) return StopState.current;
    if (stop.isDestination) return StopState.destination;
    if (stop.step < progress) return StopState.passed;
    return StopState.upcoming;
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      children: <Widget>[
        for (int i = 0; i < stops.length; i++)
          if (stops[i] == null)
            _GapRow(count: _gapCount(i))
          else
            _StopRow(
              stop: stops[i]!,
              state: _stateFor(stops[i]!),
              isFirst: i == 0,
              isLast: i == stops.length - 1,
              lineAboveActive: stops[i]!.step - 1 >= progress,
              lineBelowActive: stops[i]!.step >= progress,
            ),
      ],
    );
  }

  /// 생략 자리 앞뒤 역 번호 차이로 몇 개가 접혔는지 센다.
  int _gapCount(int i) {
    final TripStop? before = i > 0 ? stops[i - 1] : null;
    final TripStop? after = i + 1 < stops.length ? stops[i + 1] : null;
    if (before == null || after == null) return 0;
    return after.step - before.step - 1;
  }
}

class _GapRow extends StatelessWidget {
  const _GapRow({required this.count});

  final int count;

  @override
  Widget build(BuildContext context) {
    final AppTokens t = AppTokens.of(context);
    return SizedBox(
      height: 48,
      child: Row(
        children: <Widget>[
          SizedBox(
            width: 56,
            child: Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: List<Widget>.generate(
                  3,
                  (_) => Container(
                    width: 4,
                    height: 4,
                    margin: const EdgeInsets.symmetric(vertical: 3),
                    decoration: BoxDecoration(
                      color: t.borderStrong,
                      shape: BoxShape.circle,
                    ),
                  ),
                ),
              ),
            ),
          ),
          const SizedBox(width: AppTokens.s12),
          Text(
            '$count개 역 지남',
            style: AppType.caption.copyWith(color: t.inkMuted),
          ),
        ],
      ),
    );
  }
}

class _StopRow extends StatelessWidget {
  const _StopRow({
    required this.stop,
    required this.state,
    required this.isFirst,
    required this.isLast,
    required this.lineAboveActive,
    required this.lineBelowActive,
  });

  final TripStop stop;
  final StopState state;
  final bool isFirst;
  final bool isLast;
  final bool lineAboveActive;
  final bool lineBelowActive;

  @override
  Widget build(BuildContext context) {
    final AppTokens t = AppTokens.of(context);
    final bool active =
        state == StopState.current ||
        state == StopState.destination ||
        state == StopState.done;

    final Color dim = t.isWire ? t.border : t.borderStrong;

    return SizedBox(
      height: 76,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          SizedBox(
            width: 56,
            child: Column(
              children: <Widget>[
                Expanded(
                  child: Center(
                    child: Container(
                      width: 4,
                      color: isFirst
                          ? Colors.transparent
                          : (lineAboveActive ? t.brand : dim),
                    ),
                  ),
                ),
                _Dot(state: state),
                Expanded(
                  child: Center(
                    child: Container(
                      width: 4,
                      color: isLast
                          ? Colors.transparent
                          : (lineBelowActive ? t.brand : dim),
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: AppTokens.s12),
          Expanded(
            child: Row(
              children: <Widget>[
                Flexible(
                  child: Text(
                    stop.name,
                    overflow: TextOverflow.ellipsis,
                    style:
                        (state == StopState.destination ||
                                    state == StopState.done
                                ? AppType.stationLg
                                : AppType.stationMd)
                            .copyWith(
                              color: state == StopState.passed
                                  ? t.inkMuted
                                  : t.ink,
                            ),
                  ),
                ),
                const SizedBox(width: AppTokens.s8),
                if (state == StopState.current)
                  const StatusChip(label: '현재', icon: Icons.my_location),
                if (state == StopState.destination)
                  const StatusChip(
                    label: '하차',
                    icon: Icons.logout,
                    emphasis: ChipEmphasis.solid,
                  ),
                if (state == StopState.done)
                  const StatusChip(
                    label: '하차 완료',
                    icon: Icons.check_circle,
                    emphasis: ChipEmphasis.solid,
                  ),
              ],
            ),
          ),
          const SizedBox(width: AppTokens.s8),
          Center(
            child: Text(
              stop.isBoarding
                  ? '탑승'
                  : state == StopState.current
                  ? '정차'
                  : stop.eta,
              style: AppType.caption.copyWith(
                color: active ? t.inkSub : t.inkMuted,
                fontWeight: active ? FontWeight.w700 : FontWeight.w500,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _Dot extends StatelessWidget {
  const _Dot({required this.state});

  final StopState state;

  @override
  Widget build(BuildContext context) {
    final AppTokens t = AppTokens.of(context);
    final Color dim = t.isWire ? t.border : t.borderStrong;

    switch (state) {
      case StopState.current:
        // 현재 위치: 채워진 사각형 + 열차 아이콘 (모양으로도 구분)
        return Container(
          width: 40,
          height: 40,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: t.brandDeep,
            borderRadius: BorderRadius.circular(14),
          ),
          child: Icon(Icons.subway, size: 20, color: t.onBrand),
        );
      case StopState.destination:
        // 하차역: 굵은 이중 원
        return Container(
          width: 26,
          height: 26,
          decoration: BoxDecoration(
            color: t.surface,
            shape: BoxShape.circle,
            border: Border.all(color: t.brand, width: 5),
          ),
        );
      case StopState.done:
        return Container(
          width: 30,
          height: 30,
          alignment: Alignment.center,
          decoration: BoxDecoration(color: t.brand, shape: BoxShape.circle),
          child: Icon(Icons.check, size: 18, color: t.onBrand),
        );
      case StopState.passed:
        return Container(
          width: 18,
          height: 18,
          decoration: BoxDecoration(
            color: t.surface,
            shape: BoxShape.circle,
            border: Border.all(color: dim, width: 3),
          ),
        );
      case StopState.upcoming:
        return Container(
          width: 20,
          height: 20,
          decoration: BoxDecoration(
            color: t.surface,
            shape: BoxShape.circle,
            border: Border.all(color: t.brand, width: 3),
          ),
        );
    }
  }
}
