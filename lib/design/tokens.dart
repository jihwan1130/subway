import 'package:flutter/widgets.dart';

import '../data/seoul_subway.dart';

/// 색상 · 글자 · 간격 스타일 토큰.
///
/// 컬러 라이트 UI와 회색 와이어프레임 두 가지 모드를 같은 토큰 구조로 제공한다.
/// 화면 코드는 항상 `AppTokens.of(context)` 로만 값을 읽고,
/// 직접 색상 리터럴을 쓰지 않는다.
enum UiMode { color, wire }

@immutable
class AppTokens {
  const AppTokens({
    required this.mode,
    required this.brand,
    required this.brandStrong,
    required this.brandDeep,
    required this.brandSoft,
    required this.brandTint,
    required this.onBrand,
    required this.bg,
    required this.surface,
    required this.surfaceAlt,
    required this.border,
    required this.borderStrong,
    required this.ink,
    required this.inkSub,
    required this.inkMuted,
    required this.inkOnTint,
    required this.shadow,
    required this.borderWidth,
  });

  final UiMode mode;

  /// 로고 초록 계열
  final Color brand;
  final Color brandStrong;
  final Color brandDeep;
  final Color brandSoft;
  final Color brandTint;
  final Color onBrand;

  /// 배경 / 면
  final Color bg;
  final Color surface;
  final Color surfaceAlt;

  /// 선
  final Color border;
  final Color borderStrong;
  final double borderWidth;

  /// 글자
  final Color ink;
  final Color inkSub;
  final Color inkMuted;
  final Color inkOnTint;

  final Color shadow;

  bool get isWire => mode == UiMode.wire;

  // ── 간격 (4의 배수) ────────────────────────────────────────────
  static const double s4 = 4;
  static const double s8 = 8;
  static const double s12 = 12;
  static const double s16 = 16;
  static const double s20 = 20;
  static const double s24 = 24;
  static const double s32 = 32;
  static const double s40 = 40;

  /// 화면 좌우 기본 여백
  static const double gutter = 20;

  // ── 모서리 ────────────────────────────────────────────────────
  static const double rCard = 20;
  static const double rField = 14;
  static const double rButton = 14;
  static const double rChip = 999;

  /// 터치 영역 최소 높이
  static const double tapMin = 56;

  // ── 컬러 라이트 UI ────────────────────────────────────────────

  /// 선택한 호선 색에서 전체 팔레트를 만든다.
  ///
  /// 호선 색을 그대로 버튼 바탕에 쓰면 흰 글씨 대비가 모자란 경우가 있어
  /// (3·4·9호선 등) 흰 글씨 대비 4.5:1 을 만족할 때까지 명도를 낮춘다.
  /// 배경·테두리·글자색도 같은 색상(hue)을 아주 옅게 섞어 톤을 맞춘다.
  static AppTokens forLine(Color seed) {
    final HSLColor hsl = HSLColor.fromColor(seed);
    final double hue = hsl.hue;
    final double sat = hsl.saturation;

    Color tone(double lightness, double saturation) => HSLColor.fromAHSL(
          1,
          hue,
          saturation.clamp(0.0, 1.0),
          lightness.clamp(0.0, 1.0),
        ).toColor();

    // 흰 글씨가 읽히는 선까지 어둡게
    double l = hsl.lightness;
    Color brand = tone(l, sat);
    while (_contrastWithWhite(brand) < 4.5 && l > 0.1) {
      l -= 0.02;
      brand = tone(l, sat);
    }

    return AppTokens(
      mode: UiMode.color,
      brand: brand,
      brandStrong: tone(l - 0.08, sat),
      brandDeep: tone(0.17, (sat * 0.9).clamp(0.3, 1.0)),
      brandSoft: tone(0.92, (sat * 0.55).clamp(0.18, 0.55)),
      brandTint: tone(0.965, (sat * 0.5).clamp(0.15, 0.5)),
      onBrand: const Color(0xFFFFFFFF),
      bg: tone(0.965, 0.08),
      surface: const Color(0xFFFFFFFF),
      surfaceAlt: tone(0.975, 0.10),
      border: tone(0.90, 0.09),
      borderStrong: tone(0.80, 0.10),
      borderWidth: 1,
      ink: tone(0.08, 0.08),
      inkSub: tone(0.36, 0.08),
      inkMuted: tone(0.58, 0.06),
      inkOnTint: tone(0.26, (sat * 0.95).clamp(0.3, 1.0)),
      shadow: const Color(0x14000000),
    );
  }

