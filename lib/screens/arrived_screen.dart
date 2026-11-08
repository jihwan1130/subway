import 'package:flutter/material.dart';

import '../app/app_shell.dart';
import '../data/demo_trip.dart';
import '../design/components.dart';
import '../design/route_timeline.dart';
import '../design/tokens.dart';
import 'routes.dart';

/// 화면 8 — 하차 완료 (완료 상태).
class ArrivedScreen extends StatelessWidget {
  const ArrivedScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final AppTokens t = AppTokens.of(context);
    final TripState trip = TripScope.of(context);

    return AppScaffold(
      showBack: false,
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          const SizedBox(height: AppTokens.s16),
          Center(
            child: Container(
              width: 104,
              height: 104,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: t.isWire ? t.surfaceAlt : t.brand,
                shape: BoxShape.circle,
                border: Border.all(color: t.borderStrong, width: t.borderWidth),
              ),
              child: Icon(
                Icons.check_rounded,
                size: 56,
                color: t.isWire ? t.ink : t.onBrand,
              ),
            ),
          ),
          const SizedBox(height: AppTokens.s24),
          Text(
            '하차 완료',
            textAlign: TextAlign.center,
            style: AppType.hero.copyWith(color: t.ink),
          ),
          const SizedBox(height: AppTokens.s8),
          Text(
            '${trip.destinationName}역에서 잘 내렸어요.',
            textAlign: TextAlign.center,
            style: AppType.body.copyWith(
              color: t.inkSub,
              fontWeight: FontWeight.w700,
              fontSize: 17,
            ),
          ),
          const SizedBox(height: AppTokens.s32),

          AppCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                Row(
                  children: <Widget>[
                    LineBadge(number: trip.line.badge, size: 26),
                    const SizedBox(width: AppTokens.s8),
                    Expanded(
                      child: Text(
                        '${trip.line.name} · ${trip.boardingName} → ${trip.destinationName}',
                        overflow: TextOverflow.ellipsis,
                        style: AppType.bodyStrong.copyWith(color: t.ink),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: AppTokens.s16),
                Divider(height: 1, color: t.border, thickness: t.borderWidth),
                const SizedBox(height: AppTokens.s8),
                _SummaryRow(
                  label: '탑승',
                  value: '${trip.boardingName} · ${trip.boardingEta}',
                ),
                _SummaryRow(
                  label: '하차',
                  value: '${trip.destinationName} · ${trip.destinationEta}',
                ),
                _SummaryRow(
                  label: '이동',
                  value: '${trip.destOffset}정거장',
                ),
                _SummaryRow(
                  label: '알림',
                  value: '한 정거장 전 · 도착 1분 전',
                ),
              ],
            ),
          ),
          const SizedBox(height: AppTokens.s20),

          const SectionLabel(text: '지나온 구간'),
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
              arrived: true,
            ),
          ),
          const SizedBox(height: AppTokens.s16),
          const DemoNote(
            text: '예시 기록입니다. 실제 탑승 이력이 저장되지는 않습니다.',
          ),
        ],
      ),
      bottom: Column(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          PrimaryButton(
            label: '새로운 하차 알림 만들기',
            onPressed: () {
              trip.reset();
              Navigator.of(context).pushNamedAndRemoveUntil(
                AppRoutes.trainCheck,
                (Route<dynamic> route) => route.settings.name == AppRoutes.splash,
              );
            },
          ),
          const SizedBox(height: AppTokens.s12),
          GhostButton(
            label: '처음 화면으로',
            onPressed: () {
              trip.reset();
              Navigator.of(context)
                  .popUntil((Route<dynamic> route) => route.isFirst);
            },
          ),
        ],
      ),
    );
  }
}

class _SummaryRow extends StatelessWidget {
  const _SummaryRow({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final AppTokens t = AppTokens.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: AppTokens.s8),
      child: Row(
        children: <Widget>[
          SizedBox(
            width: 56,
            child: Text(
              label,
              style: AppType.caption.copyWith(color: t.inkMuted, fontSize: 14),
            ),
          ),
          Expanded(
            child: Text(
              value,
              textAlign: TextAlign.right,
              style: AppType.bodyStrong.copyWith(color: t.ink, fontSize: 15),
            ),
          ),
        ],
      ),
    );
  }
}
