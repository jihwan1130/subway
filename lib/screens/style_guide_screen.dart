import 'package:flutter/material.dart';

import '../app/app_shell.dart';
import '../data/seoul_subway.dart';
import '../design/components.dart';
import '../design/tokens.dart';

/// 참고 화면 — 재사용할 색상 · 글자 · 간격 스타일.
/// 제품 흐름에는 포함되지 않는 디자인 산출물 페이지다.
class StyleGuideScreen extends StatelessWidget {
  const StyleGuideScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final AppTokens t = AppTokens.of(context);

    return AppScaffold(
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Text('스타일 가이드', style: AppType.display.copyWith(color: t.ink)),
          const SizedBox(height: AppTokens.s8),
          Text(
            '모든 화면이 같은 토큰을 씁니다. 코드에서는 AppTokens / AppType 으로 불러 쓰세요.',
            style: AppType.body.copyWith(color: t.inkSub),
          ),
          const SizedBox(height: AppTokens.s24),

          const SectionLabel(text: '호선 색'),
          AppCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(
                  '선택한 호선의 공식 색에서 아래 팔레트 전체가 만들어집니다.\n'
                  '버튼처럼 흰 글씨가 올라가는 색은 대비 4.5:1 이 되도록 자동으로 어둡게 조정합니다.',
                  style: AppType.caption.copyWith(color: t.inkSub),
                ),
                const SizedBox(height: AppTokens.s16),
                Wrap(
                  spacing: AppTokens.s12,
                  runSpacing: AppTokens.s12,
                  children: <Widget>[
                    for (final SubwayLine line in SeoulSubway.all)
                      Column(
                        children: <Widget>[
                          LineBadge(
                            number: line.badge,
                            size: 34,
                            color: line.color,
                          ),
                          const SizedBox(height: 4),
                          Text(
                            '#${(line.color.toARGB32() & 0xFFFFFF).toRadixString(16).padLeft(6, '0').toUpperCase()}',
                            style: AppType.caption.copyWith(
                              color: t.inkMuted,
                              fontSize: 10,
                            ),
                          ),
                        ],
                      ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: AppTokens.s24),

          const SectionLabel(text: '색상 (현재 호선 기준)'),
          AppCard(
            child: Column(
              children: <Widget>[
                _Swatch(name: 'brand', hint: '주요 버튼 · 강조', color: t.brand),
                _Swatch(
                  name: 'brandStrong',
                  hint: '아이콘 · 링크',
                  color: t.brandStrong,
                ),
                _Swatch(
                  name: 'brandDeep',
                  hint: '알림 화면 바탕',
                  color: t.brandDeep,
                ),
                _Swatch(name: 'brandSoft', hint: '배지 바탕', color: t.brandSoft),
                _Swatch(name: 'bg', hint: '화면 배경', color: t.bg),
                _Swatch(name: 'surface', hint: '카드 면', color: t.surface),
                _Swatch(name: 'border', hint: '카드 · 입력창 테두리', color: t.border),
                _Swatch(name: 'ink', hint: '제목 · 역 이름', color: t.ink),
                _Swatch(name: 'inkSub', hint: '본문 보조', color: t.inkSub),
                _Swatch(name: 'inkMuted', hint: '안내 문구', color: t.inkMuted),
              ],
            ),
          ),
          const SizedBox(height: AppTokens.s24),

          const SectionLabel(text: '글자'),
          AppCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                _TypeRow(
                  name: 'hero · 34 / 800',
                  style: AppType.hero,
                  sample: '5분 · 2정거장',
                ),
                _TypeRow(
                  name: 'display · 30 / 800',
                  style: AppType.display,
                  sample: '내릴까요?',
                ),
                _TypeRow(
                  name: 'stationLg · 26 / 800',
                  style: AppType.stationLg,
                  sample: '사당',
                ),
                _TypeRow(
                  name: 'stationMd · 20 / 700',
                  style: AppType.stationMd,
                  sample: '서초',
                ),
                _TypeRow(
                  name: 'button · 17 / 800',
                  style: AppType.button,
                  sample: '알림 켜기',
                ),
                _TypeRow(
                  name: 'body · 16 / 500',
                  style: AppType.body,
                  sample: '내가 탄 열차부터 찾아볼게요.',
                ),
                _TypeRow(
                  name: 'sectionLabel · 15 / 700',
                  style: AppType.sectionLabel,
                  sample: '이용 노선',
                ),
                _TypeRow(
                  name: 'caption · 13.5 / 500',
                  style: AppType.caption,
                  sample: '5초 전 갱신 · 열차 A',
                ),
                _TypeRow(
                  name: 'chip · 13 / 700',
                  style: AppType.chip,
                  sample: '알림 켜짐',
                ),
              ],
            ),
          ),
          const SizedBox(height: AppTokens.s12),
          Text(
            '글꼴: Pretendard → Noto Sans KR → Apple SD Gothic Neo → Malgun Gothic 순으로 대체.',
            style: AppType.caption.copyWith(color: t.inkMuted),
          ),
          const SizedBox(height: AppTokens.s24),

