import 'package:flutter/material.dart';

import '../app/app_shell.dart';
import '../data/demo_trip.dart';
import '../design/components.dart';
import '../design/tokens.dart';
import 'routes.dart';

/// 화면 4 — 알림 권한 안내.
/// 왜 알림이 필요한지 설명하고 허용 여부를 묻는다.
class PermissionScreen extends StatelessWidget {
  const PermissionScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final AppTokens t = AppTokens.of(context);
    final TripState trip = TripScope.of(context);

    return AppScaffold(
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Container(
            width: 72,
            height: 72,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: t.brandSoft,
              borderRadius: BorderRadius.circular(24),
              border: Border.all(color: t.border, width: t.borderWidth),
            ),
            child: Icon(
              Icons.notifications_active,
              size: 34,
              color: t.isWire ? t.inkSub : t.brandStrong,
            ),
          ),
          const SizedBox(height: AppTokens.s24),
          Text(
            '알림을 켜야\n내릴 때를 알려줄 수 있어요',
            style: AppType.display.copyWith(color: t.ink),
          ),
          const SizedBox(height: AppTokens.s12),
          Text(
            '화면을 보고 있지 않아도 하차 알림을 띄우려면 알림 권한이 필요해요.',
            style: AppType.body.copyWith(color: t.inkSub),
          ),
          const SizedBox(height: AppTokens.s24),

          AppCard(
            child: Column(
              children: const <Widget>[
                _Bullet(
                  icon: Icons.notifications_none,
                  title: '하차 알림만 보냅니다',
                  body: '한 정거장 전과 도착 1분 전, 꼭 필요한 순간에만 알려드려요.',
                ),
                SizedBox(height: AppTokens.s20),
                _Bullet(
                  icon: Icons.volume_up_outlined,
                  title: '소리 · 진동도 함께',
                  body: '이어폰을 끼고 있어도 알아챌 수 있게 진동을 같이 사용해요.',
                ),
                SizedBox(height: AppTokens.s20),
                _Bullet(
                  icon: Icons.tune,
                  title: '언제든 끌 수 있어요',
                  body: '알림 시점은 하차역 선택 화면에서 다시 바꿀 수 있어요.',
                ),
              ],
            ),
          ),
          const SizedBox(height: AppTokens.s16),
          if (trip.notificationAllowed)
            Row(
              children: const <Widget>[
                StatusChip(
                  label: '알림 켜짐',
                  icon: Icons.check_circle,
                  emphasis: ChipEmphasis.solid,
                ),
              ],
            ),
          const SizedBox(height: AppTokens.s20),
          const DemoNote(
            text: '시안에서는 실제 권한을 요청하지 않습니다. 운영체제별 백그라운드·알림 동작은 개발 단계에서 따로 확인해야 합니다.',
          ),
        ],
      ),
      bottom: Column(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          PrimaryButton(
            label: '알림 켜기',
            icon: Icons.notifications_active,
            onPressed: () {
              trip.allowNotification();
              Navigator.of(context).pushNamed(AppRoutes.lineMap);
            },
          ),
          const SizedBox(height: AppTokens.s12),
          GhostButton(
            label: '나중에 할게요',
            onPressed: () => Navigator.of(context).pushNamed(AppRoutes.lineMap),
          ),
        ],
      ),
    );
  }
}

class _Bullet extends StatelessWidget {
  const _Bullet({required this.icon, required this.title, required this.body});

  final IconData icon;
  final String title;
  final String body;

  @override
  Widget build(BuildContext context) {
    final AppTokens t = AppTokens.of(context);
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Container(
          width: 40,
          height: 40,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: t.brandTint,
            borderRadius: BorderRadius.circular(13),
            border: Border.all(color: t.border, width: t.borderWidth),
          ),
          child: Icon(
            icon,
            size: 20,
            color: t.isWire ? t.inkSub : t.brandStrong,
          ),
        ),
        const SizedBox(width: AppTokens.s12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Text(
                title,
                style: AppType.bodyStrong.copyWith(color: t.ink, fontSize: 17),
              ),
              const SizedBox(height: 2),
              Text(body, style: AppType.caption.copyWith(color: t.inkSub)),
            ],
          ),
        ),
      ],
    );
  }
}
