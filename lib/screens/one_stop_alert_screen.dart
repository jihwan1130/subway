import 'package:flutter/material.dart';

import '../app/app_shell.dart';
import '../data/demo_trip.dart';
import '../design/components.dart';
import '../design/tokens.dart';
import 'routes.dart';

/// 화면 6 — 한 정거장 전 알림.
/// 잠금화면에서 보는 것처럼 큰 글씨로 다음 행동만 말한다.
class OneStopAlertScreen extends StatelessWidget {
  const OneStopAlertScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final AppTokens t = AppTokens.of(context);
    final TripState trip = TripScope.of(context);

    final Color canvas = t.isWire ? t.bg : t.brandDeep;
    final Color onCanvas = t.isWire ? t.ink : t.onBrand;
    final Color onCanvasSub = t.isWire ? t.inkSub : t.brandSoft;

    return AppScaffold(
      backgroundColor: canvas,
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          const SizedBox(height: AppTokens.s24),
          Row(
            children: <Widget>[
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 7,
                ),
                decoration: BoxDecoration(
                  color: t.isWire ? t.surface : t.brand,
                  borderRadius: BorderRadius.circular(AppTokens.rChip),
                  border: Border.all(
                    color: t.borderStrong,
                    width: t.borderWidth,
                  ),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: <Widget>[
                    Icon(
                      Icons.notifications_active,
                      size: 15,
                      color: t.isWire ? t.ink : t.onBrand,
                    ),
                    const SizedBox(width: 6),
                    Text(
                      '하차 알림',
                      style: AppType.chip.copyWith(
                        color: t.isWire ? t.ink : t.onBrand,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: AppTokens.s24),
          Text(
            '한 정거장 전이에요',
            style: AppType.body.copyWith(
              color: onCanvasSub,
              fontWeight: FontWeight.w700,
              fontSize: 18,
            ),
          ),
          const SizedBox(height: AppTokens.s8),
          Text(
            '다음 역에서\n내리면 돼요',
            style: AppType.display.copyWith(color: onCanvas, fontSize: 36),
          ),
          const SizedBox(height: AppTokens.s32),

          Container(
            padding: const EdgeInsets.all(AppTokens.s20),
            decoration: BoxDecoration(
              color: t.surface,
              borderRadius: BorderRadius.circular(AppTokens.rCard),
              border: Border.all(color: t.border, width: t.borderWidth),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Row(
                  children: <Widget>[
                    LineBadge(number: trip.line.badge, size: 26),
                    const SizedBox(width: AppTokens.s8),
                    Text(
                      '현재 ${trip.currentName}',
                      style: AppType.bodyStrong.copyWith(color: t.inkSub),
                    ),
                    const Spacer(),
                    const StatusChip(label: '현재', icon: Icons.my_location),
                  ],
                ),
                const SizedBox(height: AppTokens.s16),
                Divider(height: 1, color: t.border, thickness: t.borderWidth),
                const SizedBox(height: AppTokens.s16),
                Row(
                  children: <Widget>[
                    Expanded(
                      child: Text(
                        trip.destinationName,
                        overflow: TextOverflow.ellipsis,
                        style: AppType.hero.copyWith(color: t.ink),
                      ),
                    ),
                    const StatusChip(
                      label: '하차',
                      icon: Icons.logout,
                      emphasis: ChipEmphasis.solid,
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                Text(
                  '${trip.destinationEta} 도착 예상 · 남은 ${trip.stopsLeft}정거장',
                  style: AppType.caption.copyWith(
                    color: t.inkSub,
                    fontSize: 14,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: AppTokens.s20),
          Row(
            children: <Widget>[
              Icon(Icons.info_outline, size: 14, color: onCanvasSub),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  '시안용 화면입니다. 실제 백그라운드 알림은 구현되어 있지 않습니다.',
                  style: AppType.caption.copyWith(color: onCanvasSub),
                ),
              ),
            ],
          ),
        ],
      ),
      bottom: Column(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          PrimaryButton(
            label: '알겠어요',
            onPressed: () {
              trip.setOneMinuteBanner(true);
              Navigator.of(context).pushNamed(AppRoutes.oneMinuteBanner);
            },
          ),
          const SizedBox(height: AppTokens.s12),
          GhostButton(
            label: '노선도 다시 보기',
            onPressed: () => Navigator.of(context).maybePop(),
          ),
        ],
      ),
    );
  }
}
