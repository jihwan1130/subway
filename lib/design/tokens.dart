import 'dart:math' as math;

import 'package:flutter/widgets.dart';

/// 색상 · 글자 · 간격 스타일 토큰.
///
/// 색은 이 파일에서만 정의한다. 화면 코드는 항상 `AppTokens.of(context)` 로만
/// 값을 읽고, 색상 리터럴을 직접 쓰지 않는다.
///
/// 컬러 라이트 UI와 회색 와이어프레임 두 가지 모드를 같은 토큰 구조로 제공한다.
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
    required this.onBrandSub,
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
    this.brightness = Brightness.light,
  });

  final UiMode mode;

  /// 로고 초록 계열
  final Color brand;
  final Color brandStrong;
  final Color brandDeep;
  final Color brandSoft;
  final Color brandTint;
  final Color onBrand;
  final Color onBrandSub;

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

  /// 라이트 / 다크
  final Brightness brightness;

  bool get isWire => mode == UiMode.wire;
  bool get isDark => brightness == Brightness.dark;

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
  static const double rCard = 22;
  static const double rField = 16;
  static const double rButton = 16;
  static const double rChip = 999;

  /// 주 버튼 높이
  static const double buttonHeight = 58;

  /// 터치 영역 최소 높이
  static const double tapMin = 56;

  // ── 컬러 라이트 UI ────────────────────────────────────────────
  //
  // 시안 팔레트를 그대로 고정값으로 쓴다. 호선 색에서 자동으로 만들어 쓰던
  // 방식(명도 보정 + 옅은 혼합)은 전체 톤이 탁해져서 쓰지 않는다.
  // 호선 색은 노선 배지·노선도처럼 호선을 구분해야 하는 곳에서만 쓴다.
  static const AppTokens light = AppTokens(
    mode: UiMode.color,
    brand: Color(0xFF00803A), // 주 초록
    brandStrong: Color(0xFF00632C), // 진초록
    brandDeep: Color(0xFF00632C),
    brandSoft: Color(0xFFDDF3E4), // 연민트 — 선택 표시 배경
    brandTint: Color(0xFFEFF8F2),
    onBrand: Color(0xFFFFFFFF),
    onBrandSub: Color(0xFFC9E9D5), // 초록 바탕 위 보조 글자
    bg: Color(0xFFF6FAF7),
    surface: Color(0xFFFFFFFF),
    surfaceAlt: Color(0xFFEFF4F1),
    border: Color(0xFFD5E4DA),
    borderStrong: Color(0xFFB3CBBE),
    borderWidth: 1,
    ink: Color(0xFF0E1F16), // 본문 글자
    inkSub: Color(0xFF4A5E52), // 보조 글자
    inkMuted: Color(0xFF8A9A91),
    inkOnTint: Color(0xFF00632C), // 연민트 위 글자
    shadow: Color(0x12000000),
  );

  // ── 컬러 다크 UI ──────────────────────────────────────────────
  //
  // 토스·당근 다크 모드처럼 초록기 없는 중립 회색 바탕을 쓴다.
  // 카드는 바탕보다 한 단계 밝은 면으로 구분하고 테두리는 거의 보이지 않게,
  // 글자는 흰색 / 보조 회색 두 단계. 강조색은 버튼·선택 표시에만.
  static const AppTokens dark = AppTokens(
    mode: UiMode.color,
    brightness: Brightness.dark,
    brand: Color(0xFF14A352),
    brandStrong: Color(0xFF4CCB83), // 어두운 바탕 위 초록 글자·아이콘
    brandDeep: Color(0xFF0B6B35), // 초록 바탕 위 한 단계 진한 면
    brandSoft: Color(0xFF1E3A30),
    brandTint: Color(0xFF1F2D2B),
    onBrand: Color(0xFFFFFFFF),
    onBrandSub: Color(0xFFCDEBD9),
    bg: Color(0xFF17171C), // 바탕
    surface: Color(0xFF202027), // 카드
    surfaceAlt: Color(0xFF2C2C35), // 카드 안 칸·입력창·작은 버튼
    border: Color(0xFF27272F), // 카드와 거의 같은 색: 테두리가 도드라지지 않게
    borderStrong: Color(0xFF3A3A44),
    borderWidth: 1,
    ink: Color(0xFFF2F2F5),
    inkSub: Color(0xFF9E9EA7),
    inkMuted: Color(0xFF6E6E78),
    inkOnTint: Color(0xFF8BE0AE),
    shadow: Color(0x00000000),
  );

  // ── 회색 와이어프레임 ─────────────────────────────────────────
  static const AppTokens wire = AppTokens(
    mode: UiMode.wire,
    brand: Color(0xFF6E7673),
    brandStrong: Color(0xFF4C5350),
    brandDeep: Color(0xFF323836),
    brandSoft: Color(0xFFEDEEEE),
    brandTint: Color(0xFFF6F7F7),
    onBrand: Color(0xFFFFFFFF),
    onBrandSub: Color(0xFFD8DBDA),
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

  // ── 이용 노선 색 ──────────────────────────────────────────────
  //
  // 2호선은 위의 초록 팔레트를 그대로 쓰고, 다른 호선은 그 호선 색으로
  // 강조색 묶음을 만든다. 바탕·글자는 라이트/다크 기본값을 그대로 둔다.
  // 노란색·금색처럼 밝은 호선은 흰 글자가 읽히도록 명도를 자동으로 맞춘다.
  static final Map<String, AppTokens> _lineCache = <String, AppTokens>{};

  /// 라이트/다크 기본값 그대로 쓰는 호선 색 (2호선 초록).
  static const Color baseLineColor = Color(0xFF00A84D);

  static AppTokens forLine(Color lineColor, {required bool dark}) {
    if (lineColor == baseLineColor) {
      return dark ? AppTokens.dark : AppTokens.light;
    }
    return _lineCache.putIfAbsent(
      '${lineColor.toARGB32()}:$dark',
      () => _derive(lineColor, dark: dark),
    );
  }

  static double contrast(Color a, Color b) {
    final la = a.computeLuminance();
    final lb = b.computeLuminance();
    return (math.max(la, lb) + 0.05) / (math.min(la, lb) + 0.05);
  }

  /// 색조는 그대로 두고 명도만 바꿔서, [rules] 를 모두 만족하는 가장 가까운 색.
  /// 다 만족하는 명도가 없으면 가장 덜 어긋나는 색.
  static Color _fit(Color color, List<(Color, double)> rules) {
    final hsl = HSLColor.fromColor(color);
    Color? best;
    var bestGap = double.infinity;
    var bestScore = -double.infinity;
    for (var i = 0; i <= 100; i++) {
      final l = i / 100;
      final c = hsl.withLightness(l).toColor();
      final score = rules.map((r) => contrast(c, r.$1) / r.$2).reduce(math.min);
      final gap = (l - hsl.lightness).abs();
      if (score >= 1) {
        if (bestScore < 1 || gap < bestGap) {
          best = c;
          bestGap = gap;
          bestScore = score;
        }
      } else if (bestScore < 1 && score > bestScore) {
        best = c;
        bestScore = score;
      }
    }
    return best ?? color;
  }

  static AppTokens _derive(Color line, {required bool dark}) {
    final base = dark ? AppTokens.dark : AppTokens.light;
    const white = Color(0xFFFFFFFF);
    // 버튼 면: 흰 글자가 읽히고, 다크에서는 바탕 위에서도 보이게.
    final brand = _fit(line, <(Color, double)>[
      (white, dark ? 3.2 : 3.6),
      if (dark) (base.bg, 2.6),
    ]);
    final brandDeep = _fit(
      HSLColor.fromColor(brand)
          .withLightness(
            (HSLColor.fromColor(brand).lightness - 0.12).clamp(0.0, 1.0),
          )
          .toColor(),
      <(Color, double)>[(white, 5.5)],
    );
    // 바탕 위에 쓰는 강조 글자·아이콘
    final brandStrong = _fit(line, <(Color, double)>[
      (base.surface, 4.5),
      (base.bg, 4.5),
    ]);
    final brandSoft = Color.alphaBlend(
      line.withValues(alpha: dark ? 0.24 : 0.15),
      base.surface,
    );
    final brandTint = Color.alphaBlend(
      line.withValues(alpha: dark ? 0.12 : 0.07),
      base.surface,
    );
    final inkOnTint = _fit(line, <(Color, double)>[(brandSoft, 4.5)]);
    Color tinted(Color c, double a) =>
        Color.alphaBlend(line.withValues(alpha: a), c);
    return AppTokens(
      mode: UiMode.color,
      brightness: base.brightness,
      brand: brand,
      brandStrong: brandStrong,
      brandDeep: brandDeep,
      brandSoft: brandSoft,
      brandTint: brandTint,
      onBrand: white,
      onBrandSub: Color.alphaBlend(white.withValues(alpha: 0.78), brand),
      // 라이트 바탕의 초록 기운을 빼고 호선 색을 아주 살짝만 섞는다.
      bg: dark ? base.bg : tinted(const Color(0xFFF6F8F7), 0.03),
      surface: base.surface,
      surfaceAlt: dark
          ? base.surfaceAlt
          : tinted(const Color(0xFFF0F2F1), 0.04),
      border: dark ? base.border : tinted(const Color(0xFFDCE1DE), 0.08),
      borderStrong: dark
          ? base.borderStrong
          : tinted(const Color(0xFFB9C2BD), 0.10),
      borderWidth: base.borderWidth,
      ink: dark ? base.ink : const Color(0xFF14181A),
      inkSub: dark ? base.inkSub : const Color(0xFF4E5759),
      inkMuted: dark ? base.inkMuted : const Color(0xFF8C9496),
      inkOnTint: inkOnTint,
      shadow: base.shadow,
    );
  }

  static AppTokens of(BuildContext context) {
    final scope = context.dependOnInheritedWidgetOfExactType<_AppTokensScope>();
    return scope?.tokens ?? AppTokens.light;
  }
}

