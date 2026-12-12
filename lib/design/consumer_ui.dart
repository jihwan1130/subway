import 'dart:async';

import 'package:flutter/material.dart';

import '../data/app_preferences.dart';
import '../data/seoul_subway.dart';
import 'tokens.dart';

class AppWordmark extends StatelessWidget {
  const AppWordmark({super.key});

  @override
  Widget build(BuildContext context) => Semantics(
    label: '도착했어',
    child: SizedBox(
      width: 116,
      height: 42,
      child: Stack(
        children: <Widget>[
          Text(
            '도착했어',
            style: AppType.title.copyWith(
              fontSize: 23,
              height: 1.2,
              letterSpacing: -1,
              color: AppTokens.of(context).ink,
            ),
          ),
          Positioned(
            left: 9,
            bottom: 5,
            child: Transform.rotate(
              angle: -0.04,
              child: Container(
                width: 77,
                height: 3,
                decoration: BoxDecoration(
                  color: AppTokens.of(context).brand,
                  borderRadius: BorderRadius.circular(4),
                ),
              ),
            ),
          ),
          Positioned(
            right: 5,
            top: 0,
            child: Transform.rotate(
              angle: 0.5,
              child: Container(
                width: 4,
                height: 10,
                color: AppTokens.of(context).brand,
              ),
            ),
          ),
        ],
      ),
    ),
  );
}

/// 흰 카드. 1px 테두리로 배경과 또렷하게 구분된다.
class SoftPanel extends StatelessWidget {
  const SoftPanel({
    super.key,
    required this.child,
    this.padding = AppTokens.s20,
    this.selected = false,
    this.tint,
  });

  final Widget child;
  final double padding;

  /// 선택된 카드는 강조색 테두리로만 표시한다 (배경은 그대로).
  final bool selected;

  /// 이 색을 옅게 깐 바탕 (예: 최근 경로 = 그 경로의 호선 색). 테두리는 그대로.
  final Color? tint;

  @override
  Widget build(BuildContext context) {
    final t = AppTokens.of(context);
    // 배경은 선택 여부와 무관 (원래 칠해진 카드만 칠해짐). 선택은 테두리로만 표시한다.
    final fill = tint == null
        ? t.surface
        : Color.alphaBlend(
            tint!.withValues(alpha: t.isDark ? 0.18 : 0.10),
            t.surface,
          );
    return Container(
      key: const Key('soft-panel-box'),
      width: double.infinity,
      decoration: BoxDecoration(
        color: fill,
        borderRadius: BorderRadius.circular(AppTokens.rCard),
        border: Border.all(
          color: selected ? t.brand : t.border,
          width: selected ? 1.6 : t.borderWidth,
        ),
      ),
      child: Padding(padding: EdgeInsets.all(padding), child: child),
    );
  }
}

/// 초록 바탕 카드 — 지금 가장 중요한 한 가지를 보여줄 때 쓴다.
class BrandPanel extends StatelessWidget {
  const BrandPanel({
    super.key,
    required this.child,
    this.padding = AppTokens.s20,
  });

  final Widget child;
  final double padding;

  @override
  Widget build(BuildContext context) {
    final t = AppTokens.of(context);
    return Container(
      width: double.infinity,
      decoration: BoxDecoration(
        color: t.brand,
        borderRadius: BorderRadius.circular(AppTokens.rCard),
      ),
      child: Padding(padding: EdgeInsets.all(padding), child: child),
    );
  }
}

class ConsumerTitle extends StatelessWidget {
  const ConsumerTitle(
    this.title, {
    super.key,
    this.subtitle,
    this.singleLine = false,
    this.fontSize,
  });
  final String title;
  final String? subtitle;

  /// 좁은 화면에서도 줄을 바꾸지 않고, 넘치면 글자를 줄여 한 줄로 맞춘다.
  final bool singleLine;

  /// 기본 제목 크기(34)와 다르게 쓸 때만 준다.
  final double? fontSize;

