import 'package:flutter/material.dart';

import '../app/app_shell.dart';
import '../data/demo_trip.dart';
import '../design/components.dart';
import '../design/live_panels.dart';
import '../design/live_train_picker.dart';
import '../design/tokens.dart';
import 'pickers.dart';
import 'routes.dart';

/// 화면 2 — 열차 확인.
/// "지금 어떤 열차에 타고 있나요?" 노선 · 탑승역 · 방향을 확인한다.
class TrainCheckScreen extends StatefulWidget {
  const TrainCheckScreen({super.key});

  @override
  State<TrainCheckScreen> createState() => _TrainCheckScreenState();
}

class _TrainCheckScreenState extends State<TrainCheckScreen> {
  int _boardingMode = 0; // 0: 방금 탔어요, 1: 이미 이동 중이에요
  int _refreshTick = 0;

  Future<void> _pickBoardingTime(BuildContext context, TripState trip) async {
    final TimeOfDay? picked = await showTimePicker(
      context: context,
      initialTime: trip.boardingTime,
      helpText: '탑승 시각 선택',
    );
    if (picked != null) trip.setBoardingTime(picked);
  }

  String _nowClockLabel() {
    final DateTime now = DateTime.now();
    final String ampm = now.hour < 12 ? '오전' : '오후';
    final int h12 = now.hour % 12 == 0 ? 12 : now.hour % 12;
    return '$ampm ${h12.toString().padLeft(2, '0')}:'
        '${now.minute.toString().padLeft(2, '0')}';
  }

