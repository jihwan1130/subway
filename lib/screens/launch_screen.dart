import 'dart:math' as math;
import 'dart:ui' show ImageFilter;

import 'package:flutter/material.dart';

import '../design/tokens.dart';
import 'consumer_home.dart';

/// 시작(스플래시) 화면 — `dochak-splash-claude-handoff/splash-preview.html` 시안 구현.
///
/// 역 사진 배경 위에 문구 · 정면 열차 로고(고정) · 선로 위 작은 측면 열차(출발 모션)를
/// 보여주고, 기존과 같은 시간(1.2초)이 지나면 [ConsumerHome] 으로 넘어간다.
/// 시안의 1.65초 모션은 구간 비율과 가속 곡선을 그대로 두고 이 시간 안에 압축했다.
class LaunchScreen extends StatefulWidget {
  const LaunchScreen({super.key});

  @override
  State<LaunchScreen> createState() => _LaunchScreenState();
}

class _LaunchScreenState extends State<LaunchScreen>
    with SingleTickerProviderStateMixin {
  static const Duration duration = Duration(milliseconds: 1200);

  late final AnimationController _motion = AnimationController(
    vsync: this,
    duration: duration,
  );
  bool _ready = false;
  bool _precached = false;

  @override
  void initState() {
    super.initState();
    _motion.forward().whenComplete(() {
      if (mounted) setState(() => _ready = true);
    });
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_precached) return;
    _precached = true;
    // 큰 배경 사진이 늦게 떠서 빈 화면이 보이지 않게 미리 읽어 둔다.
    precacheImage(const AssetImage(SplashArt.background), context);
    precacheImage(const AssetImage(SplashArt.trainLogo), context);
  }

  @override
  void dispose() {
    _motion.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final reduceMotion = MediaQuery.disableAnimationsOf(context);
    return AnimatedSwitcher(
      // 스플래시가 흐려지고 홈이 서서히 나타나는 페이드 (움직임 없음)
      duration: reduceMotion ? const Duration(milliseconds: 250) : _handoff,
      switchInCurve: Curves.easeInOut,
      switchOutCurve: Curves.easeInOut,
      layoutBuilder: (current, previous) => Stack(
        fit: StackFit.expand,
        children: <Widget>[...previous, ?current],
      ),
      transitionBuilder: (child, animation) =>
          FadeTransition(opacity: animation, child: child),
      child: _ready
          ? const ConsumerHome(key: Key('launch-home'))
          : SplashView(
              key: const Key('launch-splash'),
              progress: _motion,
              reduceMotion: reduceMotion,
            ),
    );
  }

  /// 스플래시 → 홈 페이드 시간. 홈은 기존과 같은 시점(1.2초)에 나타나기 시작한다.
  static const Duration _handoff = Duration(milliseconds: 1050);
}

/// 시안에서 쓰는 이미지와 색.
class SplashArt {
  SplashArt._();

  static const String background = 'assets/splash/station_background.png';
  static const String trainLogo = 'assets/splash/train_logo_red_blue.png';

  static const Color stage = Color(0xFFF7F1E9);
  static const Color headline = Color(0xFF153E78);
  static const Color loadingText = Color(0xFFFFF9EE);
  static const Color loadingShadow = Color(0xFF15243B);
}

/// 스플래시 한 장. [progress] 0→1 이 시안의 출발 모션 한 번이다.
class SplashView extends StatelessWidget {
  const SplashView({
    super.key,
    required this.progress,
    this.reduceMotion = false,
  });

  final Animation<double> progress;
  final bool reduceMotion;

  // 시안 수치 (화면 크기에 대한 비율)
  static const double _headlineTop = 0.121;
  static const double _headlineSide = 0.08;
  static const double _logoCenterY = 0.49;
  static const double _logoWidth = 0.49;
  static const double _loadingBottom = 0.22;
  static const double _trackWidth = 0.82;
  static const double _trackHeight = 46;
  static const double _trackGap = 12;

  static TextStyle _headlineStyle(double width) {
    // 로고의 둥근 글씨와 어울리는 주아체. 본문 폰트보다 작아 보여서 시안
    // clamp(20px, 8.1cqw, 27px) 보다 4px 크게 쓴다. 이미 굵은 폰트라
    // w400 으로 둬야 가짜 굵기가 덧입혀지지 않는다.
    final size = (width * 0.081 + 4).clamp(24.0, 31.0);
    return TextStyle(
      fontFamily: 'Jua',
      fontFamilyFallback: const <String>[AppType.family, ...AppType.fallback],
      fontWeight: FontWeight.w400,
      fontSize: size,
      height: 1.36,
      letterSpacing: -0.02 * size,
      color: SplashArt.headline,
    );
  }

