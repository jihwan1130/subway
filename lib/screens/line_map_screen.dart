import 'package:flutter/material.dart';

import '../app/app_shell.dart';
import '../data/demo_trip.dart';
import '../design/components.dart';
import '../design/live_panels.dart';
import '../design/live_train_picker.dart';
import '../design/route_timeline.dart';
import '../design/tokens.dart';
import 'routes.dart';

/// 화면 5 — 노선도(메인).
/// [withBanner] 가 true 면 화면 7 — 도착 1분 전 배너 상태가 된다.
class LineMapScreen extends StatefulWidget {
  const LineMapScreen({super.key, this.withBanner = false});

  final bool withBanner;

  @override
  State<LineMapScreen> createState() => _LineMapScreenState();
}

class _LineMapScreenState extends State<LineMapScreen> {
  final GlobalKey<LiveTrainSyncState> _syncKey =
      GlobalKey<LiveTrainSyncState>();
  int _refreshTick = 0;

  Future<void> _refresh() async {
    setState(() => _refreshTick++);
    await Future.wait<void>(<Future<void>>[
      _syncKey.currentState?.refreshNow() ?? Future<void>.value(),
      Future<void>.delayed(const Duration(milliseconds: 500)),
    ]);
  }

  @override
  Widget build(BuildContext context) {
    final AppTokens t = AppTokens.of(context);
    final TripState trip = TripScope.of(context);

    return AppScaffold(
      topBanner: widget.withBanner ? const OneMinuteBanner() : null,
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          LiveTrainSync(key: _syncKey, trip: trip),
          // 요약 카드
          Container(
            padding: const EdgeInsets.all(AppTokens.s20),
            decoration: BoxDecoration(
              color: t.isWire ? t.surfaceAlt : t.brand,
              borderRadius: BorderRadius.circular(AppTokens.rCard),
              border: Border.all(color: t.border, width: t.borderWidth),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Expanded(
                      child: Text(
                        '${trip.destinationName}역까지',
                        style: AppType.bodyStrong.copyWith(
                          color: t.isWire ? t.inkSub : t.onBrand,
                        ),
                      ),
                    ),
                    RefreshButton(
                      onPressed: _refresh,
                      color: t.isWire ? t.inkSub : t.onBrand,
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                Text(
                  '${trip.minutesLeftLabel} · ${trip.stopsLeft}정거장',
                  style: AppType.hero.copyWith(
                    color: t.isWire ? t.ink : t.onBrand,
                  ),
                ),
                const SizedBox(height: AppTokens.s12),
                Row(
                  children: <Widget>[
                    Icon(
                      Icons.arrow_forward,
                      size: 18,
                      color: t.isWire ? t.inkSub : t.onBrand,
                    ),
                    const SizedBox(width: AppTokens.s8),
                    Expanded(
                      child: Text(
                        '${trip.destinationName} 하차 · ${trip.destinationEta} 도착 예상',
                        style: AppType.body.copyWith(
                          color: t.isWire ? t.inkSub : t.onBrand,
                          fontWeight: FontWeight.w700,
                          fontSize: 15,
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: AppTokens.s24),

          SectionLabel(
            text: '내가 탄 열차',
            trailing: Row(
              children: <Widget>[
                LineBadge(number: trip.line.badge, size: 20),
                const SizedBox(width: 6),
                Text(
                  trip.directionLabel,
                  style: AppType.caption.copyWith(
                    color: t.inkSub,
                    fontSize: 14,
                  ),
                ),
              ],
            ),
          ),
          AppCard(
            padding: const EdgeInsets.fromLTRB(
              AppTokens.s8,
              AppTokens.s16,
              AppTokens.s20,
              AppTokens.s16,
            ),
            child: RouteTimeline(
              stops: trip.timelineStops(),
              progress: trip.progress,
              arrived: trip.arrived,
            ),
          ),
          const SizedBox(height: AppTokens.s12),
          Row(
            children: <Widget>[
              Expanded(
                child: Text(
                  trip.isTrackingLiveTrain
                      ? '실시간 추적 중 · 열차 ${trip.trackedTrainNo}'
                      : '예시 데이터 · ${trip.line.name} 열차 A',
                  style: AppType.caption.copyWith(
                    color: trip.isTrackingLiveTrain
                        ? t.brandStrong
                        : t.inkMuted,
                    fontWeight: trip.isTrackingLiveTrain
                        ? FontWeight.w700
                        : FontWeight.w500,
                  ),
                ),
              ),
              InkWell(
                onTap: () =>
                    Navigator.of(context).pushNamed(AppRoutes.trainCheck),
                borderRadius: BorderRadius.circular(AppTokens.s8),
                child: Padding(
                  padding: const EdgeInsets.all(AppTokens.s8),
                  child: Text(
                    '현재 역 수정',
                    style: AppType.caption.copyWith(
                      color: t.isWire ? t.ink : t.inkOnTint,
                      fontWeight: FontWeight.w700,
                      decoration: TextDecoration.underline,
                    ),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: AppTokens.s16),

          // 알림 상태 — 색만이 아니라 텍스트와 아이콘으로 표시
          AppCard(
            padding: const EdgeInsets.symmetric(
              horizontal: AppTokens.s16,
              vertical: AppTokens.s16,
            ),
            child: Row(
              children: <Widget>[
                Icon(
                  trip.notificationAllowed
                      ? Icons.notifications_active
                      : Icons.notifications_off_outlined,
                  size: 22,
                  color: t.isWire ? t.inkSub : t.brandStrong,
                ),
                const SizedBox(width: AppTokens.s12),
                Expanded(
                  child: Text(
                    trip.notificationAllowed
                        ? '한 정거장 전 · 도착 1분 전에 알려드려요'
                        : '알림이 꺼져 있어요. 화면을 보고 있어야 확인할 수 있어요',
                    style: AppType.caption.copyWith(
                      color: t.inkSub,
                      fontSize: 14,
                    ),
                  ),
                ),
                const SizedBox(width: AppTokens.s8),
                StatusChip(
                  label: trip.notificationAllowed ? '알림 켜짐' : '알림 꺼짐',
                  icon: trip.notificationAllowed ? Icons.check : Icons.close,
                  emphasis: trip.notificationAllowed
                      ? ChipEmphasis.soft
                      : ChipEmphasis.outline,
                ),
              ],
            ),
          ),
          const SizedBox(height: AppTokens.s16),
          const DemoNote(
            text: '데모 이동입니다. 휴대폰 위치가 곧 열차의 실시간 위치는 아니며, 실제 앱에서는 별도 검증이 필요합니다.',
          ),
          const SizedBox(height: AppTokens.s16),
          LivePositionCard(
            key: ValueKey('position-${trip.line.id}-$_refreshTick'),
            apiLineName: trip.line.apiLineName,
          ),
          const SizedBox(height: AppTokens.s12),
          LiveArrivalCard(
            key: ValueKey('current-arrival-${trip.currentName}-$_refreshTick'),
            stationName: trip.currentName,
          ),
        ],
      ),
      bottom: widget.withBanner
          ? PrimaryButton(
              label: '하차 완료',
              icon: Icons.check,
              onPressed: () {
                trip.completeArrival();
                Navigator.of(context).pushNamed(AppRoutes.arrived);
              },
            )
          : PrimaryButton(
              label: '한 정거장 전까지 이동 (데모)',
              icon: Icons.play_arrow,
              onPressed: () {
                trip.advanceToOneStopBefore();
                Navigator.of(context).pushNamed(AppRoutes.oneStopAlert);
              },
            ),
    );
  }
}

/// 화면 7 — 도착 1분 전 배너.
class OneMinuteBanner extends StatelessWidget {
  const OneMinuteBanner({super.key});

  @override
  Widget build(BuildContext context) {
    final AppTokens t = AppTokens.of(context);
    final TripState trip = TripScope.of(context);

    return Padding(
      padding: const EdgeInsets.fromLTRB(
        AppTokens.gutter,
        AppTokens.s8,
        AppTokens.gutter,
        0,
      ),
      child: Container(
        padding: const EdgeInsets.all(AppTokens.s16),
        decoration: BoxDecoration(
          color: t.isWire ? t.surfaceAlt : t.brandDeep,
          borderRadius: BorderRadius.circular(AppTokens.rCard),
          border: Border.all(color: t.borderStrong, width: t.borderWidth),
        ),
        child: Row(
          children: <Widget>[
            Container(
              width: 40,
              height: 40,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: t.isWire ? t.surface : t.brand,
                borderRadius: BorderRadius.circular(13),
              ),
              child: Icon(
                Icons.door_front_door_outlined,
                size: 20,
                color: t.isWire ? t.ink : t.onBrand,
              ),
            ),
            const SizedBox(width: AppTokens.s12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Text(
                    '1분 전 · 곧 ${trip.destinationName}이에요',
                    style: AppType.bodyStrong.copyWith(
                      color: t.isWire ? t.ink : t.onBrand,
                      fontSize: 17,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    '문 쪽으로 이동해 주세요',
                    style: AppType.caption.copyWith(
                      color: t.isWire ? t.inkSub : t.brandSoft,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
