import 'package:flutter/material.dart';

import '../data/app_preferences.dart';
import '../data/demo_trip.dart';
import '../design/tokens.dart';

/// 데모 상태 공급자.
class TripScope extends InheritedNotifier<TripState> {
  const TripScope({super.key, required TripState trip, required super.child})
    : super(notifier: trip);

  static TripState of(BuildContext context) {
    final TripScope? scope = context
        .dependOnInheritedWidgetOfExactType<TripScope>();
    assert(scope != null, 'TripScope 가 트리에 없습니다.');
    return scope!.notifier!;
  }
}

/// 앱 설정(알림·즐겨찾기·테마) 공급자. 테마가 앱 전체에 걸리므로 맨 위에 둔다.
class PreferencesScope extends InheritedNotifier<AppPreferences> {
  const PreferencesScope({
    super.key,
    required AppPreferences preferences,
    required super.child,
  }) : super(notifier: preferences);

  static AppPreferences of(BuildContext context) {
    final PreferencesScope? scope = context
        .dependOnInheritedWidgetOfExactType<PreferencesScope>();
    assert(scope != null, 'PreferencesScope 가 트리에 없습니다.');
    return scope!.notifier!;
  }
}

/// 컬러 UI ↔ 회색 와이어프레임 전환 컨트롤러.
class ModeScope extends InheritedWidget {
  const ModeScope({
    super.key,
    required this.mode,
    required this.onToggle,
    required super.child,
  });

  final UiMode mode;
  final ValueChanged<UiMode> onToggle;

  static ModeScope of(BuildContext context) {
    final ModeScope? scope = context
        .dependOnInheritedWidgetOfExactType<ModeScope>();
    assert(scope != null, 'ModeScope 가 트리에 없습니다.');
    return scope!;
  }

  @override
  bool updateShouldNotify(ModeScope oldWidget) => oldWidget.mode != mode;
}

/// 모든 화면이 쓰는 공통 뼈대.
///
/// - 상단: 뒤로가기 + 컬러/와이어프레임 전환
/// - 본문: 스크롤 영역
/// - 하단: 화면 아래쪽에 고정되는 주요 버튼 영역
class AppScaffold extends StatelessWidget {
  const AppScaffold({
    super.key,
    required this.body,
    this.bottom,
    this.showBack = true,
    this.topBanner,
    this.padBody = true,
    this.backgroundColor,
  });

  final Widget body;
  final Widget? bottom;
  final bool showBack;
  final Widget? topBanner;
  final bool padBody;
  final Color? backgroundColor;

  @override
  Widget build(BuildContext context) {
    final AppTokens t = AppTokens.of(context);
    return Scaffold(
      backgroundColor: backgroundColor ?? t.bg,
      body: SafeArea(
        child: Column(
          children: <Widget>[
            _TopBar(showBack: showBack),
            ?topBanner,
            Expanded(
              child: SingleChildScrollView(
                padding: EdgeInsets.fromLTRB(
                  padBody ? AppTokens.gutter : 0,
                  AppTokens.s8,
                  padBody ? AppTokens.gutter : 0,
                  AppTokens.s24,
                ),
                child: body,
              ),
            ),
            if (bottom != null)
              Container(
                width: double.infinity,
                padding: const EdgeInsets.fromLTRB(
                  AppTokens.gutter,
                  AppTokens.s12,
                  AppTokens.gutter,
                  AppTokens.s20,
                ),
                decoration: BoxDecoration(
                  color: backgroundColor ?? t.bg,
                  border: Border(
                    top: BorderSide(color: t.border, width: t.borderWidth),
                  ),
                ),
                child: bottom,
              ),
          ],
        ),
      ),
    );
  }
}

class _TopBar extends StatelessWidget {
  const _TopBar({required this.showBack});

  final bool showBack;

  @override
  Widget build(BuildContext context) {
    final AppTokens t = AppTokens.of(context);
    final bool canPop = showBack && Navigator.of(context).canPop();
    return Padding(
      padding: const EdgeInsets.fromLTRB(
        AppTokens.s12,
        AppTokens.s8,
        AppTokens.gutter,
        0,
      ),
      child: Row(
        children: <Widget>[
          if (canPop)
            IconButton(
              onPressed: () => Navigator.of(context).maybePop(),
              icon: Icon(Icons.arrow_back_ios_new, size: 20, color: t.ink),
              tooltip: '뒤로',
              padding: const EdgeInsets.all(AppTokens.s12),
            )
          else
            const SizedBox(width: AppTokens.s8, height: 48),
          const Spacer(),
          const ModeToggle(),
        ],
      ),
    );
  }
}

/// 컬러 UI / 와이어프레임 전환 스위치. 최초 표시는 컬러 라이트 UI.
class ModeToggle extends StatelessWidget {
  const ModeToggle({super.key});

  @override
  Widget build(BuildContext context) {
    final AppTokens t = AppTokens.of(context);
    final ModeScope scope = ModeScope.of(context);

    Widget seg(String label, UiMode mode, IconData icon) {
      final bool on = scope.mode == mode;
      return Semantics(
        selected: on,
        button: true,
        child: InkWell(
          onTap: () => scope.onToggle(mode),
          borderRadius: BorderRadius.circular(AppTokens.rChip),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            decoration: BoxDecoration(
              color: on ? t.surface : Colors.transparent,
              borderRadius: BorderRadius.circular(AppTokens.rChip),
              border: Border.all(
                color: on ? t.borderStrong : Colors.transparent,
                width: t.borderWidth,
              ),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                Icon(icon, size: 14, color: on ? t.ink : t.inkMuted),
                const SizedBox(width: 5),
                Text(
                  label,
                  style: AppType.chip.copyWith(color: on ? t.ink : t.inkMuted),
                ),
              ],
            ),
          ),
        ),
      );
    }

    return Container(
      padding: const EdgeInsets.all(3),
      decoration: BoxDecoration(
        color: t.surfaceAlt,
        borderRadius: BorderRadius.circular(AppTokens.rChip),
        border: Border.all(color: t.border, width: t.borderWidth),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          seg('컬러', UiMode.color, Icons.palette_outlined),
          seg('와이어', UiMode.wire, Icons.grid_4x4),
        ],
      ),
    );
  }
}
