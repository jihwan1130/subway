import 'package:flutter/material.dart';

import '../data/route_planner.dart';
import 'consumer_ui.dart';
import 'tokens.dart';

/// 노선 줄기의 한 칸: 왼쪽에 선·점, 오른쪽에 내용.
class RailRow extends StatelessWidget {
  const RailRow({
    super.key,
    required this.width,
    required this.above,
    required this.below,
    required this.child,
    this.node,
  });

  /// 왼쪽 선 칸의 폭
  final double width;

  /// 점 위·아래 선의 색. null 이면 선을 그리지 않는다.
  final Color? above;
  final Color? below;

  /// 역 점. 없으면 선만 이어진다.
  final Widget? node;
  final Widget child;

  Widget _line(Color? color) => Expanded(
    child: Center(child: Container(width: 4, color: color)),
  );

  @override
  Widget build(BuildContext context) => IntrinsicHeight(
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        SizedBox(
          width: width,
          child: Column(
            children: <Widget>[
              _line(above),
              if (node != null) ...<Widget>[node!, _line(below)],
            ],
          ),
        ),
        const SizedBox(width: AppTokens.s12),
        Expanded(
          child: Align(alignment: Alignment.centerLeft, child: child),
        ),
      ],
    ),
  );
}

/// 중간에 지나는 역들. 평소에는 [child] 한 줄(예: '5개 역 >')만 보이고,
/// 누르면 아래로 역 이름이 펼쳐지고 다시 누르면 접힌다.
/// 노선 줄기를 그리는 모든 화면이 이 위젯을 쓴다.
class HiddenStops extends StatefulWidget {
  const HiddenStops({
    super.key,
    required this.width,
    required this.color,
    required this.names,
    required this.child,
    this.passed = false,
  });

  final double width;
  final Color color;

  /// 숨겨 둔 역들. 비어 있으면 누를 수 없고 화살표도 없다.
  final List<String> names;
  final Widget child;

  /// 이미 지나온 역이면 흐리게
  final bool passed;

  @override
  State<HiddenStops> createState() => _HiddenStopsState();
}

class _HiddenStopsState extends State<HiddenStops> {
  bool _open = false;

  @override
  Widget build(BuildContext context) {
    final t = AppTokens.of(context);
    final names = widget.names;
    final open = _open && names.isNotEmpty;
    const padding = EdgeInsets.symmetric(vertical: 6);
    return Column(
      children: <Widget>[
        RailRow(
          width: widget.width,
          above: widget.color,
          below: null,
          child: names.isEmpty
              ? Padding(padding: padding, child: widget.child)
              : Semantics(
                  button: true,
                  expanded: open,
                  child: Material(
                    color: Colors.transparent,
                    child: InkWell(
                      onTap: () => setState(() => _open = !_open),
                      borderRadius: BorderRadius.circular(AppTokens.s8),
                      child: Padding(
                        padding: padding,
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: <Widget>[
                            Flexible(child: widget.child),
                            const SizedBox(width: 2),
                            AnimatedRotation(
                              turns: open ? 0.25 : 0,
                              duration: const Duration(milliseconds: 180),
                              child: Icon(
                                Icons.chevron_right,
                                size: 20,
                                color: t.inkSub,
                              ),
                            ),
                            // 글씨 바로 옆까지 넉넉히 눌리게
                            const SizedBox(width: AppTokens.s12),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
        ),
        AnimatedSize(
          duration: const Duration(milliseconds: 180),
          curve: Curves.easeOut,
          alignment: Alignment.topCenter,
          child: Column(
            children: <Widget>[
              // 접혀 있을 때도 폭을 유지해 옆으로 흔들리지 않게 한다.
              const SizedBox(width: double.infinity),
              if (open)
                for (final name in names)
                  RailRow(
                    width: widget.width,
                    above: widget.color,
                    below: widget.color,
                    node: Container(
                      width: 10,
                      height: 10,
                      decoration: BoxDecoration(
                        color: t.surface,
                        shape: BoxShape.circle,
                        border: Border.all(color: widget.color, width: 2.5),
                      ),
                    ),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(vertical: 5),
                      child: Text(
                        name,
                        style: AppType.body.copyWith(
                          color: widget.passed ? t.inkMuted : t.inkSub,
                        ),
                      ),
                    ),
                  ),
            ],
          ),
        ),
      ],
    );
  }
}

/// '4호선 회현 방면 · 16정거장' + 덧붙일 말 ('빠른하차 4-1')
class RideLabel extends StatelessWidget {
  const RideLabel(this.leg, {super.key, this.note, this.text});
  final RideLeg leg;
  final String? note;

  /// 기본 문구 대신 쓸 말
  final String? text;

  @override
  Widget build(BuildContext context) {
    final t = AppTokens.of(context);
    return Row(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        LineDot(leg.line.badge, leg.line.color, size: 20),
        const SizedBox(width: 6),
        Flexible(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Text(
                text ??
                    '${leg.line.apiLineName} ${leg.nextStation} 방면 · '
                        '${leg.stops}정거장',
                style: AppType.caption.copyWith(color: t.inkSub),
              ),
              if (note != null)
                Text(
                  note!,
                  style: AppType.captionStrong.copyWith(color: t.brandStrong),
                ),
            ],
          ),
        ),
      ],
    );
  }
}