class AppTokensScope extends StatelessWidget {
  const AppTokensScope({super.key, required this.tokens, required this.child});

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
      !identical(oldWidget.tokens, tokens);
}

/// 글자 스타일. 제목과 역 이름은 크고 굵게.
///
/// 한글이 Pretendard 같은 시스템 대체 폰트로 떨어지면서 가늘어 보이던 문제를
/// 없애려고, 앱에 직접 넣은 Noto Sans KR 을 기본 글꼴로 고정한다.
class AppType {
  AppType._();

  static const String family = 'Noto Sans KR';

  static const List<String> fallback = <String>[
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
  }) => TextStyle(
    fontSize: size,
    fontWeight: weight,
    height: height,
    letterSpacing: spacing,
    fontFamily: family,
    fontFamilyFallback: fallback,
  );

  /// 화면 제목 (내릴까요? / 지금 어떤 열차에 타고 있나요?)
  static TextStyle get display =>
      _base(34, FontWeight.w800, height: 1.28, spacing: -1);
  static TextStyle get title =>
      _base(24, FontWeight.w800, height: 1.3, spacing: -0.6);

  /// 역 이름 — 크고 명확하게
  static TextStyle get stationLg =>
      _base(22, FontWeight.w800, height: 1.25, spacing: -0.5);
  static TextStyle get stationMd =>
      _base(20, FontWeight.w800, height: 1.25, spacing: -0.4);

  /// 하차 임박 화면의 큰 역 이름
  static TextStyle get stationHuge =>
      _base(110, FontWeight.w800, height: 1.0, spacing: -5);

  static TextStyle get sectionLabel =>
      _base(15, FontWeight.w700, spacing: -0.3);
  static TextStyle get body => _base(16, FontWeight.w500, height: 1.5);
  static TextStyle get bodyStrong => _base(16, FontWeight.w700, height: 1.5);
  static TextStyle get caption => _base(14, FontWeight.w500, height: 1.5);
  static TextStyle get captionStrong => _base(14, FontWeight.w700, height: 1.5);
  static TextStyle get chip => _base(13, FontWeight.w700, spacing: 0);
  static TextStyle get button => _base(17, FontWeight.w700, spacing: -0.3);

  /// 초록 카드 안의 큰 숫자/요약 문구
  static TextStyle get hero =>
      _base(32, FontWeight.w800, height: 1.2, spacing: -1);
}