  @override
  Widget build(BuildContext context) {
    final AppTokens t = AppTokens.of(context);
    final TripState trip = TripScope.of(context);
    final bool isOngoing = _boardingMode == 1;

    return AppScaffold(
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Expanded(
                child: Text(
                  '지금 어떤 열차에\n타고 있나요?',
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
          const SizedBox(height: AppTokens.s8),
          Text(
            '내가 탄 열차부터 찾아볼게요.',
            style: AppType.body.copyWith(color: t.inkSub),
          ),
          const SizedBox(height: AppTokens.s24),

          // 탑승 시점 선택
          _Segmented(
            options: const <String>['방금 탔어요', '이미 이동 중이에요'],
            selected: _boardingMode,
            onChanged: (int i) => setState(() => _boardingMode = i),
          ),
          const SizedBox(height: AppTokens.s24),

          SectionLabel(
            text: '이용 노선',
            trailing: Text(
              '1~9호선',
              style: AppType.caption.copyWith(color: t.inkMuted),
            ),
          ),
          AppCard(
            onTap: () => showLinePicker(context),
            padding: const EdgeInsets.symmetric(
              horizontal: AppTokens.s16,
              vertical: AppTokens.s16,
            ),
            child: Row(
              children: <Widget>[
                LineBadge(number: trip.line.badge, size: 32),
                const SizedBox(width: AppTokens.s12),
                Expanded(
                  child: Text(
                    trip.line.name,
                    overflow: TextOverflow.ellipsis,
                    style: AppType.stationMd.copyWith(color: t.ink),
                  ),
                ),
                const SizedBox(width: AppTokens.s8),
                Icon(Icons.expand_more, size: 20, color: t.inkMuted),
              ],
            ),
          ),
          const SizedBox(height: AppTokens.s24),

          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: <Widget>[
                    SectionLabel(text: isOngoing ? '현재 역' : '탑승한 역'),
                    FauxField(
                      text: trip.boardingName,
                      trailingIcon: Icons.expand_more,
                      onTap: () => showStationPicker(context),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: AppTokens.s12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: <Widget>[
                    SectionLabel(text: isOngoing ? '현재 시각' : '탑승 시각'),
                    FauxField(
                      text: isOngoing
                          ? _nowClockLabel()
                          : trip.boardingClockLabel,
                      trailingIcon: Icons.schedule,
                      onTap: isOngoing
                          ? null
                          : () => _pickBoardingTime(context, trip),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: AppTokens.s24),

          SectionLabel(
            text: '가는 방향',
            trailing: Text(
              '다음 역으로 확인',
              style: AppType.caption.copyWith(
                color: t.isWire ? t.inkSub : t.inkOnTint,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
          for (final bool forward in <bool>[true, false])
            if (trip.canGo(forward)) ...<Widget>[
              _DirectionCard(
                title: trip.line.isLoop
                    ? trip.terminalFor(forward)
                    : '${trip.terminalFor(forward)} 방면',
                subtitle: '다음 역 ${trip.nextStationFor(forward)}',
                selected: trip.forward == forward,
                onTap: () => trip.setForward(forward),
              ),
              const SizedBox(height: AppTokens.s12),
            ],
          const SizedBox(height: AppTokens.s8),
          const DemoNote(
            text: '예시 열차 정보입니다. 실제 앱에서는 열차 매칭이 어긋날 수 있어 사용자가 직접 수정할 수 있어야 합니다.',
          ),
          const SizedBox(height: AppTokens.s16),
          LiveTrainPickerCard(
            key: ValueKey('train-picker-$_refreshTick'),
            line: trip.line,
            boardingStationName: trip.boardingName,
            trip: trip,
          ),
          const SizedBox(height: AppTokens.s12),
          LiveArrivalCard(
            key: ValueKey('arrival-${trip.boardingName}-$_refreshTick'),
            stationName: trip.boardingName,
          ),
        ],
      ),
      bottom: PrimaryButton(
        label: '이 열차 맞아요',
        onPressed: () => Navigator.of(context).pushNamed(AppRoutes.destination),
      ),
    );
  }
}

class _Segmented extends StatelessWidget {
  const _Segmented({
    required this.options,
    required this.selected,
    required this.onChanged,
  });

  final List<String> options;
  final int selected;
  final ValueChanged<int> onChanged;

  @override
  Widget build(BuildContext context) {
    final AppTokens t = AppTokens.of(context);
    return Container(
      padding: const EdgeInsets.all(5),
      decoration: BoxDecoration(
        color: t.brandSoft,
        borderRadius: BorderRadius.circular(AppTokens.rField + 4),
        border: Border.all(color: t.border, width: t.borderWidth),
      ),
      child: Row(
        children: <Widget>[
          for (int i = 0; i < options.length; i++)
            Expanded(
              child: Semantics(
                selected: i == selected,
                button: true,
                child: InkWell(
                  onTap: () => onChanged(i),
                  borderRadius: BorderRadius.circular(AppTokens.rField),
                  child: Container(
                    height: 48,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: i == selected ? t.surface : Colors.transparent,
                      borderRadius: BorderRadius.circular(AppTokens.rField),
                      border: Border.all(
                        color: i == selected
                            ? t.borderStrong
                            : Colors.transparent,
                        width: t.borderWidth,
                      ),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: <Widget>[
                        if (i == selected) ...<Widget>[
                          Icon(Icons.check, size: 16, color: t.inkOnTint),
                          const SizedBox(width: 6),
                        ],
                        Flexible(
                          child: Text(
                            options[i],
                            overflow: TextOverflow.ellipsis,
                            style: AppType.bodyStrong.copyWith(
                              fontSize: 15,
                              color: i == selected ? t.inkOnTint : t.inkSub,
                            ),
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
    );
  }
}

class _DirectionCard extends StatelessWidget {
  const _DirectionCard({
    required this.title,
    required this.subtitle,
    required this.selected,
    required this.onTap,
  });

  final String title;
  final String subtitle;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final AppTokens t = AppTokens.of(context);
    return AppCard(
      selected: selected,
      onTap: onTap,
      padding: const EdgeInsets.symmetric(
        horizontal: AppTokens.s16,
        vertical: AppTokens.s16,
      ),
      child: Row(
        children: <Widget>[
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(
                  title,
                  style: AppType.bodyStrong.copyWith(
                    color: t.ink,
                    fontSize: 17,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  subtitle,
                  style: AppType.caption.copyWith(color: t.inkSub),
                ),
              ],
            ),
          ),
          RadioMark(selected: selected),
        ],
      ),
    );
  }
}
