import 'dart:async';

import 'package:flutter/material.dart';

import 'tokens.dart';

/// 둥근 카드. 컬러 모드는 부드러운 그림자, 와이어프레임은 선만 사용한다.
class AppCard extends StatelessWidget {
  const AppCard({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(AppTokens.s20),
    this.selected = false,
    this.onTap,
    this.color,
  });

  final Widget child;
  final EdgeInsets padding;
  final bool selected;
  final VoidCallback? onTap;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final t = AppTokens.of(context);
    final decorated = AnimatedContainer(
      duration: const Duration(milliseconds: 160),
      padding: padding,
      decoration: BoxDecoration(
        color: color ?? (selected ? t.brandTint : t.surface),
        borderRadius: BorderRadius.circular(AppTokens.rCard),
        border: Border.all(
          color: selected ? t.brand : t.border,
          width: selected ? 2 : t.borderWidth,
        ),
        boxShadow: t.isWire
            ? null
            : <BoxShadow>[
                BoxShadow(
                  color: t.shadow,
                  blurRadius: 18,
                  offset: const Offset(0, 6),
                ),
              ],
      ),
      child: child,
    );

    if (onTap == null) return decorated;
    return Semantics(
      button: true,
      selected: selected,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(AppTokens.rCard),
        child: decorated,
      ),
    );
  }
}

/// 하단 고정 주요 버튼. 터치 영역을 넉넉히 확보한다.
class PrimaryButton extends StatelessWidget {
  const PrimaryButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.icon,
  });

  final String label;
  final VoidCallback? onPressed;
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    final t = AppTokens.of(context);
    return SizedBox(
      width: double.infinity,
      height: 58,
      child: Material(
        color: onPressed == null ? t.borderStrong : t.brand,
        borderRadius: BorderRadius.circular(AppTokens.rButton),
        child: InkWell(
          onTap: onPressed,
          borderRadius: BorderRadius.circular(AppTokens.rButton),
          child: Center(
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                if (icon != null) ...<Widget>[
                  Icon(icon, size: 20, color: t.onBrand),
                  const SizedBox(width: AppTokens.s8),
                ],
                Text(label, style: AppType.button.copyWith(color: t.onBrand)),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// 보조 버튼 (테두리형).
class GhostButton extends StatelessWidget {
  const GhostButton({super.key, required this.label, required this.onPressed});

  final String label;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    final t = AppTokens.of(context);
    return SizedBox(
      width: double.infinity,
      height: 54,
      child: Material(
        color: t.surface,
        borderRadius: BorderRadius.circular(AppTokens.rButton),
        child: InkWell(
          onTap: onPressed,
          borderRadius: BorderRadius.circular(AppTokens.rButton),
          child: Container(
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(AppTokens.rButton),
              border: Border.all(color: t.border, width: t.borderWidth),
            ),
            alignment: Alignment.center,
            child: Text(
              label,
              style: AppType.button.copyWith(fontSize: 16, color: t.inkSub),
            ),
          ),
        ),
      ),
    );
  }
}

/// 상태 배지. 색만으로 구분하지 않도록 아이콘(모양) + 텍스트를 함께 쓴다.
class StatusChip extends StatelessWidget {
  const StatusChip({
    super.key,
    required this.label,
    this.icon,
    this.emphasis = ChipEmphasis.soft,
  });

  final String label;
  final IconData? icon;
  final ChipEmphasis emphasis;

  @override
  Widget build(BuildContext context) {
    final t = AppTokens.of(context);
    final bool solid = emphasis == ChipEmphasis.solid;
    final bool outline = emphasis == ChipEmphasis.outline;

    final Color fg = solid
        ? t.onBrand
        : outline
            ? t.inkSub
            : t.inkOnTint;
    final Color bgColor = solid
        ? t.brand
        : outline
            ? t.surface
            : t.brandSoft;

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: bgColor,
        borderRadius: BorderRadius.circular(AppTokens.rChip),
        border: Border.all(
          color: solid ? bgColor : t.border,
          width: t.borderWidth,
        ),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          if (icon != null) ...<Widget>[
            Icon(icon, size: 13, color: fg),
            const SizedBox(width: 4),
          ],
          Text(label, style: AppType.chip.copyWith(color: fg)),
        ],
      ),
    );
  }
}

enum ChipEmphasis { solid, soft, outline }

/// 호선 번호 원형 배지.
class LineBadge extends StatelessWidget {
  const LineBadge({
    super.key,
    this.number = '2',
    this.size = 28,
    this.color,
  });

