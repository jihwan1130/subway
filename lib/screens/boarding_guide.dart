import 'package:flutter/material.dart';

import '../data/app_preferences.dart';
import '../data/exit_guide.dart';
import '../design/car_interior.dart';
import '../design/consumer_ui.dart';
import '../design/tokens.dart';

/// 공식 빠른하차 + 내가 저장한 위치.
/// [transfers] 를 주면 (갈아타는 역) 출구 대신 환승통로와 가까운 곳을 쓴다.
List<QuickExit> exitsFor(
  ExitGuide guide,
  AppPreferences preferences, {
  List<QuickExit>? transfers,
}) {
  final saved = preferences.savedExit(guide.key);
  return <QuickExit>[
    if (saved != null) QuickExit(saved, '내가 저장', mine: true),
    ...transfers ?? guide.officialExits,
  ];
}

/// 보여줄 칸-문 (최대 4곳). 직접 저장한 곳이 있으면 그것만.
List<CarDoor> quickDoors(List<QuickExit> exits) {
  final mine = exits.where((e) => e.mine);
  return <CarDoor>{for (final exit in mine.isEmpty ? exits : mine) exit.at}
      .take(4)
      .toList();
}

class ExitSummary extends StatelessWidget {
  const ExitSummary({
    super.key,
    required this.guide,
    required this.exits,
    required this.side,
    required this.onTap,
    this.transfer = false,
    this.flat = false,
  });

  final ExitGuide guide;
  final List<QuickExit> exits;

  /// 확정된 문 방향 (승강장을 직접 고른 경우 포함)
  final DoorSide? side;
  final VoidCallback onTap;

  /// 갈아타려고 내리는 역이면 '빠른환승' 이라고 쓴다.
  final bool transfer;

  /// 다른 카드 안에 한 줄로 넣을 때. 자기 테두리를 그리지 않는다.
  final bool flat;

  IconData get _icon => switch (side) {
    DoorSide.left => Icons.west,
    DoorSide.right => Icons.east,
    null => Icons.help_outline,
  };

  @override
  Widget build(BuildContext context) {
    final t = AppTokens.of(context);
    final word = transfer ? '빠른환승' : '빠른하차';
    final title = side != null
        ? '${side!.label} 문으로 내려요'
        : guide.varies
        ? '승강장마다 문이 달라요'
        : '문 방향 정보가 없어요';
    final doors = quickDoors(exits);
    final detail = doors.isEmpty ? '내리는 쪽 보기' : '$word ${doors.join(' · ')}';
    if (flat) {
      return InkWell(
        key: const Key('exit-summary'),
        onTap: onTap,
        borderRadius: BorderRadius.circular(AppTokens.rField),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: AppTokens.s8),
          child: Row(
            children: <Widget>[
              Icon(_icon, color: t.brand, size: 20),
              const SizedBox(width: 6),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(
                      title,
                      style: AppType.captionStrong.copyWith(color: t.ink),
                    ),
                    Text(
                      detail,
                      style: AppType.captionStrong.copyWith(
                        color: t.brandStrong,
                      ),
                    ),
                  ],
                ),
              ),
              Icon(Icons.chevron_right, color: t.inkSub, size: 20),
            ],
          ),
        ),
      );
    }
    return SoftPanel(
      key: const Key('exit-summary'),
      padding: 0,
      child: AppRow(
        leading: Icon(_icon, color: t.brand, size: 26),
        title: title,
        subtitle: detail,
        trailing: Icon(Icons.chevron_right, color: t.inkSub, size: 22),
        onTap: onTap,
      ),
    );
  }
}

/// 열차 한 칸을 위에서 보여주며 어느 쪽 문으로 내리는지 알려준다.
class BoardingGuideScreen extends StatefulWidget {
  const BoardingGuideScreen({
    super.key,
    required this.guide,
    required this.preferences,
    required this.boarding,
    required this.platform,
    required this.onPlatform,
    this.transfers,
  });

  final ExitGuide guide;
  final AppPreferences preferences;
  final String boarding;
  final PlatformDoor? platform;
  final ValueChanged<PlatformDoor?> onPlatform;

  /// 갈아타는 역이면 환승통로와 가까운 문들
  final List<QuickExit>? transfers;

  @override
  State<BoardingGuideScreen> createState() => _BoardingGuideScreenState();
}

class _BoardingGuideScreenState extends State<BoardingGuideScreen> {
  late PlatformDoor? _platform = widget.platform;

  ExitGuide get _guide => widget.guide;

