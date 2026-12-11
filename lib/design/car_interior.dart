import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../data/exit_guide.dart';
import 'tokens.dart';

/// 위에서 내려다본 열차 한 칸. 양옆에 좌석이 있고 내리는 쪽 문이 열려 있다.
///
/// 화면 위쪽이 열차가 가는 방향이라, 앞을 보고 선 사람의 왼쪽·오른쪽과
/// 화면의 왼쪽·오른쪽이 그대로 맞는다.
class CarInterior extends StatelessWidget {
  const CarInterior({super.key, required this.side, required this.height});

  /// 내리는 쪽. 모르면 null (문이 모두 닫힌 칸만 그린다).
  final DoorSide? side;
  final double height;

  @override
  Widget build(BuildContext context) {
    final t = AppTokens.of(context);
    final side = this.side;
    return Semantics(
      label: side == null ? '열차 한 칸' : '열차 한 칸, ${side.label} 문이 열림',
      child: SizedBox(
        height: height,
        child: LayoutBuilder(
          builder: (context, box) {
            final width = box.maxWidth;
            final car = math.min(190.0, width * 0.54);
            final left = switch (side) {
              DoorSide.left => width - car - 4,
              DoorSide.right => 4.0,
              null => (width - car) / 2,
            };
            final body = Rect.fromLTWH(left, 2, car, height - 4);
            return Stack(
              children: <Widget>[
                Positioned.fill(
                  child: CustomPaint(
                    painter: _CarPainter(tokens: t, side: side, body: body),
                  ),
                ),
                if (side != null)
                  Positioned(
                    key: const Key('exit-here'),
                    top: 0,
                    bottom: 0,
                    // 문에서 나온 화살표 바깥쪽에 글자를 둔다.
                    left: side == DoorSide.left ? 8 : body.right + 44,
                    right: side == DoorSide.right ? 8 : width - body.left + 44,
                    child: Center(
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Text(
                          '이쪽으로\n내려요',
                          textAlign: TextAlign.center,
                          style: AppType.title.copyWith(color: t.brandStrong),
                        ),
                      ),
                    ),
                  ),
              ],
            );
          },
        ),
      ),
    );
  }
}

class _CarPainter extends CustomPainter {
  const _CarPainter({
    required this.tokens,
    required this.side,
    required this.body,
  });

  final AppTokens tokens;
  final DoorSide? side;
  final Rect body;

  /// 문 4개의 가운데 위치 (칸 길이에 대한 비율)
  static const List<double> _doors = <double>[0.14, 0.38, 0.62, 0.86];

  @override
  void paint(Canvas canvas, Size size) {
    final t = tokens;
    final doorLength = body.height * 0.085;
    final centers = <double>[
      for (final d in _doors) body.top + body.height * d,
    ];
    final side = this.side;

    // 승강장
    if (side != null) {
      final platform = side == DoorSide.right
          ? Rect.fromLTRB(body.right - 12, 0, size.width, size.height)
          : Rect.fromLTRB(0, 0, body.left + 12, size.height);
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          platform,
          const Radius.circular(AppTokens.rCard),
        ),
        Paint()..color = t.brandSoft,
      );
    }

    // 차체와 바닥
    final shell = RRect.fromRectAndRadius(body, const Radius.circular(20));
    canvas.drawRRect(shell, Paint()..color = t.surface);
    canvas.drawRRect(
      shell.deflate(2.5),
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 5
        ..color = t.borderStrong,
    );

    for (final s in DoorSide.values) {
      _seats(canvas, s, centers, doorLength);
      for (final y in centers) {
        _door(canvas, s, y, doorLength, open: s == side);
      }
    }
  }

  /// 문과 문 사이에 벽을 따라 놓인 좌석
  void _seats(Canvas canvas, DoorSide s, List<double> centers, double door) {
    final t = tokens;
    const depth = 30.0;
    final wall = s == DoorSide.left ? body.left + 9 : body.right - 9 - depth;
    final edges = <double>[
      body.top + 12 - door / 2,
      ...centers,
      body.bottom - 12 + door / 2,
    ];
    for (var i = 0; i + 1 < edges.length; i++) {
      final top = edges[i] + door / 2 + 5;
      final bottom = edges[i + 1] - door / 2 - 5;
      final length = bottom - top;
      if (length < 12) continue;
      // 가운데 긴 자리는 실제처럼 7석, 양 끝 짧은 자리는 길이에 맞춘다.
      final end = i == 0 || i + 2 == edges.length;
      final count = end ? math.max(1, (length / 14).round()) : 7;
      final pitch = length / count;
      for (var k = 0; k < count; k++) {
        final seat = Rect.fromLTWH(wall, top + pitch * k + 1, depth, pitch - 2);
        canvas.drawRRect(
          RRect.fromRectAndRadius(seat, const Radius.circular(4)),
          Paint()..color = t.brand.withValues(alpha: t.isDark ? 0.42 : 0.24),
        );
        // 등받이
        final back = s == DoorSide.left
            ? Rect.fromLTWH(seat.left, seat.top, 7, seat.height)
            : Rect.fromLTWH(seat.right - 7, seat.top, 7, seat.height);
        canvas.drawRRect(
          RRect.fromRectAndRadius(back, const Radius.circular(3)),
          Paint()..color = t.brand.withValues(alpha: t.isDark ? 0.75 : 0.5),
        );
      }
    }
  }

  void _door(
    Canvas canvas,
    DoorSide s,
    double y,
    double length, {
    required bool open,
  }) {
    final t = tokens;
    final out = s == DoorSide.left ? -1.0 : 1.0;
    final x = s == DoorSide.left ? body.left + 2.5 : body.right - 2.5;
    Paint pen(Color color, double width, [StrokeCap cap = StrokeCap.butt]) =>
        Paint()
          ..color = color
          ..strokeWidth = width
          ..strokeCap = cap
          ..strokeJoin = StrokeJoin.round
          ..style = PaintingStyle.stroke;
    if (!open) {
      canvas.drawLine(
        Offset(x, y - length / 2),
        Offset(x, y + length / 2),
        pen(t.inkMuted, 7),
      );
      canvas.drawLine(Offset(x - 4, y), Offset(x + 4, y), pen(t.surface, 2));
      return;
    }
    // 열린 문: 벽이 트이고, 문짝은 양옆으로 밀려나 있다.
    canvas.drawLine(
      Offset(x, y - length / 2),
      Offset(x, y + length / 2),
      pen(t.brandSoft, 8),
    );
    for (final d in <double>[-1, 1]) {
      canvas.drawLine(
        Offset(x, y + d * length / 2),
        Offset(x, y + d * (length / 2 + length * 0.3)),
        pen(t.brandStrong, 8, StrokeCap.round),
      );
    }
    // 칸 안에서 승강장으로 나가는 화살표
    final from = Offset(x - out * 34, y);
    final to = Offset(x + out * 34, y);
    final arrow = pen(t.brand, 5, StrokeCap.round);
    canvas.drawLine(from, to, arrow);
    canvas.drawPath(
      Path()
        ..moveTo(to.dx - out * 10, to.dy - 10)
        ..lineTo(to.dx, to.dy)
        ..lineTo(to.dx - out * 10, to.dy + 10),
      arrow,
    );
  }

  @override
  bool shouldRepaint(_CarPainter old) =>
      old.tokens != tokens || old.side != side || old.body != body;
}
