import 'dart:async';

import 'package:flutter/material.dart';

import '../data/seoul_realtime_service.dart';
import 'components.dart';
import 'tokens.dart';

/// 실시간 도착정보 카드. [stationName] 역 기준으로 15초마다 새로 받아온다.
class LiveArrivalCard extends StatefulWidget {
  const LiveArrivalCard({super.key, required this.stationName});

  final String stationName;

  @override
  State<LiveArrivalCard> createState() => _LiveArrivalCardState();
}

class _LiveArrivalCardState extends State<LiveArrivalCard> {
  Future<List<RealtimeArrival>>? _future;
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    if (!SeoulRealtimeService.hasArrivalKey) return;
    _load();
    _timer = Timer.periodic(const Duration(seconds: 30), (_) => _load());
  }

  @override
  void didUpdateWidget(LiveArrivalCard old) {
    super.didUpdateWidget(old);
    if (SeoulRealtimeService.hasArrivalKey &&
        old.stationName != widget.stationName) {
      _load();
    }
  }

  void _load() {
    setState(() {
      _future = SeoulRealtimeService.fetchArrivals(widget.stationName);
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (!SeoulRealtimeService.hasArrivalKey) return const SizedBox.shrink();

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
              Icon(Icons.sensors, size: 18, color: t.brand),
              const SizedBox(width: AppTokens.s8),
              Text(
                '${widget.stationName}역 실시간 도착정보',
                style: AppType.bodyStrong.copyWith(color: t.ink, fontSize: 15),
              ),
            ],
          ),
          const SizedBox(height: AppTokens.s12),
          FutureBuilder<List<RealtimeArrival>>(
            future: _future,
            builder:
                (
                  BuildContext context,
                  AsyncSnapshot<List<RealtimeArrival>> snap,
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
                  final List<RealtimeArrival> arrivals =
                      snap.data ?? const <RealtimeArrival>[];
                  if (arrivals.isEmpty) {
                    return Text(
                      '지금은 도착 예정 열차가 없어요',
                      style: AppType.caption.copyWith(color: t.inkMuted),
                    );
                  }
                  return Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      for (final RealtimeArrival a in arrivals.take(
                        3,
                      )) ...<Widget>[
                        Padding(
                          padding: const EdgeInsets.symmetric(vertical: 4),
                          child: Row(
                            children: <Widget>[
                              Expanded(
                                child: Text(
                                  '${a.destinationName}행',
                                  style: AppType.body.copyWith(
                                    color: t.inkSub,
                                    fontSize: 14,
                                  ),
                                ),
                              ),
                              Text(
                                a.displayMessage,
                                style: AppType.bodyStrong.copyWith(
                                  color: t.brandStrong,
                                  fontSize: 14,
                                ),
                              ),
                            ],
                          ),
                        ),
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

/// 실시간 열차 위치 카드. [apiLineName] 노선 기준으로 20초마다 새로 받아온다.
class LivePositionCard extends StatefulWidget {
  const LivePositionCard({super.key, required this.apiLineName});

  final String apiLineName;

  @override
  State<LivePositionCard> createState() => _LivePositionCardState();
}

class _LivePositionCardState extends State<LivePositionCard> {
  Future<List<RealtimePosition>>? _future;
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    if (!SeoulRealtimeService.hasPositionKey) return;
    _load();
    _timer = Timer.periodic(const Duration(seconds: 30), (_) => _load());
  }

  @override
  void didUpdateWidget(LivePositionCard old) {
    super.didUpdateWidget(old);
    if (SeoulRealtimeService.hasPositionKey &&
        old.apiLineName != widget.apiLineName) {
      _load();
    }
  }

  void _load() {
    setState(() {
      _future = SeoulRealtimeService.fetchPositions(widget.apiLineName);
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
              Icon(Icons.train, size: 18, color: t.brand),
              const SizedBox(width: AppTokens.s8),
              Text(
                '${widget.apiLineName} 실시간 열차 위치',
                style: AppType.bodyStrong.copyWith(color: t.ink, fontSize: 15),
              ),
            ],
          ),
          const SizedBox(height: AppTokens.s12),
          FutureBuilder<List<RealtimePosition>>(
            future: _future,
            builder:
                (
                  BuildContext context,
                  AsyncSnapshot<List<RealtimePosition>> snap,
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
                  final List<RealtimePosition> trains =
                      snap.data ?? const <RealtimePosition>[];
                  if (trains.isEmpty) {
                    return Text(
                      '지금은 운행 중인 열차 정보가 없어요',
                      style: AppType.caption.copyWith(color: t.inkMuted),
                    );
                  }
                  return Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      for (final RealtimePosition p in trains.take(
                        3,
                      )) ...<Widget>[
                        Padding(
                          padding: const EdgeInsets.symmetric(vertical: 4),
                          child: Row(
                            children: <Widget>[
                              Expanded(
                                child: Text(
                                  '${p.currentStationName} · ${p.isUpDirection ? '상행' : '하행'}',
                                  style: AppType.body.copyWith(
                                    color: t.inkSub,
                                    fontSize: 14,
                                  ),
                                ),
                              ),
                              Text(
                                p.statusLabel,
                                style: AppType.bodyStrong.copyWith(
                                  color: t.brandStrong,
                                  fontSize: 14,
                                ),
                              ),
                            ],
                          ),
                        ),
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