  @override
  Widget build(BuildContext context) {
    final t = AppTokens.of(context);
    final text = Text(
      title,
      style: AppType.display.copyWith(color: t.ink, fontSize: fontSize),
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        if (singleLine)
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: text,
          )
        else
          text,
        if (subtitle != null) ...<Widget>[
          const SizedBox(height: AppTokens.s8),
          Text(subtitle!, style: AppType.body.copyWith(color: t.inkSub)),
        ],
      ],
    );
  }
}

/// 카드 위에 붙는 작은 구분 제목.
class SectionLabel extends StatelessWidget {
  const SectionLabel(this.text, {super.key, this.trailing, this.description});
  final String text;

  /// 제목 바로 아래 한 줄 설명. 좁은 화면에서는 글자를 줄여 한 줄로 맞춘다.
  final String? description;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    final t = AppTokens.of(context);
    return Padding(
      padding: const EdgeInsets.only(bottom: AppTokens.s8, left: 2, right: 2),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            children: <Widget>[
              Text(text, style: AppType.sectionLabel.copyWith(color: t.ink)),
              const SizedBox(width: AppTokens.s8),
              // 좁거나 글자를 키운 화면에서는 줄을 넘기지 않고 줄여서 맞춘다.
              Expanded(
                child: Align(
                  alignment: Alignment.centerRight,
                  child: trailing == null
                      ? null
                      : FittedBox(fit: BoxFit.scaleDown, child: trailing),
                ),
              ),
            ],
          ),
          if (description != null) ...<Widget>[
            const SizedBox(height: 2),
            FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.centerLeft,
              child: Text(
                description!,
                style: AppType.caption.copyWith(color: t.inkSub),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class ConsumerButton extends StatelessWidget {
  const ConsumerButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.busy = false,
  });
  final String label;
  final VoidCallback? onPressed;
  final bool busy;

  @override
  Widget build(BuildContext context) {
    final t = AppTokens.of(context);
    return SizedBox(
      width: double.infinity,
      height: AppTokens.buttonHeight,
      child: FilledButton(
        onPressed: busy ? null : onPressed,
        style: FilledButton.styleFrom(
          backgroundColor: t.brand,
          foregroundColor: t.onBrand,
          // 로딩은 '꺼진 버튼'이 아니라서 초록 바탕을 유지한다.
          // 그래야 흰 스피너가 묻히지 않는다.
          disabledBackgroundColor: busy ? t.brand : t.surfaceAlt,
          disabledForegroundColor: busy ? t.onBrand : t.inkMuted,
          elevation: 0,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(AppTokens.rButton),
          ),
          textStyle: AppType.button,
        ),
        child: busy
            ? SizedBox(
                width: 22,
                height: 22,
                child: CircularProgressIndicator(
                  strokeWidth: 2.4,
                  color: t.onBrand,
                ),
              )
            : Text(label),
      ),
    );
  }
}

/// 빨간 글자색. 카드 바탕에서 또렷하게 읽히도록 다크에서는 밝게 쓴다.
Color dangerTextColor(AppTokens t) =>
    t.isDark ? const Color(0xFFFF8A80) : const Color(0xFFD32F2F);

/// 주 버튼 아래에 놓는 보조 버튼. 테두리만 있는 흰 버튼.
class ConsumerSecondaryButton extends StatelessWidget {
  const ConsumerSecondaryButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.danger = false,
  });
  final String label;
  final VoidCallback? onPressed;

  /// 진행 중인 여정을 바꾸거나 끝내는 버튼은 글자를 빨간색으로.
  final bool danger;

  @override
  Widget build(BuildContext context) {
    final t = AppTokens.of(context);
    return SizedBox(
      width: double.infinity,
      height: AppTokens.buttonHeight,
      child: OutlinedButton(
        onPressed: onPressed,
        style: OutlinedButton.styleFrom(
          backgroundColor: t.surface,
          foregroundColor: danger ? dangerTextColor(t) : t.brandStrong,
          side: BorderSide(color: t.border, width: t.borderWidth),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(AppTokens.rButton),
          ),
          textStyle: AppType.button,
        ),
        child: Text(label),
      ),
    );
  }
}