  final String number;
  final double size;

  /// 노선 선택 목록처럼 현재 테마와 다른 호선 색을 써야 할 때만 넘긴다.
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final t = AppTokens.of(context);
    // 와이어프레임에서는 호선 색을 쓰지 않는다.
    final Color fill = t.isWire ? t.brand : (color ?? t.brand);
    return Container(
      width: size,
      height: size,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: fill,
        shape: BoxShape.circle,
        border: Border.all(color: fill, width: t.borderWidth),
      ),
      child: Text(
        number,
        style: AppType.chip.copyWith(
          color: t.onBrand,
          fontSize: size * (number.length <= 1 ? 0.5 : 0.32),
          height: 1,
        ),
      ),
    );
  }
}

/// 선택 표시 — 색이 아니라 가운데 점의 유무(모양)로도 구분된다.
class RadioMark extends StatelessWidget {
  const RadioMark({super.key, required this.selected});

  final bool selected;

  @override
  Widget build(BuildContext context) {
    final t = AppTokens.of(context);
    return Container(
      width: 26,
      height: 26,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: t.surface,
        border: Border.all(
          color: selected ? t.brand : t.borderStrong,
          width: selected ? 3 : 2,
        ),
      ),
      child: selected
          ? Container(
              width: 11,
              height: 11,
              decoration: BoxDecoration(color: t.brand, shape: BoxShape.circle),
            )
          : null,
    );
  }
}

/// 체크 표시 — 켜짐/꺼짐을 네모 + 체크 모양으로 구분한다.
class CheckMark extends StatelessWidget {
  const CheckMark({super.key, required this.checked});

  final bool checked;

  @override
  Widget build(BuildContext context) {
    final t = AppTokens.of(context);
    return Container(
      width: 28,
      height: 28,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: checked ? t.brand : t.surface,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(
          color: checked ? t.brand : t.borderStrong,
          width: 2,
        ),
      ),
      child: checked ? Icon(Icons.check, size: 18, color: t.onBrand) : null,
    );
  }
}

/// 섹션 제목 + 우측 보조 텍스트.
class SectionLabel extends StatelessWidget {
  const SectionLabel({super.key, required this.text, this.trailing});

  final String text;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    final t = AppTokens.of(context);
    return Padding(
      padding: const EdgeInsets.only(bottom: AppTokens.s12),
      child: Row(
        children: <Widget>[
          Text(text, style: AppType.sectionLabel.copyWith(color: t.ink)),
          const Spacer(),
          ?trailing,
        ],
      ),
    );
  }
}

/// 열차 정보·시간을 즉시 다시 받아오는 새로고침 버튼.
class RefreshButton extends StatefulWidget {
  const RefreshButton({super.key, required this.onPressed, this.color, this.size = 20});

  /// 새로고침 동작. 끝날 때까지(혹은 최소 회전 시간 동안) 아이콘이 돈다.
  final Future<void> Function() onPressed;
  final Color? color;
  final double size;

  @override
  State<RefreshButton> createState() => _RefreshButtonState();
}

