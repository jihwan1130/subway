import 'package:flutter/material.dart';

import '../app/app_shell.dart';
import '../data/demo_trip.dart';
import '../design/components.dart';
import '../design/live_panels.dart';
import '../design/tokens.dart';
import 'routes.dart';

/// 화면 3 — 하차역 선택.
/// "내릴까요?" 진행 방향으로 갈 수 있는 역 중에서 고르고 알림 시점을 정한다.
class DestinationScreen extends StatefulWidget {
  const DestinationScreen({super.key});

  @override
  State<DestinationScreen> createState() => _DestinationScreenState();
}

class _DestinationScreenState extends State<DestinationScreen> {
  final TextEditingController _controller = TextEditingController();
  String _query = '';
  int _refreshTick = 0;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final AppTokens t = AppTokens.of(context);
    final TripState trip = TripScope.of(context);
    final List<TripStop> stops = trip.selectableStops(query: _query);

    return AppScaffold(
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Expanded(
                child: Text(
                  '어느 역에서 내릴까요?',
                  style: AppType.display.copyWith(color: t.ink),
                ),
              ),
              RefreshButton(
                onPressed: () async {
                  setState(() => _refreshTick++);
                  await Future<void>.delayed(const Duration(milliseconds: 600));
                },
              ),
            ],
          ),
          const SizedBox(height: AppTokens.s12),
          Row(
            children: <Widget>[
              LineBadge(number: trip.line.badge, size: 26),
              const SizedBox(width: AppTokens.s8),
              Text(
                trip.line.name,
                style: AppType.bodyStrong.copyWith(color: t.ink),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            '${trip.boardingName} 출발 · ${trip.directionLabel}',
            style: AppType.caption.copyWith(color: t.inkSub, fontSize: 14),
          ),
          const SizedBox(height: AppTokens.s24),

          const SectionLabel(text: '하차할 역 검색'),
          SearchField(
            controller: _controller,
            hint: '역 이름을 입력해 주세요',
            onChanged: (String v) => setState(() => _query = v),
          ),
          const SizedBox(height: AppTokens.s24),

          SectionLabel(
            text: _query.isEmpty ? '이 방향으로 갈 수 있는 역' : '검색 결과',
            trailing: Text(
              '${stops.length}개',
              style: AppType.sectionLabel.copyWith(color: t.inkSub),
            ),
          ),
          if (stops.isEmpty)
            AppCard(
              child: Text(
                '"$_query" 와 맞는 역이 이 방향에 없어요.\n방향을 바꾸거나 다른 이름으로 찾아보세요.',
                style: AppType.body.copyWith(color: t.inkMuted),
              ),
            )
          else
            AppCard(
              padding: const EdgeInsets.symmetric(horizontal: AppTokens.s20),
              child: Column(
                children: <Widget>[
                  for (int i = 0; i < stops.length; i++) ...<Widget>[
                    if (i > 0)
                      Divider(
                        height: 1,
                        color: t.border,
                        thickness: t.borderWidth,
                      ),
                    _StationRow(
                      stop: stops[i],
                      selected: stops[i].step == trip.destOffset,
                      onTap: () => trip.selectDestinationStep(stops[i].step),
                    ),
                  ],
                ],
              ),
            ),
          const SizedBox(height: AppTokens.s24),

          const SectionLabel(text: '이때 알려드릴게요'),
          AppCard(
            padding: const EdgeInsets.symmetric(
              horizontal: AppTokens.s20,
              vertical: AppTokens.s8,
            ),
            child: Column(
              children: <Widget>[
                _AlertRow(
                  title: '한 정거장 전',
                  subtitle: '내리기 전에 미리 준비할 수 있어요',
                  value: trip.alertOneStopBefore,
                  onChanged: trip.toggleOneStopBefore,
                ),
                Divider(height: 1, color: t.border, thickness: t.borderWidth),
                _AlertRow(
                  title: '도착 1분 전',
                  subtitle: '문이 열리기 직전에 한 번 더 알려드려요',
                  value: trip.alertOneMinuteBefore,
                  onChanged: trip.toggleOneMinuteBefore,
                ),
              ],
            ),
          ),
          const SizedBox(height: AppTokens.s20),
          const DemoNote(
            text: '알림 시점은 예시 설정입니다. 실제 동작은 열차 데이터 갱신 주기에 따라 달라질 수 있습니다.',
          ),
          const SizedBox(height: AppTokens.s16),
          LiveArrivalCard(
            key: ValueKey('dest-arrival-${trip.destinationName}-$_refreshTick'),
            stationName: trip.destinationName,
          ),
        ],
      ),
      bottom: PrimaryButton(
        label: '${trip.destinationName}에서 내릴게요',
        onPressed: () => Navigator.of(context).pushNamed(AppRoutes.permission),
      ),
    );
  }
}

class _StationRow extends StatelessWidget {
  const _StationRow({
    required this.stop,
    required this.selected,
    required this.onTap,
  });

  final TripStop stop;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final AppTokens t = AppTokens.of(context);
    return InkWell(
      onTap: onTap,
      child: Semantics(
        selected: selected,
        button: true,
        child: Container(
          constraints: const BoxConstraints(minHeight: 76),
          padding: const EdgeInsets.symmetric(vertical: AppTokens.s12),
          child: Row(
            children: <Widget>[
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: <Widget>[
                    Row(
                      children: <Widget>[
                        Flexible(
                          child: Text(
                            stop.name,
                            overflow: TextOverflow.ellipsis,
                            style: AppType.stationMd.copyWith(color: t.ink),
                          ),
                        ),
                        if (selected) ...<Widget>[
                          const SizedBox(width: AppTokens.s8),
                          const StatusChip(label: '선택됨', icon: Icons.check),
                        ],
                      ],
                    ),
                    const SizedBox(height: 2),
                    Text(
                      '${stop.step}정거장 · ${stop.eta} 도착 예상',
                      style: AppType.caption.copyWith(color: t.inkSub),
                    ),
                  ],
                ),
              ),
              RadioMark(selected: selected),
            ],
          ),
        ),
      ),
    );
  }
}

class _AlertRow extends StatelessWidget {
  const _AlertRow({
    required this.title,
    required this.subtitle,
    required this.value,
    required this.onChanged,
  });

  final String title;
  final String subtitle;
  final bool value;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    final AppTokens t = AppTokens.of(context);
    return InkWell(
      onTap: () => onChanged(!value),
      child: Container(
        constraints: const BoxConstraints(minHeight: 72),
        padding: const EdgeInsets.symmetric(vertical: AppTokens.s12),
        child: Row(
          children: <Widget>[
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisAlignment: MainAxisAlignment.center,
                children: <Widget>[
                  Row(
                    children: <Widget>[
                      Text(
                        title,
                        style: AppType.bodyStrong.copyWith(
                          color: t.ink,
                          fontSize: 17,
                        ),
                      ),
                      const SizedBox(width: AppTokens.s8),
                      StatusChip(
                        label: value ? '알림 켜짐' : '알림 꺼짐',
                        icon: value
                            ? Icons.notifications_active
                            : Icons.notifications_off_outlined,
                        emphasis: value
                            ? ChipEmphasis.soft
                            : ChipEmphasis.outline,
                      ),
                    ],
                  ),
                  const SizedBox(height: 2),
                  Text(
                    subtitle,
                    style: AppType.caption.copyWith(color: t.inkSub),
                  ),
                ],
              ),
            ),
            const SizedBox(width: AppTokens.s12),
            CheckMark(checked: value),
          ],
        ),
      ),
    );
  }
}