/// 놓치면 안 되는 문제를 알리는 빨간 줄. 누르면 바로 해결한다.
class WarningBar extends StatelessWidget {
  const WarningBar({
    super.key,
    required this.text,
    required this.action,
    required this.onTap,
    this.icon = Icons.notifications_off,
  });

  final String text;
  final String action;
  final VoidCallback onTap;
  final IconData icon;

  @override
  Widget build(BuildContext context) {
    final t = AppTokens.of(context);
    final red = dangerTextColor(t);
    return Semantics(
      button: true,
      child: Material(
        color: Color.alphaBlend(red.withValues(alpha: 0.12), t.surface),
        borderRadius: BorderRadius.circular(AppTokens.rField),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(AppTokens.rField),
          child: Padding(
            padding: const EdgeInsets.symmetric(
              horizontal: AppTokens.s16,
              vertical: 12,
            ),
            child: Row(
              children: <Widget>[
                Icon(icon, color: red, size: 22),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    text,
                    style: AppType.captionStrong.copyWith(color: t.ink),
                  ),
                ),
                const SizedBox(width: AppTokens.s8),
                Text(action, style: AppType.bodyStrong.copyWith(color: red)),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// 새로고침 버튼. 누르면 화살표가 돌고, [onRefresh] 가 끝나면 그 바퀴를 마저 돈 뒤
/// 멈춘다. 금방 끝나도 한 바퀴는 돌아서 눌린 것이 보인다.
class RefreshButton extends StatefulWidget {
  const RefreshButton({
    super.key,
    required this.tooltip,
    required this.onRefresh,
    this.size = 20,
  });

  final String tooltip;
  final Future<void> Function() onRefresh;
  final double size;

  @override
  State<RefreshButton> createState() => _RefreshButtonState();
}

class _RefreshButtonState extends State<RefreshButton>
    with SingleTickerProviderStateMixin {
  late final AnimationController _turn = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 700),
  );
  bool _running = false;

  Future<void> _press() async {
    if (_running) return;
    _running = true;
    var waiting = true;
    unawaited(
      widget
          .onRefresh()
          .catchError((Object _) {})
          .whenComplete(() => waiting = false),
    );
    do {
      await _turn.forward(from: 0);
    } while (waiting && mounted);
    _running = false;
  }

  @override
  void dispose() {
    _turn.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => IconButton(
    tooltip: widget.tooltip,
    visualDensity: VisualDensity.compact,
    onPressed: _press,
    icon: RotationTransition(
      turns: _turn,
      child: Icon(
        Icons.refresh,
        size: widget.size,
        color: AppTokens.of(context).inkSub,
      ),
    ),
  );
}

/// 되돌리기 어려운 일을 하기 전에 묻는 창. '네' 를 눌렀을 때만 true.
Future<bool> showConfirmDialog(
  BuildContext context, {
  required String title,
  required String message,
  String no = '아니요',
  String yes = '네',

  /// 되돌리기 어려운 일이면 빨간 버튼, 권하는 일이면 강조색 버튼.
  bool danger = true,
}) async {
  final answer = await showDialog<bool>(
    context: context,
    builder: (context) {
      final t = AppTokens.of(context);
      Widget button(String label, Color fill, Color text, bool value) =>
          Expanded(
            child: SizedBox(
              height: 52,
              child: FilledButton(
                onPressed: () => Navigator.pop(context, value),
                style: FilledButton.styleFrom(
                  backgroundColor: fill,
                  foregroundColor: text,
                  elevation: 0,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(AppTokens.rButton),
                  ),
                  textStyle: AppType.button,
                ),
                child: Text(label),
              ),
            ),
          );
      return Dialog(
        backgroundColor: t.surface,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        insetPadding: const EdgeInsets.symmetric(horizontal: AppTokens.s32),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppTokens.rCard),
        ),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 360),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(
              AppTokens.s20,
              28,
              AppTokens.s20,
              AppTokens.s20,
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(
                    title,
                    style: AppType.stationLg.copyWith(color: t.ink),
                  ),
                ),
                const SizedBox(height: AppTokens.s8),
                Text(
                  message,
                  textAlign: TextAlign.center,
                  style: AppType.body.copyWith(color: t.inkSub),
                ),
                const SizedBox(height: AppTokens.s24),
                Row(
                  children: <Widget>[
                    button(no, t.surfaceAlt, t.ink, false),
                    const SizedBox(width: AppTokens.s8),
                    button(
                      yes,
                      danger ? dangerTextColor(AppTokens.light) : t.brand,
                      danger ? Colors.white : t.onBrand,
                      true,
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      );
    },
  );
  return answer ?? false;
}

class MintNote extends StatelessWidget {
  const MintNote(this.text, {super.key, this.icon = Icons.notifications_none});
  final String text;
  final IconData icon;

  @override
  Widget build(BuildContext context) {
    final t = AppTokens.of(context);
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(
        horizontal: AppTokens.s16,
        vertical: 14,
      ),
      decoration: BoxDecoration(
        color: t.brandSoft,
        borderRadius: BorderRadius.circular(AppTokens.rField),
      ),
      child: Row(
        children: <Widget>[
          Icon(icon, color: t.brandStrong, size: 20),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              text,
              style: AppType.caption.copyWith(color: t.inkOnTint),
            ),
          ),
        ],
      ),
    );
  }
}

