import 'package:flutter/material.dart';

import '../app/app_shell.dart';
import '../design/components.dart';
import '../design/tokens.dart';
import 'routes.dart';

/// 화면 1 — 시작 화면.
/// 로고와 서비스 한 줄 소개를 보여주며, 로딩이 끝나면 열차 확인으로 자동 전환한다.
class SplashScreen extends StatefulWidget {
  const SplashScreen({super.key});

  @override
  State<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends State<SplashScreen>
    with SingleTickerProviderStateMixin {
  static const Duration _loadDuration = Duration(milliseconds: 1600);

  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: _loadDuration,
  )..forward();

  @override
  void initState() {
    super.initState();
    _controller.addStatusListener((AnimationStatus status) {
      if (status == AnimationStatus.completed) _goToTrainCheck();
    });
  }

  void _goToTrainCheck() {
    if (!mounted) return;
    final ModalRoute<void>? route = ModalRoute.of(context);
    // 스타일 가이드 등으로 다른 화면을 보고 있으면 자동 전환하지 않는다.
    if (route != null && !route.isCurrent) return;
    Navigator.of(context).pushReplacementNamed(AppRoutes.trainCheck);
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final AppTokens t = AppTokens.of(context);

    return AppScaffold(
      showBack: false,
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          const SizedBox(height: AppTokens.s32),
          Center(
            child: Container(
              width: 196,
              height: 196,
              decoration: BoxDecoration(
                color: t.surface,
                borderRadius: BorderRadius.circular(44),
                border: Border.all(color: t.border, width: t.borderWidth),
                boxShadow: t.isWire
                    ? null
                    : <BoxShadow>[
                        BoxShadow(
                          color: t.shadow,
                          blurRadius: 28,
                          offset: const Offset(0, 10),
                        ),
                      ],
              ),
              padding: const EdgeInsets.all(AppTokens.s12),
              child: ColorFiltered(
                colorFilter: t.isWire
                    ? const ColorFilter.matrix(<double>[
                        0.2126, 0.7152, 0.0722, 0, 0, //
                        0.2126, 0.7152, 0.0722, 0, 0, //
                        0.2126, 0.7152, 0.0722, 0, 0, //
                        0, 0, 0, 1, 0,
                      ])
                    : const ColorFilter.mode(
                        Colors.transparent,
                        BlendMode.dst,
                      ),
                child: Image.asset(
                  'assets/subway.png',
                  fit: BoxFit.contain,
                  semanticLabel: '도착했어 로고',
                ),
              ),
            ),
          ),
          const SizedBox(height: AppTokens.s32),
          Text(
            '도착했어',
            textAlign: TextAlign.center,
            style: AppType.hero.copyWith(color: t.ink),
          ),
          const SizedBox(height: AppTokens.s12),
          Text(
            '좋아하는 걸 보는 사이,\n내릴 역은 우리가 챙길게.',
            textAlign: TextAlign.center,
            style: AppType.body.copyWith(
              color: t.isWire ? t.inkSub : t.inkOnTint,
              fontWeight: FontWeight.w700,
              fontSize: 17,
            ),
          ),
          const SizedBox(height: AppTokens.s32),
          Center(
            child: SizedBox(
              width: 180,
              child: ClipRRect(
                borderRadius: BorderRadius.circular(AppTokens.rChip),
                child: AnimatedBuilder(
                  animation: _controller,
                  builder: (BuildContext context, Widget? _) {
                    return LinearProgressIndicator(
                      value: _controller.value,
                      minHeight: 8,
                      backgroundColor: t.brandSoft,
                      valueColor: AlwaysStoppedAnimation<Color>(t.brand),
                    );
                  },
                ),
              ),
            ),
          ),
          const SizedBox(height: AppTokens.s12),
          Text(
            '하차 알림을 준비하고 있어요',
            textAlign: TextAlign.center,
            style: AppType.caption.copyWith(color: t.inkMuted, fontSize: 14),
          ),
          const SizedBox(height: AppTokens.s32),
          const DemoNote(
            text: '검토용 시안입니다. 열차·시각·역 정보는 모두 예시이며 실제 조회 결과가 아닙니다.',
          ),
          const SizedBox(height: AppTokens.s12),
          Center(
            child: TextButton(
              onPressed: () =>
                  Navigator.of(context).pushNamed(AppRoutes.styleGuide),
              child: Text(
                '스타일 가이드 보기',
                style: AppType.caption.copyWith(
                  color: t.inkMuted,
                  fontWeight: FontWeight.w700,
                  decoration: TextDecoration.underline,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
