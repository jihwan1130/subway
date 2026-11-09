import 'package:flutter/material.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';

import 'app/app_shell.dart';
import 'data/demo_trip.dart';
import 'design/tokens.dart';
import 'screens/arrived_screen.dart';
import 'screens/destination_screen.dart';
import 'screens/line_map_screen.dart';
import 'screens/one_stop_alert_screen.dart';
import 'screens/permission_screen.dart';
import 'screens/routes.dart';
import 'screens/splash_screen.dart';
import 'screens/style_guide_screen.dart';
import 'screens/train_check_screen.dart';

Future<void> main() async {
  // .env 가 없어도(키 미설정 상태) 앱은 데모 데이터로 정상 동작해야 한다.
  try {
    await dotenv.load(fileName: '.env');
  } catch (_) {
    dotenv.testLoad(fileInput: '');
  }
  runApp(const DochakApp());
}

/// '도착했어' 하차 알림 앱 — 모바일 UI 시안 / 클릭 가능한 프로토타입.
///
/// 예시 데이터와 데모 이동만 사용하며 실제 열차 조회·백그라운드 알림은 포함하지 않는다.
class DochakApp extends StatefulWidget {
  const DochakApp({super.key});

  @override
  State<DochakApp> createState() => _DochakAppState();
}

class _DochakAppState extends State<DochakApp> {
  // 최초 표시는 컬러 라이트 UI.
  UiMode _mode = UiMode.color;
  final TripState _trip = TripState();

  @override
  void initState() {
    super.initState();
    // 선택한 호선이 바뀌면 앱 전체 색을 다시 만든다.
    _trip.addListener(_onTripChanged);
  }

  @override
  void dispose() {
    _trip.removeListener(_onTripChanged);
    _trip.dispose();
    super.dispose();
  }

  void _onTripChanged() => setState(() {});

  @override
  Widget build(BuildContext context) {
    final AppTokens tokens = _mode == UiMode.color
        ? AppTokens.forLine(_trip.line.color)
        : AppTokens.wire;

    return AppTokensScope(
      tokens: tokens,
      child: ModeScope(
        mode: _mode,
        onToggle: (UiMode m) => setState(() => _mode = m),
        child: TripScope(
          trip: _trip,
          child: MaterialApp(
            title: '도착했어',
            debugShowCheckedModeBanner: false,
            theme: _themeFor(tokens),
            initialRoute: AppRoutes.splash,
            routes: <String, WidgetBuilder>{
              AppRoutes.splash: (_) => const SplashScreen(),
              AppRoutes.trainCheck: (_) => const TrainCheckScreen(),
              AppRoutes.destination: (_) => const DestinationScreen(),
              AppRoutes.permission: (_) => const PermissionScreen(),
              AppRoutes.lineMap: (_) => const LineMapScreen(),
              AppRoutes.oneStopAlert: (_) => const OneStopAlertScreen(),
              AppRoutes.oneMinuteBanner: (_) =>
                  const LineMapScreen(withBanner: true),
              AppRoutes.arrived: (_) => const ArrivedScreen(),
              AppRoutes.styleGuide: (_) => const StyleGuideScreen(),
            },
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
    );
  }

  // ColorScheme.fromSeed 는 비싸서 같은 팔레트면 다시 만들지 않는다.
  Color? _themedBrand;
  ThemeData? _cachedTheme;

  ThemeData _themeFor(AppTokens t) {
    if (_cachedTheme != null && _themedBrand == t.brand) return _cachedTheme!;
    _themedBrand = t.brand;
    return _cachedTheme = _buildTheme(t);
  }

  ThemeData _buildTheme(AppTokens t) {
    return ThemeData(
      useMaterial3: true,
      brightness: Brightness.light,
      scaffoldBackgroundColor: t.bg,
      fontFamilyFallback: AppType.fallback,
      colorScheme: ColorScheme.fromSeed(
        seedColor: t.brand,
        brightness: Brightness.light,
      ).copyWith(surface: t.surface),
      splashFactory: InkRipple.splashFactory,
      dividerColor: t.border,
    );
  }
}
