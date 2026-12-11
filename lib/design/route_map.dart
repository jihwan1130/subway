import 'package:flutter/material.dart';

import '../data/route_planner.dart';
import 'consumer_ui.dart';
import 'rail.dart';
import 'tokens.dart';

/// 가는 경로: 승차역 → 환승역 → 하차역을 호선 색 선으로 이어서 보여준다.
/// [current] 보다 앞의 구간은 이미 지나온 것이라 흐리게 그린다.
class RouteMap extends StatelessWidget {
  const RouteMap({
    super.key,
    required this.legs,
    required this.noteOf,
    this.current = 0,
  });
  final List<RideLeg> legs;
  final int current;

  /// [legs] 의 몇 번째 구간에 덧붙일 말 (예: '빠른환승 9-1'). 없으면 null.
  final String? Function(int index) noteOf;

  static const double _rail = 24;

  @override
  Widget build(BuildContext context) => SoftPanel(
    padding: AppTokens.s16,
    child: Column(
      children: <Widget>[
        for (var i = 0; i < legs.length; i++) ...<Widget>[
          Opacity(
            opacity: i < current ? 0.4 : 1,
            child: _station(
              context,
              name: legs[i].from,
              above: i == 0 ? null : legs[i - 1].line.color,
              below: legs[i].line.color,
              tag: i == 0 ? '승차' : '환승',
              strong: i > 0,
            ),
          ),
          Opacity(
            opacity: i < current ? 0.4 : 1,
            child: HiddenStops(
              key: ValueKey('stops-$i-${legs[i].label}'),
              width: _rail,
              color: legs[i].line.color,
              names: legs[i].between,
              child: RideLabel(legs[i], note: noteOf(i)),
            ),
          ),
        ],
        _station(
          context,
          name: legs.last.to,
          above: legs.last.line.color,
          below: null,
          tag: '하차',
        ),
      ],
    ),
  );

  Widget _station(
    BuildContext context, {
    required String name,
    required Color? above,
    required Color? below,
    required String tag,
    bool strong = false,
  }) {
    final t = AppTokens.of(context);
    return RailRow(
      width: _rail,
      above: above,
      below: below,
      node: Container(
        width: 16,
        height: 16,
        decoration: BoxDecoration(
          color: t.surface,
          shape: BoxShape.circle,
          border: Border.all(color: below ?? above!, width: 4),
        ),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 2),
        child: Row(
          children: <Widget>[
            Expanded(
              child: Text(
                name,
                style: AppType.bodyStrong.copyWith(color: t.ink),
              ),
            ),
            const SizedBox(width: AppTokens.s8),
            if (strong)
              JourneyChip(tag)
            else
              Text(tag, style: AppType.caption.copyWith(color: t.inkSub)),
          ],
        ),
      ),
    );
  }
}