  static const TextStyle _loadingStyle = TextStyle(
    fontFamily: AppType.family,
    fontFamilyFallback: AppType.fallback,
    fontWeight: FontWeight.w700,
    fontSize: 13,
    height: 1.5,
    letterSpacing: -0.025 * 13,
    color: SplashArt.loadingText,
    shadows: <Shadow>[
      Shadow(
        color: SplashArt.loadingShadow,
        offset: Offset(0, 1),
        blurRadius: 7,
      ),
    ],
  );

  static const String _headline = '내릴 역은\n우리가 기억할게요.';
  static const String _loading = '하차 알림을 준비하고 있어요';

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: SplashArt.stage,
      body: LayoutBuilder(
        builder: (context, constraints) {
          final w = constraints.maxWidth;
          final h = constraints.maxHeight;
          final textScaler = MediaQuery.textScalerOf(context);

          // 문구 높이를 재서, 작은 화면에서도 로고가 문구·로딩과 겹치지 않게 한다.
          final headline = TextPainter(
            text: TextSpan(text: _headline, style: _headlineStyle(w)),
            textAlign: TextAlign.center,
            textDirection: TextDirection.ltr,
            textScaler: textScaler,
          )..layout(maxWidth: w * (1 - _headlineSide * 2));
          final loadingLine = TextPainter(
            text: const TextSpan(text: _loading, style: _loadingStyle),
            textDirection: TextDirection.ltr,
            textScaler: textScaler,
          )..layout(maxWidth: w);
          final headlineBottom = h * _headlineTop + headline.height;
          final loadingTop =
              h * (1 - _loadingBottom) -
              loadingLine.height -
              _trackGap -
              _trackHeight;
          final centerY = h * _logoCenterY;
          final room = math.min(
            centerY - headlineBottom - 12,
            loadingTop - centerY - 8,
          );
          final logoSize = math.max(0.0, math.min(w * _logoWidth, room * 2));

          return Stack(
            children: <Widget>[
              // 역 사진: cover, 밝기 94%
              Positioned.fill(
                child: ColorFiltered(
                  colorFilter: const ColorFilter.matrix(<double>[
                    0.94, 0, 0, 0, 0, //
                    0, 0.94, 0, 0, 0, //
                    0, 0, 0.94, 0, 0, //
                    0, 0, 0, 1, 0,
                  ]),
                  child: Image.asset(
                    SplashArt.background,
                    fit: BoxFit.cover,
                    gaplessPlayback: true,
                  ),
                ),
              ),
              // 위쪽 밝은 안개 + 아래쪽 남색 그라데이션
              const Positioned.fill(
                child: IgnorePointer(
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                        colors: <Color>[
                          Color(0xDCEEF6FB),
                          Color(0xC7EEF6FB),
                          Color(0x12EEF6FB),
                          Color(0x00EEF6FB),
                          Color(0x00142338),
                          Color(0x50142338),
                          Color(0xCC142338),
                        ],
                        stops: <double>[0, 0.15, 0.39, 0.58, 0.58, 0.74, 1],
                      ),
                    ),
                  ),
                ),
              ),
              // 정면 열차 로고 (고정)
              Positioned(
                key: const Key('splash-logo'),
                left: (w - logoSize) / 2,
                top: centerY - logoSize / 2,
                width: logoSize,
                height: logoSize,
                child: const _ShadowedLogo(),
              ),
              // 문구
              Positioned(
                key: const Key('splash-headline'),
                top: h * _headlineTop,
                left: w * _headlineSide,
                right: w * _headlineSide,
                child: Text(
                  _headline,
                  textAlign: TextAlign.center,
                  style: _headlineStyle(w),
                ),
              ),
              // 로딩: 선로 위 출발 열차 + 문구
              Positioned(
                key: const Key('splash-loading'),
                left: 0,
                right: 0,
                bottom: h * _loadingBottom,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: <Widget>[
                    SizedBox(
                      width: w * _trackWidth,
                      height: _trackHeight,
                      child: ShaderMask(
                        // 양 끝 8% 를 흐리게 (mask-image)
                        blendMode: BlendMode.dstIn,
                        shaderCallback: (rect) => const LinearGradient(
                          colors: <Color>[
                            Color(0x00000000),
                            Color(0xFF000000),
                            Color(0xFF000000),
                            Color(0x00000000),
                          ],
                          stops: <double>[0, 0.08, 0.92, 1],
                        ).createShader(rect),
                        child: ClipRect(
                          child: AnimatedBuilder(
                            animation: progress,
                            builder: (context, _) => CustomPaint(
                              size: Size(w * _trackWidth, _trackHeight),
                              painter: _DepartureTrackPainter(
                                DepartureMotion.at(
                                  progress.value,
                                  reduceMotion: reduceMotion,
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: _trackGap),
                    const Text(
                      _loading,
                      textAlign: TextAlign.center,
                      style: _loadingStyle,
                    ),
                  ],
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}

/// 로고 + drop-shadow(0 9px 15px #1724365e). 이미지 모양 그대로 그림자를 만든다.
class _ShadowedLogo extends StatelessWidget {
  const _ShadowedLogo();

  @override
  Widget build(BuildContext context) {
    final logo = Image.asset(
      SplashArt.trainLogo,
      fit: BoxFit.contain,
      gaplessPlayback: true,
      semanticLabel: '도착했어',
    );
    return Stack(
      fit: StackFit.expand,
      children: <Widget>[
        Transform.translate(
          offset: const Offset(0, 9),
          child: ImageFiltered(
            imageFilter: ImageFilter.blur(sigmaX: 7.5, sigmaY: 7.5),
            child: ColorFiltered(
              colorFilter: const ColorFilter.mode(
                Color(0x5E172436),
                BlendMode.srcIn,
              ),
              child: ExcludeSemantics(child: logo),
            ),
          ),
        ),
        logo,
      ],
    );
  }
}

/// 출발 모션 한 순간의 상태.
@immutable
class DepartureMotion {
  const DepartureMotion({
    required this.trainX,
    required this.trailOpacity,
    required this.trainOpacity,
  });

  /// 선로 폭에 대한 열차 왼쪽 끝 위치 (0.10 정차 → 1.22 선로 밖)
  final double trainX;
  final double trailOpacity;
  final double trainOpacity;

  static const double start = 0.10;
  static const double end = 1.22;
  static const Curve _accelerate = Cubic(0.55, 0.02, 0.83, 0.69);

  /// 시안 keyframes 그대로:
  /// - 위치: 0~20% 정차, 20~85% cubic-bezier(.55,.02,.83,.69) 로 가속, 85% 이후 선로 밖
  /// - 잔광: 0~32% 없음 → 57% 최대 → 72% 유지 → 88% 사라짐 (구간마다 ease)
  /// - 움직임 줄이기 설정이면 제자리에서 75% 이후 흐려지기만 한다.
  static DepartureMotion at(double t, {bool reduceMotion = false}) {
    t = t.clamp(0.0, 1.0);
    if (reduceMotion) {
      final fade = t <= 0.75 ? 1.0 : 1 - 0.5 * ((t - 0.75) / 0.25);
      return DepartureMotion(
        trainX: start,
        trailOpacity: 0,
        trainOpacity: fade,
      );
    }
    final double x;
    if (t <= 0.20) {
      x = start;
    } else if (t >= 0.85) {
      x = end;
    } else {
      x = start + (end - start) * _accelerate.transform((t - 0.20) / 0.65);
    }
    double segment(double from, double to) =>
        Curves.ease.transform(((t - from) / (to - from)).clamp(0.0, 1.0));
    final double trail;
    if (t <= 0.32 || t >= 0.88) {
      trail = 0;
    } else if (t < 0.57) {
      trail = segment(0.32, 0.57);
    } else if (t <= 0.72) {
      trail = 1;
    } else {
      trail = 1 - segment(0.72, 0.88);
    }
    return DepartureMotion(trainX: x, trailOpacity: trail, trainOpacity: 1);
  }
}

/// 선로 두 줄 + 잔광 + 은색·빨강·파랑 측면 열차 (시안의 CSS 도형과 같은 치수).
class _DepartureTrackPainter extends CustomPainter {
  _DepartureTrackPainter(this.motion);

  final DepartureMotion motion;

  static const double _trainW = 70;
  static const double _trainH = 23;

  @override
  void paint(Canvas canvas, Size size) {
    final h = size.height;

    // 선로: bottom 5px 높이 2px (#e2ecfaac) + 4px 아래 그림자 줄 (#c1d2ea72)
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTWH(0, h - 7, size.width, 2),
        const Radius.circular(5),
      ),
      Paint()..color = const Color(0xACE2ECFA),
    );
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTWH(0, h - 3, size.width, 2),
        const Radius.circular(5),
      ),
      Paint()..color = const Color(0x72C1D2EA),
    );

    final left = motion.trainX * size.width;
    final top = h - 7 - _trainH;

    // 잔광 (빠른 구간에만)
    if (motion.trailOpacity > 0) {
      final a = motion.trailOpacity;
      final trail = Rect.fromLTWH(left - 48, h - 17 - 2, 50, 2);
      canvas.drawRect(
        trail.translate(7, 5).deflate(0.5),
        Paint()..color = Color.fromRGBO(220, 234, 255, 0.4 * a),
      );
      canvas.drawRect(
        trail,
        Paint()
          ..shader = LinearGradient(
            colors: <Color>[
              const Color(0x00DCEAFF),
              Color.fromRGBO(220, 234, 255, 0.69 * a),
            ],
          ).createShader(trail),
      );
    }

    if (motion.trainOpacity <= 0) return;
    canvas.saveLayer(
      Rect.fromLTWH(left - 2, top - 2, _trainW + 4, _trainH + 6),
      Paint()..color = Color.fromRGBO(0, 0, 0, motion.trainOpacity),
    );
    canvas.translate(left, top);
    _paintTrain(canvas);
    canvas.restore();
  }

  void _paintTrain(Canvas canvas) {
    const body = Rect.fromLTWH(0, 0, _trainW, _trainH);
    RRect shape(Rect r) => RRect.fromRectAndCorners(
      r,
      topLeft: const Radius.circular(6),
      topRight: const Radius.circular(17),
      bottomRight: const Radius.circular(6),
      bottomLeft: const Radius.circular(4),
    );

    // box-shadow: 0 2px 0 #29384b (아래 그림자)
    canvas.drawRRect(
      shape(body.translate(0, 2)),
      Paint()..color = const Color(0xFF29384B),
    );
    // 차체: 은색 → 빨강 띠 → 파랑 띠
    canvas.drawRRect(
      shape(body),
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: <Color>[
            Color(0xFFFCFDFE),
            Color(0xFFD8DDE4),
            Color(0xFFD32C45),
            Color(0xFFD32C45),
            Color(0xFF1851AC),
            Color(0xFF1851AC),
          ],
          stops: <double>[0, 0.65, 0.66, 0.77, 0.78, 1],
        ).createShader(body),
    );
    // 테두리 1px #aab5c0
    canvas.drawRRect(
      shape(body.deflate(0.5)),
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1
        ..color = const Color(0xFFAAB5C0),
    );

    // 옆 창문: 테두리 안쪽 기준 left 6, right 21, top 4, 높이 7, 9px 창 + 4px 기둥
    const windows = Rect.fromLTRB(1 + 6, 1 + 4, _trainW - 1 - 21, 1 + 4 + 7);
    canvas.save();
    canvas.clipRRect(
      RRect.fromRectAndRadius(windows, const Radius.circular(1)),
    );
    final glass = Paint()..color = const Color(0xFF365479);
    for (var x = windows.left; x < windows.right; x += 13) {
      canvas.drawRect(Rect.fromLTWH(x, windows.top, 9, windows.height), glass);
    }
    canvas.restore();

    // 운전석 창 (skewX 17deg) + 그 아래 노란 전조등
    const cab = Rect.fromLTWH(_trainW - 1 - 5 - 12, 1 + 3, 12, 8);
    canvas.save();
    canvas.translate(cab.center.dx, cab.center.dy);
    canvas.transform(Matrix4.skewX(17 * math.pi / 180).storage);
    final local = Rect.fromCenter(center: Offset.zero, width: 12, height: 8);
    canvas.drawRRect(
      RRect.fromRectAndCorners(
        local,
        topLeft: const Radius.circular(2),
        topRight: const Radius.circular(5),
        bottomRight: const Radius.circular(3),
        bottomLeft: const Radius.circular(2),
      ),
      Paint()..color = const Color(0xFF213851),
    );
    // box-shadow: 5px 9px 0 -3px #ffeaaa
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        local.translate(5, 9).deflate(3),
        const Radius.circular(1),
      ),
      Paint()..color = const Color(0xFFFFEAAA),
    );
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _DepartureTrackPainter old) =>
      old.motion.trainX != motion.trainX ||
      old.motion.trailOpacity != motion.trailOpacity ||
      old.motion.trainOpacity != motion.trainOpacity;
}