  /// '서울역' 처럼 이미 '역' 이 붙은 이름은 그대로 둔다.
  String get _station =>
      _guide.station.endsWith('역') ? _guide.station : '${_guide.station}역';
  DoorSide? get _side => _guide.side ?? _platform?.side;

  void _pickPlatform(PlatformDoor door) {
    setState(() => _platform = _platform == door ? null : door);
    widget.onPlatform(_platform);
  }

  @override
  Widget build(BuildContext context) {
    final t = AppTokens.of(context);
    final next = _guide.nextStation;
    final heading = next == null ? '${_guide.station} 종착' : '$next 방면';
    return Scaffold(
      backgroundColor: t.bg,
      body: SafeArea(
        child: ListenableBuilder(
          listenable: widget.preferences,
          builder: (context, _) {
            final exits = exitsFor(
              _guide,
              widget.preferences,
              transfers: widget.transfers,
            );
            final saved = widget.preferences.savedExit(_guide.key);
            final doors = quickDoors(exits);
            return LayoutBuilder(
              builder: (context, box) => Column(
                children: <Widget>[
                  Align(
                    alignment: Alignment.centerLeft,
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(12, 10, 0, 0),
                      child: IconButton(
                        onPressed: () => Navigator.pop(context),
                        tooltip: '뒤로',
                        icon: const Icon(Icons.arrow_back_ios_new, size: 19),
                        color: t.ink,
                      ),
                    ),
                  ),
                  Expanded(
                    child: ListView(
                      padding: const EdgeInsets.fromLTRB(
                        AppTokens.gutter,
                        AppTokens.s8,
                        AppTokens.gutter,
                        AppTokens.s24,
                      ),
                      children: <Widget>[
                        ConsumerTitle(
                          _side != null
                              ? '$_station에서\n${_side!.label} 문으로 내려요'
                              : _guide.varies
                              ? '$_station은\n승강장마다 문이 달라요'
                              : '$_station은\n문 방향을 아직 몰라요',
                          subtitle:
                              '${widget.boarding} → ${_guide.station} · 열차 앞을 보고 섰을 때',
                        ),
                        if (_guide.varies) ...<Widget>[
                          const SizedBox(height: AppTokens.s16),
                          Text(
                            '스크린도어나 안내방송의 승강장 번호를 골라주세요',
                            style: AppType.caption.copyWith(color: t.inkSub),
                          ),
                          const SizedBox(height: AppTokens.s8),
                          Wrap(
                            spacing: AppTokens.s8,
                            runSpacing: AppTokens.s8,
                            children: <Widget>[
                              for (final door in _guide.doors)
                                ChoiceChip(
                                  label: Text(
                                    '${door.label} · ${door.side.label}',
                                  ),
                                  selected: _platform == door,
                                  onSelected: (_) => _pickPlatform(door),
                                ),
                            ],
                          ),
                        ],
                        if (doors.isNotEmpty) ...<Widget>[
                          const SizedBox(height: AppTokens.s16),
                          MintNote(
                            '${widget.transfers == null ? '빠른하차' : '빠른환승'} '
                            '${doors.join(' · ')}',
                            icon: Icons.directions_walk,
                          ),
                        ],
                        const SizedBox(height: AppTokens.s20),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: <Widget>[
                            Icon(
                              Icons.keyboard_double_arrow_up,
                              color: t.brand,
                              size: 24,
                            ),
                            const SizedBox(width: AppTokens.s4),
                            Flexible(
                              child: Text(
                                heading,
                                style: AppType.bodyStrong.copyWith(
                                  color: t.ink,
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: AppTokens.s8),
                        CarInterior(
                          side: _side,
                          // 보통 화면에서는 스크롤 없이 한 칸이 다 보이게.
                          height: (box.maxHeight - 418).clamp(320.0, 520.0),
                        ),
                        if (saved != null)
                          TextButton(
                            onPressed: () =>
                                widget.preferences.saveExit(_guide.key, null),
                            child: Text(
                              '내가 저장한 $saved 지우기',
                              style: AppType.caption.copyWith(color: t.inkSub),
                            ),
                          ),
                      ],
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(
                      AppTokens.gutter,
                      AppTokens.s12,
                      AppTokens.gutter,
                      AppTokens.s20,
                    ),
                    child: ConsumerButton(
                      label: '확인했어요',
                      onPressed: () => Navigator.pop(context),
                    ),
                  ),
                ],
              ),
            );
          },
        ),
      ),
    );
  }
}