class LineDot extends StatelessWidget {
  const LineDot(this.badge, this.color, {super.key, this.size = 30});
  final String badge;
  final Color color;
  final double size;

  @override
  Widget build(BuildContext context) => Container(
    width: size,
    height: size,
    alignment: Alignment.center,
    decoration: BoxDecoration(color: color, shape: BoxShape.circle),
    child: Text(
      badge,
      style: AppType.chip.copyWith(
        color: AppTokens.of(context).onBrand,
        fontSize: badge.length > 1 ? size * 0.38 : size * 0.5,
        height: 1,
      ),
    ),
  );
}

/// 환승역에 서는 호선들을 작은 원형 배지로 나란히 보여준다.
class LineDots extends StatelessWidget {
  const LineDots(this.lines, {super.key, this.size = 22});
  final List<SubwayLine> lines;
  final double size;

  @override
  Widget build(BuildContext context) => Semantics(
    label: lines.map((line) => line.apiLineName).join(', '),
    excludeSemantics: true,
    child: Row(
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        for (var i = 0; i < lines.length; i++) ...<Widget>[
          if (i > 0) const SizedBox(width: 4),
          LineDot(lines[i].badge, lines[i].color, size: size),
        ],
      ],
    ),
  );
}

class JourneyChip extends StatelessWidget {
  const JourneyChip(this.text, {super.key, this.solid = false});
  final String text;
  final bool solid;

  @override
  Widget build(BuildContext context) {
    final t = AppTokens.of(context);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      decoration: BoxDecoration(
        color: solid ? t.brand : t.brandSoft,
        borderRadius: BorderRadius.circular(AppTokens.rChip),
      ),
      child: Text(
        text,
        style: AppType.chip.copyWith(color: solid ? t.onBrand : t.inkOnTint),
      ),
    );
  }
}

/// 시안의 동그란 선택 표시.
class SelectDot extends StatelessWidget {
  const SelectDot({super.key, required this.selected, this.size = 24});
  final bool selected;
  final double size;

  @override
  Widget build(BuildContext context) {
    final t = AppTokens.of(context);
    return Container(
      width: size,
      height: size,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: selected ? t.brand : t.surface,
        border: Border.all(
          color: selected ? t.brand : t.borderStrong,
          width: 2,
        ),
      ),
      child: selected
          ? Container(
              width: size * 0.34,
              height: size * 0.34,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: t.onBrand,
              ),
            )
          : null,
    );
  }
}

