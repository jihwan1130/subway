import 'dart:async';

import 'package:flutter/material.dart';

import '../data/demo_trip.dart';
import '../data/seoul_realtime_service.dart';
import '../data/seoul_subway.dart';
import '../data/train_tracking.dart';
import 'components.dart';
import 'tokens.dart';

/// 탑승역 근처에서 실제로 운행 중인 열차 후보를 보여주고 고르게 한다.
/// 고르면 그 열차 번호로 [TripState] 추적을 시작한다.
class LiveTrainPickerCard extends StatefulWidget {
  const LiveTrainPickerCard({
    super.key,
    required this.line,
    required this.boardingStationName,
    required this.trip,
  });

  final SubwayLine line;
  final String boardingStationName;
  final TripState trip;

  @override
  State<LiveTrainPickerCard> createState() => _LiveTrainPickerCardState();
}

class _LiveTrainPickerCardState extends State<LiveTrainPickerCard> {
  Future<List<LiveTrainCandidate>>? _future;
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    if (!SeoulRealtimeService.hasPositionKey) return;
    _load();
    _timer = Timer.periodic(const Duration(seconds: 30), (_) => _load());
  }

  @override
  void didUpdateWidget(LiveTrainPickerCard old) {
    super.didUpdateWidget(old);
    if (!SeoulRealtimeService.hasPositionKey) return;
    if (old.line.id != widget.line.id ||
        old.boardingStationName != widget.boardingStationName) {
      _load();
    }
  }

  void _load() {
    setState(() {
      _future = TrainTracking.findNearbyTrains(
        line: widget.line,
        boardingStationName: widget.boardingStationName,
      );
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (!SeoulRealtimeService.hasPositionKey) return const SizedBox.shrink();

    final AppTokens t = AppTokens.of(context);
    return AppCard(
      padding: const EdgeInsets.symmetric(
        horizontal: AppTokens.s16,
        vertical: AppTokens.s16,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            children: <Widget>[
              Icon(Icons.gps_fixed, size: 18, color: t.brand),
              const SizedBox(width: AppTokens.s8),
              Expanded(
                child: Text(
                  '${widget.boardingStationName} 근처 실제 열차',
                  style: AppType.bodyStrong.copyWith(
                    color: t.ink,
                    fontSize: 15,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 2),
          Text(
            '지금 이 역엔 열차가 없을 수 있어요. 가까운 열차를 골라 추적해 보세요.',
            style: AppType.caption.copyWith(color: t.inkMuted),
          ),
          const SizedBox(height: AppTokens.s12),
          FutureBuilder<List<LiveTrainCandidate>>(
            future: _future,
            builder:
                (
                  BuildContext context,
                  AsyncSnapshot<List<LiveTrainCandidate>> snap,
                ) {
                  if (snap.connectionState == ConnectionState.waiting) {
                    return Text(
                      '불러오는 중...',
                      style: AppType.caption.copyWith(color: t.inkMuted),
                    );
                  }
                  if (snap.hasError) {
                    return Text(
                      '${snap.error}',
                      style: AppType.caption.copyWith(color: t.inkMuted),
                    );
                  }
                  final List<LiveTrainCandidate> candidates =
                      snap.data ?? const <LiveTrainCandidate>[];
                  if (candidates.isEmpty) {
                    return Text(
                      '근처에서 운행 중인 열차를 찾지 못했어요',
                      style: AppType.caption.copyWith(color: t.inkMuted),
                    );
                  }
                  return Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: <Widget>[
                      for (final LiveTrainCandidate c in candidates.take(
                        5,
                      )) ...<Widget>[
                        _CandidateTile(
                          candidate: c,
                          selected: widget.trip.trackedTrainNo == c.trainNo,
                          onTap: () => widget.trip.startTrackingTrain(
                            trainNo: c.trainNo,
                            currentIndex: c.currentIndex,
                            movingForward: c.movingForward,
                          ),
                        ),
                        const SizedBox(height: AppTokens.s8),
                      ],
                    ],
                  );
                },
          ),
        ],
      ),
    );
  }
}

class _CandidateTile extends StatelessWidget {
  const _CandidateTile({
    required this.candidate,
    required this.selected,
    required this.onTap,
  });

  final LiveTrainCandidate candidate;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final AppTokens t = AppTokens.of(context);
    return AppCard(
      selected: selected,
      onTap: onTap,
      padding: const EdgeInsets.symmetric(
        horizontal: AppTokens.s12,
        vertical: AppTokens.s12,
      ),
      child: Row(
        children: <Widget>[
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(
                  candidate.segmentLabel,
                  style: AppType.bodyStrong.copyWith(
                    color: t.ink,
                    fontSize: 15,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  '${candidate.terminalStationName}행 · ${candidate.stopsFromBoarding}정거장 거리',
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

/// 추적 중인 열차의 실시간 위치를 주기적으로 받아 [TripState] 진행 상태를
/// 갱신하는 보이지 않는 위젯. 노선도 화면에 붙여 두면 된다.
class LiveTrainSync extends StatefulWidget {
  const LiveTrainSync({super.key, required this.trip});

  final TripState trip;

  @override
  State<LiveTrainSync> createState() => LiveTrainSyncState();
}

class LiveTrainSyncState extends State<LiveTrainSync> {
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    if (!SeoulRealtimeService.hasPositionKey) return;
    _timer = Timer.periodic(const Duration(seconds: 30), (_) => refreshNow());
    refreshNow();
  }

  /// 15초 주기를 기다리지 않고 지금 바로 한 번 더 받아온다.
  Future<void> refreshNow() async {
    final String? trainNo = widget.trip.trackedTrainNo;
    if (trainNo == null || !SeoulRealtimeService.hasPositionKey) return;

    try {
      final SubwayLine line = widget.trip.line;
      final List<RealtimePosition> positions =
          await SeoulRealtimeService.fetchPositions(line.apiLineName);
      RealtimePosition? match;
      for (final RealtimePosition p in positions) {
        if (p.trainNo == trainNo) {
          match = p;
          break;
        }
      }
      if (match == null || !mounted) return;

      final int index = line.indexOf(match.currentStationName);
      if (index < 0) return;
      widget.trip.updateTrackedPosition(index);
    } catch (_) {
      // 네트워크 오류는 조용히 무시하고 다음 주기에 다시 시도한다.
    }
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => const SizedBox.shrink();
}