  static double _contrastWithWhite(Color c) =>
      1.05 / (c.computeLuminance() + 0.05);

  /// 기본값 — 로고와 같은 2호선 초록.
  static final AppTokens light = forLine(SeoulSubway.line2.color);

  // ── 회색 와이어프레임 ─────────────────────────────────────────
  static const AppTokens wire = AppTokens(
    mode: UiMode.wire,
    brand: Color(0xFF6E7673),
    brandStrong: Color(0xFF4C5350),
    brandDeep: Color(0xFF323836),
    brandSoft: Color(0xFFEDEEEE),
    brandTint: Color(0xFFF6F7F7),
    onBrand: Color(0xFFFFFFFF),
    bg: Color(0xFFF2F3F3),
    surface: Color(0xFFFFFFFF),
    surfaceAlt: Color(0xFFF6F7F7),
    border: Color(0xFFBFC4C2),
    borderStrong: Color(0xFF8E9693),
    borderWidth: 1.4,
    ink: Color(0xFF2A2F2D),
    inkSub: Color(0xFF5F6663),
    inkMuted: Color(0xFF9AA09D),
    inkOnTint: Color(0xFF4C5350),
    shadow: Color(0x00000000),
  );

  static AppTokens of(BuildContext context) {
    final scope =
        context.dependOnInheritedWidgetOfExactType<_AppTokensScope>();
    return scope?.tokens ?? AppTokens.light;
  }
}

class AppTokensScope extends StatelessWidget {
  const AppTokensScope({
    super.key,
    required this.tokens,
    required this.child,
  });

  final AppTokens tokens;
  final Widget child;

  @override
  Widget build(BuildContext context) =>
      _AppTokensScope(tokens: tokens, child: child);
}

class _AppTokensScope extends InheritedWidget {
  const _AppTokensScope({required this.tokens, required super.child});

  final AppTokens tokens;

  @override
  bool updateShouldNotify(_AppTokensScope oldWidget) =>
      oldWidget.tokens.mode != tokens.mode ||
      oldWidget.tokens.brand != tokens.brand;
}

/// 글자 스타일. 제목과 역 이름은 크고 굵게.
class AppType {
  AppType._();

  static const List<String> fallback = <String>[
    'Pretendard',
    'Pretendard Variable',
    'Noto Sans KR',
    'Apple SD Gothic Neo',
    'Malgun Gothic',
    'Segoe UI',
  ];

  static TextStyle _base(
    double size,
    FontWeight weight, {
    double height = 1.35,
    double spacing = -0.2,
  }) =>
      TextStyle(
        fontSize: size,
        fontWeight: weight,
        height: height,
        letterSpacing: spacing,
        fontFamilyFallback: fallback,
      );

  /// 화면 제목 (내릴까요? / 지금 어떤 열차에 타고 있나요?)
  static TextStyle get display => _base(30, FontWeight.w800, height: 1.28);
  static TextStyle get title => _base(24, FontWeight.w800, height: 1.3);

  /// 역 이름 — 크고 명확하게
  static TextStyle get stationLg => _base(26, FontWeight.w800);
  static TextStyle get stationMd => _base(20, FontWeight.w700);

  static TextStyle get sectionLabel => _base(15, FontWeight.w700);
  static TextStyle get body => _base(16, FontWeight.w500, height: 1.5);
  static TextStyle get bodyStrong => _base(16, FontWeight.w700, height: 1.5);
  static TextStyle get caption => _base(13.5, FontWeight.w500, height: 1.45);
  static TextStyle get chip => _base(13, FontWeight.w700, spacing: 0);
  static TextStyle get button => _base(17, FontWeight.w800, spacing: -0.1);
  static TextStyle get hero => _base(34, FontWeight.w800, height: 1.2);
}