          const SectionLabel(text: '간격 · 모서리'),
          AppCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: const <Widget>[
                _SpaceBar(label: 's8', value: AppTokens.s8),
                _SpaceBar(label: 's12', value: AppTokens.s12),
                _SpaceBar(label: 's16', value: AppTokens.s16),
                _SpaceBar(label: 's20 · 화면 좌우 여백', value: AppTokens.s20),
                _SpaceBar(label: 's24', value: AppTokens.s24),
                _SpaceBar(label: 's32', value: AppTokens.s32),
                SizedBox(height: AppTokens.s16),
                _RadiusRow(label: '카드', radius: AppTokens.rCard),
                _RadiusRow(label: '입력창 · 버튼', radius: AppTokens.rButton),
                _RadiusRow(label: '배지', radius: 22),
              ],
            ),
          ),
          const SizedBox(height: AppTokens.s24),

          const SectionLabel(text: '상태 배지'),
          AppCard(
            child: Wrap(
              spacing: AppTokens.s8,
              runSpacing: AppTokens.s8,
              children: const <Widget>[
                StatusChip(label: '현재', icon: Icons.my_location),
                StatusChip(
                  label: '하차',
                  icon: Icons.logout,
                  emphasis: ChipEmphasis.solid,
                ),
                StatusChip(label: '알림 켜짐', icon: Icons.notifications_active),
                StatusChip(
                  label: '알림 꺼짐',
                  icon: Icons.notifications_off_outlined,
                  emphasis: ChipEmphasis.outline,
                ),
                StatusChip(
                  label: '하차 완료',
                  icon: Icons.check_circle,
                  emphasis: ChipEmphasis.solid,
                ),
              ],
            ),
          ),
          const SizedBox(height: AppTokens.s12),
          const DemoNote(
            text: '상태는 초록색만으로 구분하지 않습니다. 배지마다 아이콘 모양과 한국어 텍스트를 함께 붙입니다.',
          ),
          const SizedBox(height: AppTokens.s24),

          const SectionLabel(text: '버튼'),
          AppCard(
            child: Column(
              children: <Widget>[
                PrimaryButton(label: '주요 버튼 (높이 58)', onPressed: () {}),
                const SizedBox(height: AppTokens.s12),
                GhostButton(label: '보조 버튼 (높이 54)', onPressed: () {}),
                const SizedBox(height: AppTokens.s12),
                const PrimaryButton(label: '비활성 상태', onPressed: null),
              ],
            ),
          ),
          const SizedBox(height: AppTokens.s24),
        ],
      ),
      bottom: GhostButton(
        label: '닫기',
        onPressed: () => Navigator.of(context).maybePop(),
      ),
    );
  }
}

class _Swatch extends StatelessWidget {
  const _Swatch({required this.name, required this.hint, required this.color});

  final String name;
  final String hint;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final AppTokens t = AppTokens.of(context);
    final String hex =
        '#${(color.toARGB32() & 0xFFFFFF).toRadixString(16).padLeft(6, '0').toUpperCase()}';
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        children: <Widget>[
          Container(
            width: 44,
            height: 44,
            decoration: BoxDecoration(
              color: color,
              borderRadius: BorderRadius.circular(13),
              border: Border.all(color: t.border, width: t.borderWidth),
            ),
          ),
          const SizedBox(width: AppTokens.s12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(
                  name,
                  style: AppType.bodyStrong.copyWith(
                    color: t.ink,
                    fontSize: 15,
                  ),
                ),
                Text(hint, style: AppType.caption.copyWith(color: t.inkSub)),
              ],
            ),
          ),
          Text(hex, style: AppType.caption.copyWith(color: t.inkMuted)),
        ],
      ),
    );
  }
}

class _TypeRow extends StatelessWidget {
  const _TypeRow({
    required this.name,
    required this.style,
    required this.sample,
  });

  final String name;
  final TextStyle style;
  final String sample;

  @override
  Widget build(BuildContext context) {
    final AppTokens t = AppTokens.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: AppTokens.s8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text(name, style: AppType.caption.copyWith(color: t.inkMuted)),
          const SizedBox(height: 2),
          Text(sample, style: style.copyWith(color: t.ink)),
        ],
      ),
    );
  }
}

class _SpaceBar extends StatelessWidget {
  const _SpaceBar({required this.label, required this.value});

  final String label;
  final double value;

  @override
  Widget build(BuildContext context) {
    final AppTokens t = AppTokens.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 5),
      child: Row(
        children: <Widget>[
          SizedBox(
            width: 150,
            child: Text(
              label,
              style: AppType.caption.copyWith(color: t.inkSub, fontSize: 14),
            ),
          ),
          Container(height: 12, width: value, color: t.brand),
          const SizedBox(width: AppTokens.s8),
          Text(
            '${value.toInt()}',
            style: AppType.caption.copyWith(color: t.inkMuted),
          ),
        ],
      ),
    );
  }
}

class _RadiusRow extends StatelessWidget {
  const _RadiusRow({required this.label, required this.radius});

  final String label;
  final double radius;

  @override
  Widget build(BuildContext context) {
    final AppTokens t = AppTokens.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 5),
      child: Row(
        children: <Widget>[
          Container(
            width: 56,
            height: 40,
            decoration: BoxDecoration(
              color: t.brandSoft,
              borderRadius: BorderRadius.circular(radius),
              border: Border.all(color: t.borderStrong, width: t.borderWidth),
            ),
          ),
          const SizedBox(width: AppTokens.s12),
          Text(
            '$label · ${radius.toInt()}px',
            style: AppType.caption.copyWith(color: t.inkSub, fontSize: 14),
          ),
        ],
      ),
    );
  }
}