/// 카드 안에서 쓰는 한 줄. ListTile 대신 직접 만든 Row 라서 여백을 시안과 맞출 수 있다.
class AppRow extends StatelessWidget {
  const AppRow({
    super.key,
    required this.title,
    this.label,
    this.subtitle,
    this.titleBadge,
    this.leading,
    this.trailing,
    this.onTap,
    this.titleStyle,
    this.mutedTitle = false,
    this.padding = const EdgeInsets.symmetric(
      horizontal: AppTokens.s16,
      vertical: 14,
    ),
  });

  /// 줄의 왼쪽 위에 붙는 작은 설명 (예: '호선', '현재 역')
  final String? label;
  final String title;
  final String? subtitle;

  /// 제목 바로 뒤에 붙는 작은 표시 (예: 환승 호선). 좁으면 제목과 함께 줄어든다.
  final Widget? titleBadge;
  final Widget? leading;
  final Widget? trailing;
  final VoidCallback? onTap;
  final TextStyle? titleStyle;

  /// 아직 고르지 않은 값처럼 제목을 흐리게.
  final bool mutedTitle;
  final EdgeInsets padding;

  @override
  Widget build(BuildContext context) {
    final t = AppTokens.of(context);
    final titleText = Text(
      title,
      style: (titleStyle ?? AppType.stationMd).copyWith(
        color: mutedTitle ? t.inkMuted : t.ink,
      ),
    );
    final Widget content = Padding(
      padding: padding,
      child: Row(
        children: <Widget>[
          if (leading != null) ...<Widget>[
            leading!,
            const SizedBox(width: AppTokens.s12),
          ],
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                if (label != null) ...<Widget>[
                  Text(
                    label!,
                    style: AppType.caption.copyWith(color: t.inkSub),
                  ),
                  const SizedBox(height: 3),
                ],
                if (titleBadge == null)
                  titleText
                else
                  FittedBox(
                    fit: BoxFit.scaleDown,
                    alignment: Alignment.centerLeft,
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: <Widget>[
                        titleText,
                        const SizedBox(width: AppTokens.s8),
                        titleBadge!,
                      ],
                    ),
                  ),
                if (subtitle != null) ...<Widget>[
                  const SizedBox(height: 3),
                  Text(
                    subtitle!,
                    style: AppType.caption.copyWith(color: t.inkSub),
                  ),
                ],
              ],
            ),
          ),
          if (trailing != null) ...<Widget>[
            const SizedBox(width: AppTokens.s12),
            trailing!,
          ],
        ],
      ),
    );

    if (onTap == null) return content;
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(AppTokens.rField),
        child: content,
      ),
    );
  }
}

/// SwitchListTile 대신 쓰는 켬/끔 줄.
class AppSwitchRow extends StatelessWidget {
  const AppSwitchRow({
    super.key,
    required this.title,
    required this.value,
    required this.onChanged,
    this.subtitle,
  });

  final String title;
  final String? subtitle;
  final bool value;
  final ValueChanged<bool>? onChanged;

  @override
  Widget build(BuildContext context) {
    final t = AppTokens.of(context);
    final bool enabled = onChanged != null;
    // 줄 전체가 눌리게 해서 ListTile 과 같은 터치 영역을 유지한다.
    return InkWell(
      onTap: enabled ? () => onChanged!(!value) : null,
      borderRadius: BorderRadius.circular(AppTokens.rField),
      child: Padding(
        padding: const EdgeInsets.symmetric(
          horizontal: AppTokens.s16,
          vertical: 6,
        ),
        child: Row(
          children: <Widget>[
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: <Widget>[
                  Text(
                    title,
                    style: AppType.bodyStrong.copyWith(
                      color: enabled ? t.ink : t.inkMuted,
                    ),
                  ),
                  if (subtitle != null) ...<Widget>[
                    const SizedBox(height: 2),
                    Text(
                      subtitle!,
                      style: AppType.caption.copyWith(color: t.inkSub),
                    ),
                  ],
                ],
              ),
            ),
            Switch.adaptive(
              // 줄 전체가 눌리므로 스위치 둘레의 빈자리는 필요 없다.
              materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
              value: value,
              onChanged: onChanged,
              activeThumbColor: t.onBrand,
              activeTrackColor: t.brand,
              inactiveThumbColor: t.surface,
              inactiveTrackColor: t.surfaceAlt,
              trackOutlineColor: WidgetStatePropertyAll<Color>(t.border),
            ),
          ],
        ),
      ),
    );
  }
}

