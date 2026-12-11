import 'package:flutter/material.dart';

import 'app/app_shell.dart';
import 'data/app_preferences.dart';
import 'data/demo_trip.dart';
import 'data/seoul_subway.dart';
import 'design/tokens.dart';
import 'screens/launch_screen.dart';

void main() => runApp(const DochakApp());

/// 도착했어: simple boarding setup, live journey, maps and notification settings.
class DochakApp extends StatefulWidget {
  const DochakApp({super.key, this.initialLine = SeoulSubway.line1});

  /// 처음 켰을 때 이용 노선 (기본 1호선, 탑승역 신도림).
  final SubwayLine initialLine;

  @override
  State<DochakApp> createState() => _DochakAppState();
}

class _DochakAppState extends State<DochakApp> {
  // 최초 표시는 컬러 라이트 UI.
  final UiMode _mode = UiMode.color;
  late final TripState _trip = TripState()
    ..prepareBoarding(
      line: widget.initialLine,
      station: widget.initialLine.stations.contains('신도림')
          ? '신도림'
          : widget.initialLine.stations.first,
      forward: true,
    );
  final AppPreferences _preferences = AppPreferences();

  @override
  void initState() {
    super.initState();
    _preferences.load();
  }

  @override
  void dispose() {
    _preferences.dispose();
    _trip.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    // 리스너를 따로 등록하지 않고, 이용 노선·테마가 바뀔 때마다 여기서 바로 다시 계산한다.
    // (hot reload 뒤에도 색이 멈추지 않게)
    return ListenableBuilder(
      listenable: Listenable.merge(<Listenable>[_trip, _preferences]),
      builder: (context, _) {
        // 기본은 라이트. 설정 > 화면에서 다크로 바꿀 수 있다.
        // 강조색은 이용 노선 색을 따른다 (2호선 = 기본 초록).
        final AppTokens tokens = AppTokens.forLine(
          _trip.line.color,
          dark: _preferences.darkMode,
        );
        return AppTokensScope(
          tokens: tokens,
          child: ModeScope(
            mode: _mode,
            onToggle: (_) {},
            child: TripScope(
              trip: _trip,
              child: PreferencesScope(
                preferences: _preferences,
                child: MaterialApp(
                  title: '도착했어',
                  debugShowCheckedModeBanner: false,
                  theme: _buildTheme(tokens),
                  home: const LaunchScreen(),
                  builder: (BuildContext context, Widget? child) {
                    // 넓은 화면(웹·데스크톱)에서는 휴대폰 폭으로 가운데 정렬한다.
                    return ColoredBox(
                      color: tokens.bg,
                      child: Center(
                        child: ConstrainedBox(
                          constraints: const BoxConstraints(maxWidth: 420),
                          child: child ?? const SizedBox.shrink(),
                        ),
                      ),
                    );
                  },
                ),
              ),
            ),
          ),
        );
      },
    );
  }

  static final ThemeData _lightTheme = _makeTheme(AppTokens.light);
  static final ThemeData _darkTheme = _makeTheme(AppTokens.dark);

  static final Map<AppTokens, ThemeData> _themes = <AppTokens, ThemeData>{};

  ThemeData _buildTheme(AppTokens t) => identical(t, AppTokens.light)
      ? _lightTheme
      : identical(t, AppTokens.dark)
      ? _darkTheme
      : _themes.putIfAbsent(t, () => _makeTheme(t));

  static ThemeData _makeTheme(AppTokens t) {
    final OutlineInputBorder field = OutlineInputBorder(
      borderRadius: BorderRadius.circular(AppTokens.rField),
      borderSide: BorderSide(color: t.border, width: t.borderWidth),
    );
    return ThemeData(
      useMaterial3: true,
      brightness: t.brightness,
      scaffoldBackgroundColor: t.bg,
      fontFamily: AppType.family,
      fontFamilyFallback: AppType.fallback,
      colorScheme:
          ColorScheme.fromSeed(
            seedColor: t.brand,
            brightness: t.brightness,
          ).copyWith(
            primary: t.brand,
            onPrimary: t.onBrand,
            surface: t.surface,
            onSurface: t.ink,
          ),
      splashFactory: InkRipple.splashFactory,
      dividerColor: t.border,
      textTheme: (t.isDark ? ThemeData.dark() : ThemeData.light()).textTheme
          .apply(
            fontFamily: AppType.family,
            fontFamilyFallback: AppType.fallback,
            bodyColor: t.ink,
            displayColor: t.ink,
          ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          foregroundColor: t.brandStrong,
          textStyle: AppType.bodyStrong,
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: t.surface,
        hintStyle: AppType.body.copyWith(color: t.inkMuted),
        contentPadding: const EdgeInsets.symmetric(
          horizontal: AppTokens.s16,
          vertical: AppTokens.s16,
        ),
        border: field,
        enabledBorder: field,
        focusedBorder: field.copyWith(
          borderSide: BorderSide(color: t.brand, width: 1.6),
        ),
      ),
      bottomSheetTheme: BottomSheetThemeData(
        backgroundColor: t.surface,
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
        ),
      ),
    );
  }
}