class _RefreshButtonState extends State<RefreshButton>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 700),
  );
  bool _busy = false;
  DateTime _lastRefreshedAt = DateTime.now();
  bool _justRefreshed = false;
  Timer? _justRefreshedTimer;

  Future<void> _handleTap() async {
    if (_busy) return;
    setState(() => _busy = true);
    _controller.repeat();
    try {
      await widget.onPressed();
    } finally {
      if (mounted) {
        await _controller.animateTo(1, curve: Curves.easeOut);
        _controller
          ..stop()
          ..value = 0;
        setState(() {
          _busy = false;
          _lastRefreshedAt = DateTime.now();
          _justRefreshed = true;
        });
        _justRefreshedTimer?.cancel();
        _justRefreshedTimer = Timer(const Duration(seconds: 2), () {
          if (mounted) setState(() => _justRefreshed = false);
        });
      }
    }
  }

  String get _statusLabel {
    if (_justRefreshed) return '새로고침 됨';
    final DateTime t = _lastRefreshedAt;
    final String ampm = t.hour < 12 ? '오전' : '오후';
    final int h12 = t.hour % 12 == 0 ? 12 : t.hour % 12;
    return '$ampm ${h12.toString().padLeft(2, '0')}:'
        '${t.minute.toString().padLeft(2, '0')} 기준';
  }

  @override
  void dispose() {
    _controller.dispose();
    _justRefreshedTimer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final t = AppTokens.of(context);
    final Color labelColor = (widget.color ?? t.inkSub).withValues(alpha: 0.7);
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.end,
      children: <Widget>[
        Text(
          _statusLabel,
          style: AppType.caption.copyWith(color: labelColor, fontSize: 11),
        ),
        Semantics(
          button: true,
          label: '새로고침',
          child: InkWell(
            onTap: _busy ? null : _handleTap,
            borderRadius: BorderRadius.circular(AppTokens.rField),
            child: Padding(
              padding: const EdgeInsets.all(AppTokens.s8),
              child: RotationTransition(
                turns: _controller,
                child: Icon(
                  Icons.refresh,
                  size: widget.size,
                  color: widget.color ?? t.inkSub,
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}

/// 시안용 안내 문구 — 예시 데이터임을 화면 안에서 분명히 한다.
class DemoNote extends StatelessWidget {
  const DemoNote({super.key, required this.text});

  final String text;

  @override
  Widget build(BuildContext context) {
    final t = AppTokens.of(context);
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Icon(Icons.info_outline, size: 14, color: t.inkMuted),
        const SizedBox(width: 6),
        Expanded(
          child: Text(
            text,
            style: AppType.caption.copyWith(color: t.inkMuted),
          ),
        ),
      ],
    );
  }
}

/// 역 이름 검색 입력창.
class SearchField extends StatelessWidget {
  const SearchField({
    super.key,
    required this.controller,
    required this.hint,
    required this.onChanged,
  });

  final TextEditingController controller;
  final String hint;
  final ValueChanged<String> onChanged;

  @override
  Widget build(BuildContext context) {
    final t = AppTokens.of(context);
    return Container(
      height: AppTokens.tapMin,
      padding: const EdgeInsets.symmetric(horizontal: AppTokens.s16),
      decoration: BoxDecoration(
        color: t.surface,
        borderRadius: BorderRadius.circular(AppTokens.rField),
        border: Border.all(color: t.border, width: t.borderWidth),
      ),
      child: Row(
        children: <Widget>[
          Icon(Icons.search, size: 20, color: t.inkMuted),
          const SizedBox(width: AppTokens.s8),
          Expanded(
            child: TextField(
              controller: controller,
              onChanged: onChanged,
              style: AppType.bodyStrong.copyWith(color: t.ink),
              cursorColor: t.brand,
              decoration: InputDecoration(
                isDense: true,
                border: InputBorder.none,
                hintText: hint,
                hintStyle: AppType.body.copyWith(color: t.inkMuted),
              ),
            ),
          ),
          ValueListenableBuilder<TextEditingValue>(
            valueListenable: controller,
            builder: (BuildContext context, TextEditingValue value, _) {
              if (value.text.isEmpty) return const SizedBox.shrink();
              return IconButton(
                onPressed: () {
                  controller.clear();
                  onChanged('');
                },
                icon: Icon(Icons.cancel, size: 18, color: t.inkMuted),
                tooltip: '지우기',
              );
            },
          ),
        ],
      ),
    );
  }
}

/// 입력창처럼 보이는 데모용 필드 (실제 입력은 받지 않는다).
class FauxField extends StatelessWidget {
  const FauxField({
    super.key,
    required this.text,
    this.placeholder = false,
    this.leadingIcon,
    this.trailingIcon,
    this.onTap,
  });

  final String text;
  final bool placeholder;
  final IconData? leadingIcon;
  final IconData? trailingIcon;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final t = AppTokens.of(context);
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(AppTokens.rField),
      child: Container(
        height: AppTokens.tapMin,
        padding: const EdgeInsets.symmetric(horizontal: AppTokens.s16),
        decoration: BoxDecoration(
          color: t.surface,
          borderRadius: BorderRadius.circular(AppTokens.rField),
          border: Border.all(color: t.border, width: t.borderWidth),
        ),
        child: Row(
          children: <Widget>[
            if (leadingIcon != null) ...<Widget>[
              Icon(leadingIcon, size: 20, color: t.inkMuted),
              const SizedBox(width: AppTokens.s8),
            ],
            Expanded(
              child: Text(
                text,
                style: AppType.body.copyWith(
                  color: placeholder ? t.inkMuted : t.ink,
                  fontWeight: placeholder ? FontWeight.w500 : FontWeight.w700,
                ),
              ),
            ),
            if (trailingIcon != null)
              Icon(trailingIcon, size: 20, color: t.inkMuted),
          ],
        ),
      ),
    );
  }
}