/// 카드 안 줄 사이 구분선.
class RowDivider extends StatelessWidget {
  const RowDivider({super.key, this.indent = AppTokens.s16});
  final double indent;

  @override
  Widget build(BuildContext context) {
    final t = AppTokens.of(context);
    return Divider(
      height: 1,
      thickness: t.borderWidth,
      color: t.border,
      indent: indent,
      endIndent: indent,
    );
  }
}

/// 즐겨찾기 별 색: 노란색. 흰 바탕에서도 보이게 라이트는 조금 진한 앰버.
Color favoriteStarColor(AppTokens t) =>
    t.isDark ? const Color(0xFFFFC83D) : const Color(0xFFFFB300);

/// 자주 타는 역 ☆ 버튼.
class FavoriteStar extends StatelessWidget {
  const FavoriteStar({
    super.key,
    required this.on,
    required this.onPressed,
    this.tooltip,
  });
  final bool on;
  final VoidCallback onPressed;
  final String? tooltip;

  @override
  Widget build(BuildContext context) {
    final t = AppTokens.of(context);
    return IconButton(
      onPressed: onPressed,
      tooltip: tooltip ?? (on ? '자주 타는 역에서 빼기' : '자주 타는 역에 넣기'),
      visualDensity: VisualDensity.compact,
      icon: Icon(
        on ? Icons.star_rounded : Icons.star_outline_rounded,
        color: on ? favoriteStarColor(t) : t.inkMuted,
        size: 24,
      ),
    );
  }
}

/// '몇 정거장 전에 알려줄지' 고르는 1~5 칸 선택기.
class AlertStopsSelector extends StatelessWidget {
  const AlertStopsSelector({
    super.key,
    required this.value,
    required this.onChanged,
  });

  final int value;

  /// null 이면 비활성(알림 꺼짐).
  final ValueChanged<int>? onChanged;

  @override
  Widget build(BuildContext context) {
    final t = AppTokens.of(context);
    final enabled = onChanged != null;
    return Opacity(
      opacity: enabled ? 1 : 0.45,
      child: Container(
        padding: const EdgeInsets.all(4),
        decoration: BoxDecoration(
          color: t.surfaceAlt,
          borderRadius: BorderRadius.circular(AppTokens.rField),
          border: Border.all(color: t.border, width: t.borderWidth),
        ),
        child: Row(
          children: <Widget>[
            for (
              var n = AppPreferences.minAlertStops;
              n <= AppPreferences.maxAlertStops;
              n++
            )
              Expanded(
                child: Semantics(
                  button: true,
                  selected: n == value,
                  label: '$n정거장 전',
                  child: InkWell(
                    key: ValueKey('alert-stops-$n'),
                    onTap: enabled ? () => onChanged!(n) : null,
                    borderRadius: BorderRadius.circular(12),
                    child: AnimatedContainer(
                      duration: const Duration(milliseconds: 160),
                      height: 44,
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        color: n == value ? t.brand : Colors.transparent,
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: <Widget>[
                          Text(
                            '$n',
                            style: AppType.bodyStrong.copyWith(
                              fontSize: 17,
                              height: 1.1,
                              color: n == value ? t.onBrand : t.ink,
                            ),
                          ),
                          Text(
                            '정거장 전',
                            style: AppType.chip.copyWith(
                              fontSize: 10,
                              height: 1.2,
                              color: n == value ? t.onBrandSub : t.inkSub,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
