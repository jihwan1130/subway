import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../app/app_shell.dart';
import '../data/alarm.dart';
import '../data/app_preferences.dart';
import '../data/demo_trip.dart';
import '../data/exit_guide.dart';
import '../data/express_stops.dart';
import '../data/fast_transfer.dart';
import '../data/journey_clock.dart';
import '../data/journey_notifications.dart';
import '../data/line_option.dart';
import '../data/nearby_stations.dart';
import '../data/reserved_alarm.dart';
import '../data/route_planner.dart';
import '../data/seoul_realtime_service.dart';
import '../data/seoul_subway.dart';
import '../data/train_arrivals.dart';
import '../data/station_names.dart';
import '../data/station_pick.dart';
import '../design/consumer_ui.dart';
import '../design/line_sheet.dart';
import '../design/journey_map.dart';
import '../design/route_map.dart';
import '../design/tokens.dart';
import 'boarding_guide.dart';
import 'transit_map.dart';

/// 여정 시간을 재는 시계. 테스트에서 바꿔 끼운다.
@visibleForTesting
DateTime Function() journeyNow = DateTime.now;

/// 열차 위치 조회. 테스트에서 바꿔 끼운다.
@visibleForTesting
Future<List<RealtimePosition>> Function(String line) livePositions =
    SeoulRealtimeService.fetchPositions;

/// 역 목록의 ☆ 가 무엇을 저장하는지
enum _Stars {
  /// ☆ 없음 (이미 탄 열차의 역 고르기)
  none,

  /// '신도림 2호선' 처럼 호선까지 (현재 역)
  line,

  /// 호선과 상관없이 역 (도착역)
  station,
}

enum _SetupStep { entry, confirm }

class ConsumerHome extends StatefulWidget {
  const ConsumerHome({super.key});

  @override
  State<ConsumerHome> createState() => _ConsumerHomeState();
}

class _ConsumerHomeState extends State<ConsumerHome>
    with WidgetsBindingObserver {
  late AppPreferences _preferences;
  bool _preferencesBound = false;
  final _notifications = JourneyNotifications();
  final _reserved = ReservedAlarms();
  TripState? _trip;
  Timer? _poll;
  _SetupStep _step = _SetupStep.entry;

  /// 도착역 ([RoutePlanner.destinations] 의 이름). 다른 호선의 역도 된다.
  String? _destination;

  /// 탈 호선을 정했는지 ('신도림 2'). 아니면 ('신도림 1·2') 가장 빠른 호선으로 맞춘다.
  bool _linePinned = false;

  /// 지금 가는 길의 구간들과 그중 몇 번째인지. 갈아타지 않으면 하나뿐이다.
  List<RideLeg> _legs = const <RideLeg>[];
  int _legIndex = 0;

  /// 호선을 정하지 않았을 때 견준 결과. 먼저 도착하는 순서.
  List<LineOption> _options = const <LineOption>[];

  /// 그중 사용자가 직접 누른 호선. 다시 조회해도 이 호선을 유지한다.
  String? _keptLine;

  /// 메인 화면에서 고른 두 역의 경로 (같은 조합이면 다시 계산하지 않는다).
  String? _planKey;
  List<RideLeg> _plan = const <RideLeg>[];

  /// 이 방향으로 들어오는 열차들 (실시간 도착정보). null = 아직 못 불러옴.
  List<UpcomingTrain>? _upcoming;

  /// 사용자가 '이 열차 탈게요' 로 고른 열차. 처음엔 아무것도 고르지 않는다.
  UpcomingTrain? _pickedTrain;
  int _tab = 0;
  int _queryVersion = 0;
  bool _querying = false;
  bool _syncing = false;
  bool _starting = false;
  bool _active = false;
  bool _oneStopSent = false;
  bool _arrivalSent = false;

  /// 앱을 나가 있는 동안 OS 가 이미 울린 예약 알람
  Set<ReservedKind> _heard = const <ReservedKind>{};
  bool _paused = false;
  DateTime? _confirmedAt;

  DateTime? _lastUpdated;

  /// 마지막으로 확인한 열차 위치 (실시간이 아니면 탄 때나 직접 고친 때).
  /// 남은 시간과 다음 조회 시각을 여기서부터 잰다.
  (int step, TrainPhase phase, DateTime at)? _fix;

  /// [_fix] 의 위치를 앱이 처음 받은 때. 서버 정보가 멈췄는지 볼 때 쓴다.
  DateTime? _fixSeen;
  DateTime? _nextFetch;
  final _minutes = SteadyMinutes();
  DateTime? _arriveAt;

  /// 고른 열차의 실시간 정보가 끊겨 시간으로 안내하는 중인지와 그 이유
  String? _lostReason;
  int _misses = 0;
  String? _trackingError;
  String? _banner;

  /// 내가 탄(탈) 칸과, 문 방향이 승강장마다 다른 역에서 고른 승강장.
  PlatformDoor? _platformDoor;

  /// 승강장 선택이 어느 하차역에 대한 것인지. 도착역이 바뀌면 무시한다.
  String? _platformKey;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    unawaited(_initializeNotifications());
    unawaited(
      Future.wait(<Future<void>>[QuickExits.load(), FastTransfers.load()])
          .then((_) {
            if (mounted) setState(() {});
          }),
    );
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final preferences = PreferencesScope.of(context);
    if (!_preferencesBound || !identical(preferences, _preferences)) {
      if (_preferencesBound) _preferences.removeListener(_preferencesChanged);
      _preferences = preferences;
      _preferencesBound = true;
      preferences.addListener(_preferencesChanged);
    }
    final trip = TripScope.of(context);
    if (identical(trip, _trip)) return;
    _trip?.removeListener(_tripChanged);
    _trip = trip;
    trip.addListener(_tripChanged);
  }

  Future<void> _initializeNotifications() async {
    await _notifications.initialize();
    await _reserved.refreshExact();
    if (!_active) await _reserved.restore(journeyNow());
    if (mounted) setState(() {});
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      unawaited(_refreshPermissions());
      unawaited(Alarm.stop()); // 앱으로 돌아왔으면 깬 것이다
      _nextFetch = null; // 돌아오면 바로 확인한다
      if (_active) {
        _noteHeard();
        _tripChanged();
        unawaited(_tick());
      }
    } else if (state == AppLifecycleState.hidden && !_paused) {
      // 아이폰은 곧 앱을 멈추므로 나가기 직전에 가장 정확한 시각으로 맡긴다.
      _syncReserved();
    }
    // 돌아올 때도 hidden 을 거치므로 나가는 길인지 구별한다.
    _paused =
        state == AppLifecycleState.paused ||
        (_paused && state == AppLifecycleState.hidden);
  }

  /// 앱이 살아 있으면 맡긴 시각은 늘 앞에 있다. 지났다면 앱이 멈춘 사이 OS 가 이미
  /// 울린 것이므로, 지금 위치를 확인할 때까지 같은 알람을 또 울리지 않는다.
  void _noteHeard() => _heard = _heard.union(_reserved.firedBy(journeyNow()));

  Future<void> _refreshPermissions() async {
    await _notifications.refreshPermission();
    await _reserved.refreshExact();
    if (mounted) setState(() {});
  }

  void _preferencesChanged() {
    if (!mounted) return;
    // 알림 시점을 더 가깝게 바꾸면 그 시점에 다시 알려준다.
    if (_active && _trip!.stopsLeft > _preferences.alertStops) {
      _oneStopSent = false;
    }
    setState(() {});
    _tripChanged();
  }

  void _tripChanged() {
    if (!mounted) return;
    _syncOngoing();
    if (!_active) return;
    // 백그라운드 알림을 껐으면 앱을 보고 있을 때만 알린다. 나가 있는 동안 지나친
    // 알림은 보낸 것으로 치지 않아서, 돌아오면 그때 알려준다.
    if (!_preferences.alerts && _inBackground) return;
    final trip = _trip!;
    final arrived = trip.arrived;
    final stopsLeft = trip.stopsLeft;
    final early = stopsLeft <= _preferences.alertStops;
    // 위치를 뒤로 고쳤으면 다시 가까워질 때 또 알린다.
    if (!early) _oneStopSent = false;
    if (!arrived) _arrivalSent = false;
    if ((!arrived || _arrivalSent) && (!early || _oneStopSent)) return;
    if (arrived) {
      _arrivalSent = true;
      _oneStopSent = true;
    } else {
      _oneStopSent = true;
    }
    _syncReserved(); // 앱이 직접 알리므로 맡겨 둔 같은 알람은 거둔다
    final banner = journeyAlertTitle(
      trip.destinationName,
      arrived: arrived,
      stopsLeft: stopsLeft,
      transferTo: _transferTo,
    );
    // 기기 알림은 바로 보낸다. 다른 앱을 보는 중에는 화면을 그리지 않으므로
    // 다음 프레임을 기다리면 앱으로 돌아올 때까지 알림이 나가지 않는다.
    final kind = arrived ? ReservedKind.arrival : ReservedKind.early;
    if (!_heard.contains(kind)) {
      unawaited(_ring(arrived: arrived, stopsLeft: stopsLeft));
    }
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && _active) setState(() => _banner = banner);
    });
  }

  bool get _inBackground => switch (WidgetsBinding.instance.lifecycleState) {
    AppLifecycleState.hidden ||
    AppLifecycleState.paused ||
    AppLifecycleState.detached => true,
    _ => false,
  };

  /// 설정의 '백그라운드 알림 허용'. 켤 때 폰의 알림 권한이 없으면 함께 요청한다.
  Future<void> _setBackgroundAlerts(bool value) async {
    if (!value) {
      final off = await showConfirmDialog(
        context,
        title: '백그라운드 알림을 끌까요?',
        message: '다른 앱을 보다가 내릴 역을 놓칠 수 있어요',
        no: '계속 켜두기',
        yes: '끄기',
      );
      if (!off || !mounted) return;
    }
    await _preferences.setValue('alerts', value);
    if (!value || _notifications.allowed) return;
    final allowed = await _notifications.requestPermission();
    if (!mounted) return;
    setState(() {});
    if (!allowed) _message('휴대폰 설정에서 이 앱의 알림을 허용해야 받을 수 있어요');
  }

  /// 앱을 나가 있어도 알릴 수 있는 상태인지 (설정도 켜져 있고 폰도 허용함).
  bool get _backgroundReady => _preferences.alerts && _notifications.allowed;

  Future<void> _enableBackground() async {
    await _preferences.setValue('alerts', true);
    final allowed =
        _notifications.allowed || await _notifications.requestPermission();
    // 예전에 거절했으면 안드로이드가 다시 묻지 않으므로 설정을 연다.
    final opened = allowed || await _notifications.openSettings();
    if (!mounted) return;
    setState(() {});
    _syncOngoing();
    if (!opened) _message('브라우저나 휴대폰 설정에서 알림을 허용해주세요');
  }

  /// 알람을 울리고 기기 알림을 띄운다.
  Future<void> _ring({required bool arrived, required int stopsLeft}) async {
    final destination = _trip!.destinationName;
    final transferTo = _transferTo;
    final ringing = await Alarm.start(_preferences);
    if (!ringing) {
      if (_preferences.vibration) unawaited(HapticFeedback.heavyImpact());
      // System notification delivery owns its sound, avoiding duplicate audio.
      if (!_notifications.allowed && _preferences.audible) {
        unawaited(SystemSound.play(SystemSoundType.alert));
      }
    }
    await _notifications.show(
      destination,
      _preferences,
      arrived: arrived,
      stopsLeft: stopsLeft,
      transferTo: transferTo,
      alarmRinging: ringing,
    );
  }

  /// 여정 중에는 남은 정거장 알림을 띄워 두고, 끝나면 내린다.
  void _syncOngoing() {
    final trip = _trip!;
    if (!_active || !_preferences.alerts) {
      unawaited(_notifications.stopOngoing());
      unawaited(_reserved.cancel());
      return;
    }
    unawaited(
      _notifications.keepOngoing(
        trip.passedStop
            ? '${stationLabel(trip.destinationName)}에서 내리셨나요?'
            : trip.arrived
            ? '${stationLabel(trip.destinationName)} 도착'
            : '${stationLabel(trip.destinationName)}까지 '
                  '${trip.minutesLeftLabel} · ${trip.stopsLeft}정거장',
        '${trip.whereLabel} · ${_lostReason == null ? '하차 알림 켜짐' : '시간 기준으로 안내 중'}',
      ),
    );
  }

  /// 앱이 멈추거나 꺼져도 울리도록 예상 시각의 알람을 OS 에 맡긴다.
  ///
  /// 앱이 살아 있으면 열차가 늦는 만큼 시각이 계속 뒤로 밀리고, 실제로 도착하면
  /// 앱이 알리면서 거둔다. 그래서 맡긴 알람은 앱이 없을 때만 울린다.
  void _syncReserved() {
    final trip = _trip!;
    final clock = _clock;
    if (!_active || !_backgroundReady || trip.arrived || clock == null) {
      unawaited(_reserved.cancel());
      return;
    }
    final now = journeyNow();
    // 앱이 스스로 알릴 수 있는 동안에는 겹치지 않게 조금 늦춰 맡긴다.
    // 아이폰에서 나가 있을 때는 이 알람이 전부라 늦추지 않는다.
    final alone = defaultTargetPlatform == TargetPlatform.iOS && _inBackground;
    final grace = Duration(seconds: alone ? 0 : 20);
    final soonest = now.add(const Duration(seconds: 3)); // 지난 시각은 못 맡긴다
    DateTime at(int step) {
      final due = clock.expectedAt(step, now, live: _live).add(grace);
      return due.isAfter(soonest) ? due : soonest;
    }

    final station = stationLabel(trip.destinationName);
    final transferTo = _transferTo;
    final early = trip.destOffset - _preferences.alertStops;
    unawaited(
      _reserved.place(
        <ReservedAlert>[
          if (!_oneStopSent && early > trip.progress)
            ReservedAlert(
              ReservedKind.early,
              at(early),
              _preferences.alertStops > 1
                  ? '$station까지 약 ${_preferences.alertStops}정거장 남았어요'
                  : transferTo == null
                  ? '곧 $station이에요. 내릴 준비하세요'
                  : '곧 $station이에요. $transferTo 갈아탈 준비하세요',
            ),
          ReservedAlert(
            ReservedKind.arrival,
            at(trip.destOffset),
            transferTo == null
                ? '$station에 도착할 시간이에요. 내리세요'
                : '$station에 도착할 시간이에요. $transferTo 갈아타세요',
          ),
        ],
        _preferences,
        station: station,
      ),
    );
  }

  Future<void> _allowExact() async {
    await _reserved.requestExact();
    if (!mounted) return;
    setState(() {});
    _syncReserved();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _queryVersion++;
    _poll?.cancel();
    unawaited(_notifications.stopOngoing());
    unawaited(Alarm.stop());
    _trip?.removeListener(_tripChanged);
    _preferences.removeListener(_preferencesChanged);
    super.dispose();
  }

  void _message(String text) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));
  }

  /// 현재 역의 [RoutePlanner.destinations] 이름
  String get _boardingLabel =>
      RoutePlanner.labelOf(_trip!.boardingName, _trip!.line.apiLineName);

  /// 지금 현재 역 칸에 골라진 것 (역 + 호선)
  StationPick get _boardingPick {
    final all = StationPick.all(_boardingLabel);
    if (!_linePinned) return all;
    return StationPick(all.label, <SubwayLine>[
      for (final line in all.lines)
        if (line.apiLineName == _trip!.line.apiLineName) line,
    ]);
  }

  Future<void> _chooseStation() async {
    final selected = await _stationSheet(
      title: '지금 어느 역이에요?',
      picks: StationPick.boarding,
      stars: _Stars.line,
    );
    if (mounted && selected != null) _board(selected);
  }

  /// 📍 내 위치에서 가까운 역을 띄우고, 고르면 그 호선의 그 역으로 맞춘다.
  Future<void> _findNearby() async {
    final picked = await showModalBottomSheet<NearbyStation>(
      context: context,
      showDragHandle: true,
      isScrollControlled: true,
      builder: (context) => const _NearbySheet(),
    );
    if (!mounted || picked == null) return;
    _board(
      StationPick(
        RoutePlanner.labelOf(picked.name, picked.line.apiLineName),
        <SubwayLine>[picked.line],
      ),
    );
    _message('${picked.line.apiLineName} ${stationLabel(picked.name)}으로 맞췄어요');
  }

  /// 현재 역을 맞춘다. 호선이 하나로 정해졌으면 도착역을 골라도 그 호선을 쓴다.
  void _board(StationPick pick) {
    final name = pick.lines.first.apiLineName;
    final station = RoutePlanner.nameOn(pick.label, name)!;
    setState(() => _linePinned = !pick.auto);
    _trip!.prepareBoarding(
      // 지선(신정지선 등)에만 있는 역도 있다.
      line: SeoulSubway.all.firstWhere(
        (l) => l.apiLineName == name && l.stations.contains(station),
      ),
      station: station,
      forward: true,
    );
    _boardingChanged();
  }

  /// 호선을 직접 고르지 않았으면 도착역까지 가장 빠른 호선으로 바꾼다.
  void _resolveLine() {
    final destination = _destination;
    if (_linePinned || destination == null) return;
    final legs = RoutePlanner.best(
      station: _boardingLabel,
      destination: destination,
    );
    if (legs.isEmpty) return;
    final first = legs.first;
    if (first.line.apiLineName == _trip!.line.apiLineName) return;
    _trip!.prepareBoarding(
      line: first.line,
      station: first.from,
      forward: first.forward,
    );
  }

  /// 현재 역을 도착역과 같은 역으로 바꿨으면 도착역을 비운다.
  void _boardingChanged() {
    final trip = _trip!;
    final destination = _destination;
    if (destination != null &&
        RoutePlanner.keyOf(destination) ==
            RoutePlanner.keyOf(trip.boardingName, trip.line.apiLineName)) {
      setState(() => _destination = null);
    }
    _resolveLine();
  }

  Future<void> _chooseDestination() async {
    final trip = _trip!;
    final here = RoutePlanner.keyOf(trip.boardingName, trip.line.apiLineName);
    final selected = await _stationSheet(
      title: '어느 역에서 내려요?',
      picks: <StationPick>[
        for (final name in RoutePlanner.destinations)
          if (RoutePlanner.keyOf(name) != here) StationPick.all(name),
      ],
      stars: _Stars.station,
    );
    if (!mounted || selected == null) return;
    setState(() => _destination = selected.label);
    _resolveLine();
  }

  /// 메인 화면에서 고른 현재 역 → 도착역 경로. 아직 안 골랐으면 빈 목록.
  List<RideLeg> get _planned {
    final destination = _destination;
    if (destination == null) return const <RideLeg>[];
    final trip = _trip!;
    final key = '${trip.line.apiLineName}|${trip.boardingName}|$destination';
    if (_planKey != key) {
      _planKey = key;
      _plan = RoutePlanner.find(
        apiLineName: trip.line.apiLineName,
        station: trip.boardingName,
        destination: destination,
      );
    }
    return _plan;
  }

  /// 메인 화면의 '열차 확인하기'
  Future<void> _checkTrains() async {
    final legs = _planned;
    if (_destination == null) return _chooseDestination();
    if (legs.isEmpty) {
      _message('갈 수 있는 길을 찾지 못했어요');
      return;
    }
    if (_boardingPick.auto) {
      _openLeg(legs, 0);
      await _compareLines();
    } else {
      await _prepareLeg(legs, 0);
    }
  }

  /// 서는 호선마다 실시간 열차를 조회해 가장 먼저 도착하는 호선으로 맞춘다.
  Future<void> _compareLines({bool keep = false}) async {
    final from = _boardingPick;
    final version = ++_queryVersion;
    setState(() {
      _querying = true;
      _trackingError = null;
      if (!keep) {
        _upcoming = null;
        _pickedTrain = null;
      }
    });
    final options = await LineOption.compare(from, _destination!);
    if (!mounted || version != _queryVersion) return;
    setState(() {
      _querying = false;
      _options = options;
      _confirmedAt = DateTime.now();
    });
    if (options.isEmpty) return;
    _useOption(
      options.firstWhere(
        (o) => o.lineName == _keptLine,
        orElse: () => options.first,
      ),
    );
  }

  /// 견준 호선 중 하나를 탄다.
  void _useOption(LineOption option) {
    final trains = option.trains;
    _legs = option.legs;
    _legIndex = 0;
    _aimTrip(_leg);
    setState(() {
      _upcoming = trains;
      _pickedTrain = null;
      _trackingError = trains == null
          ? '지금은 열차 정보를 불러오지 못했어요'
          : trains.isEmpty
          ? _noTrains
          : null;
    });
  }

  /// [legs] 의 [index] 번째 구간을 탈 준비: 열차 확인 화면을 연다.
  Future<void> _prepareLeg(List<RideLeg> legs, int index) async {
    _openLeg(legs, index);
    await _findTrain();
  }

  void _openLeg(List<RideLeg> legs, int index) {
    final leg = legs[index];
    _options = const <LineOption>[];
    _keptLine = null;
    _legs = legs;
    _legIndex = index;
    _aimTrip(leg);
    setState(() {
      _step = _SetupStep.confirm;
      _tab = 0;
      _upcoming = null;
      _pickedTrain = null;
      _confirmedAt = DateTime.now();
    });
  }

  /// 여정 상태를 이 구간의 승차역·방향·하차역으로 맞춘다.
  void _aimTrip(RideLeg leg) {
    _trip!.prepareBoarding(
      line: leg.line,
      station: leg.from,
      forward: leg.forward,
    );
    _selectStop(leg.to);
  }

  /// 앞으로 설 역 중에서 [station] 을 하차역으로 고른다. 없으면 false.
  bool _selectStop(String station) {
    final trip = _trip!;
    final stop = trip
        .selectableStops()
        .where((s) => s.name == station && s.step > trip.progress)
        .firstOrNull;
    if (stop == null) return false;
    trip.selectDestinationStep(stop.step);
    return true;
  }

  RideLeg get _leg => _legs[_legIndex];

  /// 이 구간 다음에 갈아탈 구간. 마지막 구간이면 null.
  RideLeg? get _nextLeg =>
      _legIndex + 1 < _legs.length ? _legs[_legIndex + 1] : null;

  /// '5호선으로', '공항철도로'. 같은 호선의 지선이면 '1호선 다른 열차로'.
  String? get _transferTo {
    final next = _nextLeg;
    if (next == null) return null;
    final name = next.line.apiLineName;
    if (name == _leg.line.apiLineName) return '$name 다른 열차로';
    return name.endsWith('선') ? '$name으로' : '$name로';
  }

  /// 저장한 경로로 바로 출발: 열차 확인 → (하차역이 이미 골라진 채로) 알림 시작.
  Future<void> _startRoute(SavedRoute route) async {
    final line = SeoulSubway.all.where((l) => l.id == route.lineId).firstOrNull;
    var legs = const <RideLeg>[];
    if (line != null && line.stations.contains(route.boarding)) {
      final direct = RideLeg(
        line: line,
        from: route.boarding,
        to: route.destination,
        forward: route.forward,
      );
      legs = line.stations.contains(route.destination) && direct.stops > 0
          ? <RideLeg>[direct]
          : RoutePlanner.find(
              apiLineName: line.apiLineName,
              station: route.boarding,
              destination: route.destination,
            );
    }
    if (legs.isEmpty) {
      _message('${route.label} 경로를 찾지 못했어요');
      return;
    }
    _linePinned = true;
    _destination = RoutePlanner.labelOf(
      legs.last.to,
      legs.last.line.apiLineName,
    );
    await _prepareLeg(legs, 0);
  }

  /// 구간들을 처음 탄 역 → 마지막에 내릴 역 한 세트로.
  /// 갈아타는 경로의 하차역은 [RoutePlanner.destinations] 의 이름으로 남긴다.
  SavedRoute _routeOf(List<RideLeg> legs) => SavedRoute(
    lineId: legs.first.line.id,
    lineName: legs.first.line.apiLineName,
    boarding: legs.first.from,
    destination: legs.length == 1
        ? legs.first.to
        : RoutePlanner.labelOf(legs.last.to, legs.last.line.apiLineName),
    forward: legs.first.forward,
  );

  Future<void> _toggleRoute(SavedRoute route) async {
    final added = await _preferences.toggleFavoriteRoute(route);
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(
            added
                ? '${route.label} 경로를 즐겨찾기했어요'
                : '${route.label} 경로를 즐겨찾기에서 뺐어요',
          ),
          duration: const Duration(seconds: 2),
        ),
      );
  }

  bool _isFavoritePick(StationPick pick) =>
      _preferences.isFavorite(pick.favorite.line, pick.favorite.station);

  Future<void> _togglePick(StationPick pick) =>
      _toggleFavorite(pick.favorite.line, pick.favorite.station);

  /// 도착역은 호선을 가리지 않으므로 어느 호선으로 저장했든 즐겨찾기로 본다.
  List<FavoriteStation> _favoritesAt(String label) => <FavoriteStation>[
    for (final f in _preferences.favorites)
      if (StationPick.of(f)?.label == label) f,
  ];

  bool _isFavoriteStation(String label) => _favoritesAt(label).isNotEmpty;

  /// 켜면 서는 호선을 모두 묶어 저장하고, 끄면 그 역으로 저장한 것을 모두 뺀다.
  Future<void> _toggleStation(String label) async {
    final saved = _favoritesAt(label);
    if (saved.isEmpty) return _togglePick(StationPick.all(label));
    for (final f in saved) {
      await _toggleFavorite(f.line, f.station);
    }
  }

  Future<void> _toggleFavorite(String line, String station) async {
    final added = await _preferences.toggleFavorite(line, station);
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(
            added
                ? '즐겨찾기한 역은 역 고르기 창 맨 위에 보여드려요'
                : '${stationLabel(station)}을 즐겨찾기에서 뺐어요',
          ),
          duration: const Duration(seconds: 2),
        ),
      );
  }

  Future<StationPick?> _stationSheet({
    required String title,
    required List<StationPick> picks,
    _Stars stars = _Stars.none,
  }) {
    return showModalBottomSheet<StationPick>(
      context: context,
      showDragHandle: true,
      isScrollControlled: true,
      builder: (context) => _StationSheet(
        title: title,
        picks: picks,
        stars: stars,
        preferences: _preferences,
        isFavorite: stars == _Stars.station
            ? (pick) => _isFavoriteStation(pick.label)
            : _isFavoritePick,
        onToggleFavorite: stars == _Stars.station
            ? (pick) => _toggleStation(pick.label)
            : _togglePick,
      ),
    );
  }

  /// 몇 정거장 전에 알려줄지 고르는 시트.
  /// 순환선에서 반대로 도는 열차를 타고 싶을 때.
  Future<void> _reverseLeg() async {
    final reversed = _leg.reversed;
    if (reversed == null) return;
    await _prepareLeg(<RideLeg>[
      ..._legs.take(_legIndex),
      reversed,
      ..._legs.skip(_legIndex + 1),
    ], _legIndex);
  }

  /// 탑승역에 들어오는 열차 중 이 구간의 하차역까지 가는 열차를 불러온다.
  Future<void> _findTrain({bool keep = false}) async {
    final leg = _leg;
    final version = ++_queryVersion;
    setState(() {
      _querying = true;
      _trackingError = null;
      if (!keep) {
        _upcoming = null;
        _pickedTrain = null;
      }
    });
    try {
      final trains = await TrainArrivals.load(
        leg.direction,
        destination: leg.to,
      );
      if (!mounted || version != _queryVersion) return;
      setState(() {
        _upcoming = trains;
        _pickedTrain = null;
        _confirmedAt = DateTime.now();
        if (trains.isEmpty) _trackingError = _noTrains;
      });
    } catch (_) {
      if (mounted && version == _queryVersion) {
        setState(() {
          _upcoming = null;
          _pickedTrain = null;
          _trackingError = '지금은 열차 정보를 불러오지 못했어요';
        });
      }
    } finally {
      if (mounted && version == _queryVersion) {
        setState(() => _querying = false);
      }
    }
  }

  /// 다시 조회. 호선을 견주는 중이면 모두 다시 견준다.
  /// 새 정보가 올 때까지 지금 목록을 그대로 두고, 고른 열차는 번호로 다시 찾는다.
  Future<void> _reload() async {
    final picked = _pickedTrain?.trainNo;
    final keep = _upcoming?.isNotEmpty ?? false;
    await (_options.isEmpty
        ? _findTrain(keep: keep)
        : _compareLines(keep: keep));
    if (!mounted || picked == null || picked.isEmpty) return;
    final again = _upcoming?.where((t) => t.trainNo == picked).firstOrNull;
    if (again != null) setState(() => _pickedTrain = again);
  }

  String get _noTrains => '30분 안에 ${stationLabel(_leg.to)}까지 가는 열차가 없어요';

  /// '탑승했어요': 고른 열차(없으면 직접 확인)로 이 구간의 알림을 시작한다.
  /// 열차를 골랐으면 그 행선지로 노선(지선 포함)·방향을 맞추고 그 열차 번호로 추적한다.
  Future<void> _confirmTrain() async {
    if (_querying || _starting) return;
    final trip = _trip!;
    final leg = _leg;
    final direction = leg.direction;
    final picked = _pickedTrain;
    if (picked != null) {
      final line = TrainArrivals.lineFor(direction, picked.terminal);
      var forward = direction.forward;
      final bi = line.indexOf(direction.station);
      final ti = StationNames.indexOn(line, picked.terminal);
      if (!line.isLoop && bi >= 0 && ti >= 0 && ti != bi) forward = ti > bi;
      if (line.id != trip.line.id || forward != trip.forward) {
        trip.prepareBoarding(
          line: line,
          station: direction.station,
          forward: forward,
        );
      }
      if (picked.trainNo.isNotEmpty) {
        // 열차가 지금 어디 있는지 알면 거기서부터, 모르면 탑승역부터 추적한다.
        var index = line.indexOf(direction.station);
        if (SeoulRealtimeService.enabled) {
          setState(() => _querying = true);
          try {
            final positions = await livePositions(line.apiLineName);
            final here = positions
                .where((p) => p.trainNo == picked.trainNo)
                .firstOrNull;
            if (here != null &&
                StationNames.indexOn(line, here.currentStationName) >= 0) {
              index = StationNames.indexOn(line, here.currentStationName);
            }
          } catch (_) {
            // 위치를 몰라도 열차 번호로 추적은 시작한다.
          }
          if (!mounted) return;
          setState(() => _querying = false);
        }
        trip.startTrackingTrain(
          trainNo: picked.trainNo,
          currentIndex: index,
          movingForward: forward,
          preserveBoarding: true,
        );
        trip.updateTrackedPosition(index);
      }
    }
    if (!_selectStop(leg.to)) {
      // 안 가는 열차는 목록에 없다. 고르는 사이에 내릴 역을 지나간 열차다.
      _aimTrip(leg);
      _message('이미 ${stationLabel(leg.to)}을 지난 열차예요. 다시 찾아볼게요');
      setState(() => _pickedTrain = null);
      await _reload();
      return;
    }
    await _startJourney();
  }

  Future<void> _startJourney() async {
    if (_starting) return;
    // 꺼 둔 채로 처음 출발하면 켜고 가기를 권한다. 갈아탈 때마다 묻지는 않는다.
    if (!_preferences.alerts && _legIndex == 0) {
      final turnOn = await showConfirmDialog(
        context,
        title: '백그라운드 알림이 꺼져 있어요',
        message: '다른 앱을 볼 때 하차 알림이 안 와요',
        no: '그냥 출발',
        yes: '켜고 출발',
        danger: false,
      );
      if (turnOn) await _preferences.setValue('alerts', true);
    }
    if (!mounted) return;
    setState(() => _starting = true);
    if (_preferences.alerts && !_notifications.allowed) {
      await _notifications.requestPermission();
    }
    if (!mounted) return;
    // 갈아탄 뒤의 구간은 이미 남긴 경로의 일부다.
    if (_reserved.leftover != null) unawaited(_reserved.cancel(force: true));
    if (_legIndex == 0) unawaited(_preferences.addRecentRoute(_routeOf(_legs)));
    setState(() {
      _starting = false;
      _active = true;
      _banner = null;
      _oneStopSent = false;
      _arrivalSent = false;
      _heard = const <ReservedKind>{};
      _lastUpdated = _trip!.isTrackingLiveTrain ? journeyNow() : null;
    });
    // 미리 '탑승했어요' 를 눌렀으면 열차는 아직 오는 중이다. 실제 위치를 받기 전까지
    // 도착 정보의 남은 시간으로 본다.
    final eta = _pickedTrain?.seconds ?? 0;
    _fix = eta > 20 && _trip!.progress == 0
        ? (0, TrainPhase.entering, journeyNow().add(Duration(seconds: eta)))
        : (_trip!.progress, TrainPhase.stopped, journeyNow());
    _fixSeen = journeyNow();
    _nextFetch = null;
    _lostReason = null;
    _misses = 0;
    _minutes.reset();
    _arriveAt = null;
    _poll?.cancel();
    // 5초마다 남은 시간만 다시 계산하고, 서버에는 때가 됐을 때만 묻는다.
    _poll = Timer.periodic(const Duration(seconds: 5), (_) => _tick());
    unawaited(_tick());
    _tripChanged();
  }

  /// 실시간 열차를 따라가는 중인지. 열차를 안 골랐거나 정보가 끊겼으면 아니다.
  bool get _live => _trip!.isTrackingLiveTrain && _lostReason == null;

  JourneyClock? get _clock {
    final fix = _fix;
    if (fix == null) return null;
    final trip = _trip!;
    final n = trip.line.stations.length;
    int? indexAt(int step) {
      final raw = trip.boardingIndex + (trip.forward ? step : -step);
      if (trip.line.isLoop) return ((raw % n) + n) % n;
      return raw < 0 || raw >= n ? null : raw;
    }

    return JourneyClock(
      step: fix.$1,
      phase: fix.$2,
      at: fix.$3,
      destination: trip.destOffset,
      hop: (k) {
        final a = indexAt(k);
        final b = indexAt(k + 1);
        return a == null || b == null
            ? 2
            : RoutePlanner.hopMinutes(trip.line, a, b);
      },
    );
  }

  Future<void> _tick() async {
    _noteHeard();
    final due = _nextFetch;
    if (_trip!.isTrackingLiveTrain &&
        (due == null || !journeyNow().isBefore(due))) {
      await _refreshPosition();
    }
    if (!mounted || !_active) return;
    _updateClock();
    if (!_syncing) _heard = const <ReservedKind>{};
    _syncReserved();
  }

  /// 마지막으로 확인한 위치에서 지금까지 흐른 시간으로 남은 시간을 다시 센다.
  /// 실시간 정보가 없으면 위치도 시간으로 어림한다.
  void _updateClock() {
    final clock = _clock;
    if (clock == null) return;
    final trip = _trip!;
    final now = journeyNow();
    final live = _live;
    if (!live) trip.estimatePosition(clock.stepAt(now));
    if (trip.arrived) return;
    final left = clock.remaining(now, live: live);
    final arrive = now.add(Duration(seconds: (left * 60).round()));
    final shown = _arriveAt;
    // 도착 예상 시각도 1분 넘게 달라졌을 때만 바꾼다.
    if (shown == null || arrive.difference(shown).inSeconds.abs() > 60) {
      _arriveAt = arrive;
    }
    trip.updateClock(
      minutesLeft: _minutes.update(left),
      arriveAt: _arriveAt!,
      between: clock.between(now, live: live),
      trainStep: live ? clock.step : clock.stepAt(now),
      entering: clock.isEntering(now, live: live),
    );
  }

  Future<void> _refreshPosition() async {
    final trip = _trip!;
    final trainNo = trip.trackedTrainNo;
    if (!_active || trainNo == null || _syncing) return;
    _syncing = true;
    final line = trip.line;
    try {
      final positions = await livePositions(line.apiLineName);
      if (!mounted || !_active || trainNo != trip.trackedTrainNo) return;
      final position = positions.where((p) => p.trainNo == trainNo).firstOrNull;
      final at = position == null
          ? -1
          : StationNames.indexOn(line, position.currentStationName);
      if (at < 0) {
        throw const SeoulRealtimeException('추적 중인 열차가 조회되지 않아요');
      }
      _applyPosition(position!, at);
    } catch (error) {
      if (!mounted || !_active || trainNo != trip.trackedTrainNo) return;
      _nextFetch = journeyNow().add(const Duration(seconds: 10));
      // 한 번 실패한 것으로 바꾸지 않고, 이어서 두 번 실패하면 시간 기준으로 넘어간다.
      if (++_misses < 2 || _lostReason != null) return;
      final reason = error is SeoulRealtimeException
          ? '열차 정보가 끊겼어요'
          : '인터넷이 끊겼어요';
      setState(() => _lostReason = reason);
      _message('$reason. 지금부터 시간 기준으로 알려드릴게요');
      _syncOngoing();
    } finally {
      _syncing = false;
    }
  }

  /// 서버에서 받은 위치를 여정에 반영하고 다음 조회 시각을 정한다.
  void _applyPosition(RealtimePosition position, int index) {
    final trip = _trip!;
    final now = journeyNow();
    final n = trip.line.stations.length;
    var step = (index - trip.boardingIndex) * (trip.forward ? 1 : -1);
    if (trip.line.isLoop) {
      step = ((step % n) + n) % n;
      // 아직 탄 역에 들어오지 않은 열차는 한 바퀴 앞이 아니라 몇 정거장 뒤다.
      if (trip.progress == 0 && step > n ~/ 2 && step > trip.destOffset) {
        step -= n;
      }
    }
    var phase = switch (position.statusCode) {
      '0' => TrainPhase.entering,
      '2' => TrainPhase.departed,
      _ => TrainPhase.stopped,
    };
    if (position.statusCode == '3') {
      step -= 1;
      phase = TrainPhase.departed;
    }
    final resumed = _lostReason != null;
    if (step >= 0) trip.updateTrackedPosition(trip.indexAtStep(step));
    // 서버 기록이 터무니없이 오래됐거나 미래면 지금으로 친다.
    var at = position.recordedAt ?? now;
    if (at.isAfter(now)) at = now;
    if (now.difference(at) > const Duration(minutes: 5)) {
      at = now.subtract(const Duration(minutes: 5));
    }
    final old = _fix;
    final moved = old == null || old.$1 != step || old.$2 != phase;
    if (moved) _fixSeen = now;
    // 응답은 오는데 위치가 그대로면, 하염없이 기다리다 하차 알림을 놓치지 않게
    // 시간 기준으로 넘어간다. 위치가 다시 바뀌면 돌아온다.
    if (!moved && _clock!.isStuck(now, _fixSeen ?? now)) {
      const reason = '열차 위치가 멈춰 있어요';
      _misses = 0;
      _nextFetch = now.add(const Duration(seconds: 20));
      if (_lostReason == reason) return;
      setState(() => _lostReason = reason);
      _message('$reason. 지금부터 시간 기준으로 알려드릴게요');
      _syncOngoing();
      return;
    }
    // 같은 역·같은 상태면 처음 확인한 시각을 그대로 둔다.
    if (resumed || moved) {
      _fix = (step, phase, at);
    }
    if (resumed) {
      _minutes.reset();
      _arriveAt = null;
    }
    _misses = 0;
    _nextFetch = _clock!.nextCheck(
      now,
      near: trip.stopsLeft <= _preferences.alertStops + 1,
    );
    setState(() {
      _trackingError = null;
      _lostReason = null;
      _lastUpdated = now;
    });
    if (resumed) {
      _message('다시 연결됐어요. 실시간 위치로 알려드릴게요');
      _syncOngoing();
    }
  }

  /// 지금 고른 하차역의 문 방향·빠른하차 안내.
  ExitGuide get _guide => ExitGuide(
    line: _trip!.line,
    station: _trip!.destinationName,
    forward: _trip!.forward,
    express: _pickedTrain?.express,
  );

  PlatformDoor? _platformFor(ExitGuide guide) =>
      _platformKey == guide.key && guide.doors.contains(_platformDoor)
      ? _platformDoor
      : null;

  DoorSide? _sideFor(ExitGuide guide) =>
      guide.side ?? _platformFor(guide)?.side;

  Widget _exitSummary({bool flat = false}) {
    final guide = _guide;
    return ExitSummary(
      guide: guide,
      exits: exitsFor(guide, _preferences, transfers: _transfersAt(_legIndex)),
      transfer: _nextLeg != null,
      flat: flat,
      side: _sideFor(guide),
      onTap: () => _openGuide(guide),
    );
  }

  Future<void> _openGuide(ExitGuide guide) => Navigator.of(context).push<void>(
    MaterialPageRoute<void>(
      builder: (_) => BoardingGuideScreen(
        guide: guide,
        preferences: _preferences,
        boarding: _trip!.boardingName,
        platform: _platformFor(guide),
        transfers: _transfersAt(_legIndex),
        onPlatform: (door) => setState(() {
          _platformDoor = door;
          _platformKey = guide.key;
        }),
      ),
    ),
  );

  Future<void> _manualPosition() async {
    final trip = _trip!;
    final selected = await _stationSheet(
      title: '현재 역을 확인해주세요',
      picks: <StationPick>[
        for (var i = 0; i <= trip.destOffset; i++)
          StationPick(trip.stationAtStep(i), const <SubwayLine>[]),
      ],
    );
    if (!mounted || selected == null) return;
    final step = <int>[for (var i = 0; i <= trip.destOffset; i++) i]
        .firstWhere((i) => trip.stationAtStep(i) == selected.label);
    _fix = (step, TrainPhase.stopped, journeyNow());
    _minutes.reset();
    _arriveAt = null;
    trip.setManualPosition(step);
    _updateClock();
  }

  /// 지금 탄 열차는 그대로 두고 최종 도착역만 바꾼다. 어느 호선의 역이든 되고,
  /// 이 열차가 안 가는 역이면 앞으로 설 역 중 알맞은 곳에서 갈아타게 한다.
  Future<void> _changeDestination() async {
    final trip = _trip!;
    final here = RoutePlanner.keyOf(trip.currentName, trip.line.apiLineName);
    final pick = await _stationSheet(
      title: '어디로 바꿀까요?',
      picks: <StationPick>[
        for (final name in RoutePlanner.destinations)
          if (RoutePlanner.keyOf(name) != here) StationPick.all(name),
      ],
      stars: _Stars.station,
    );
    if (!mounted || !_active || pick == null) return;
    _reroute(pick.label);
  }

  /// 지금 열차에 탄 채로 [destination] 까지 가는 길로 바꾼다.
  /// [quiet] 면 이미 화면을 보고 있으므로 가까운 역이라도 곧바로 알람을 울리지 않는다.
  void _reroute(String destination, {bool quiet = false}) {
    final trip = _trip!;
    final train = _pickedTrain;
    final legs = RoutePlanner.onboard(
      riding: RideLeg(
        line: trip.line,
        from: trip.boardingName,
        to: trip.destinationName,
        forward: trip.forward,
      ),
      passed: trip.progress,
      lastStep: _lastStep,
      destination: destination,
      stopsAt: train != null && train.express
          ? (station) =>
                ExpressStops.stopsAt(trip.line, station, train.terminal)
          : null,
    );
    if (legs.isEmpty) {
      _message('이 열차로는 ${stationLabel(destination)}에 갈 수 없어요');
      return;
    }
    setState(() {
      _banner = null;
      _oneStopSent = quiet;
      _arrivalSent = false;
      _legs = <RideLeg>[..._legs.take(_legIndex), ...legs];
      _destination = destination;
    });
    _selectStop(legs.first.to);
    _minutes.reset();
    _arriveAt = null;
    _updateClock();
    final transferTo = _transferTo;
    _message(
      transferTo == null
          ? '이 열차로 ${stationLabel(destination)}까지 가요'
          : '${stationLabel(legs.first.to)}에서 $transferTo 갈아타요',
    );
  }

  /// 지금 열차가 탄 역에서 몇 정거장까지 가는지 (행선지를 모르면 노선 끝까지).
  int get _lastStep {
    final trip = _trip!;
    final terminal = _pickedTrain?.terminal;
    if (terminal == null || trip.line.isLoop) return trip.maxStep;
    final end = trip.line.stations.indexWhere(
      (s) => ExitGuide.plain(s) == ExitGuide.plain(terminal),
    );
    if (end < 0) return trip.maxStep;
    final step = (end - trip.boardingIndex) * (trip.forward ? 1 : -1);
    return step > trip.progress ? step : trip.maxStep;
  }

  /// '하차했어요': 환승역이면 다음 호선으로 이어가고, 종점이면 여정을 끝낸다.
  /// 위치가 조금 늦게 갱신돼도 내렸다고 하면 내릴 역에 온 것으로 본다.
  Future<void> _getOff() async {
    unawaited(Alarm.stop());
    _arrivalSent = true;
    _oneStopSent = true;
    _trip!.completeArrival();
    if (_nextLeg == null) {
      _finishJourney();
    } else {
      await _continueTransfer();
    }
  }

  /// 환승역에서 내렸다: 다음 호선의 열차 확인으로 이어간다.
  Future<void> _continueTransfer() async {
    _poll?.cancel();
    setState(() {
      _active = false;
      _banner = null;
      _trackingError = null;
    });
    _syncOngoing();
    await _prepareLeg(_legs, _legIndex + 1);
  }

  /// '알림 종료': 실수로 누를 수 있어 한 번 더 묻는다.
  Future<void> _confirmFinish() async {
    final yes = await showConfirmDialog(
      context,
      title: '정말 종료하시겠습니까?',
      message: '하차 알림을 더 이상 받지 않아요',
    );
    if (yes && mounted && _active) _finishJourney();
  }

  void _finishJourney() {
    _poll?.cancel();
    unawaited(Alarm.stop());
    _queryVersion++;
    setState(() {
      _destination = null;
      _linePinned = false;
      _legs = const <RideLeg>[];
      _legIndex = 0;
      _active = false;
      _banner = null;
      _step = _SetupStep.entry;
      _tab = 0;
      _pickedTrain = null;
    });
    _trip!.prepareBoarding(
      line: _trip!.line,
      station: _trip!.currentName,
      forward: _trip!.forward,
    );
  }

  /// 하차 임박 — 사용자가 고른 알림 시점(N정거장 전)부터 도착까지는
  /// 초록 바탕 전체 화면으로 알린다.
  bool get _imminent =>
      _active &&
      _tab == 0 &&
      _trip != null &&
      _trip!.stopsLeft <= _preferences.alertStops;

  @override
  Widget build(BuildContext context) {
    final t = AppTokens.of(context);
    final bool alert = _imminent;
    final bool showBanner = _banner != null && !alert;
    return PopScope(
      canPop: _tab == 0 && _step == _SetupStep.entry && !_active,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _back();
      },
      child: Scaffold(
        backgroundColor: alert ? t.brand : t.bg,
        bottomNavigationBar: Column(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            // 어느 탭을 보고 있든 한 번에 끌 수 있게 탭바 바로 위에 크게 둔다.
            const _StopAlarmBar(),
            _FloatingTabBar(
              selectedIndex: _tab,
              onSelected: (index) {
                if (_tab == 2 && !Alarm.ringing.value) unawaited(Alarm.stop());
                setState(() => _tab = index);
              },
            ),
          ],
        ),
        body: SafeArea(
          bottom: false,
          child: Column(
            children: <Widget>[
              if ((_tab == 0 && !_active && _step != _SetupStep.entry) ||
                  (_active && _tab == 0))
                Padding(
                  padding: const EdgeInsets.fromLTRB(12, 10, 20, 0),
                  child: Row(
                    children: <Widget>[
                      if (_tab == 0 && !_active && _step != _SetupStep.entry)
                        IconButton(
                          onPressed: _back,
                          tooltip: '뒤로',
                          icon: const Icon(Icons.arrow_back_ios_new, size: 19),
                          color: t.ink,
                        ),
                      const Spacer(),
                      if (_active && _tab == 0)
                        JourneyChip('알림 켜짐 · ${_preferences.alertStops}정거장 전'),
                    ],
                  ),
                )
              else
                const SizedBox(height: 28),
              if (showBanner)
                Padding(
                  padding: const EdgeInsets.fromLTRB(
                    AppTokens.s20,
                    0,
                    AppTokens.s20,
                    AppTokens.s12,
                  ),
                  child: _AlertBanner(
                    message: _banner!,
                    onClose: () => setState(() => _banner = null),
                  ),
                ),
              Expanded(
                child: _tab == 1
                    ? TransitMap(
                        key: const Key('transit-map-tab'),
                        trip: _trip!,
                        active: _active,
                      )
                    : _tab == 2
                    ? _settings()
                    : _platform(),
              ),
            ],
          ),
        ),
      ),
    );
  }

  void _back() {
    _queryVersion++;
    setState(() {
      if (_tab != 0) {
        _tab = 0;
      } else if (_step == _SetupStep.confirm) {
        _step = _SetupStep.entry;
      }
    });
  }

  Widget _platform() {
    if (_active) return _imminent ? _imminentAlert() : _journey();
    return switch (_step) {
      _SetupStep.entry => _entry(),
      _SetupStep.confirm => _confirmation(),
    };
  }

  Widget _setupPage({required Widget content, required Widget footer}) =>
      Column(
        children: <Widget>[
          Expanded(
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(
                AppTokens.gutter,
                AppTokens.s24,
                AppTokens.gutter,
                AppTokens.s24,
              ),
              child: content,
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(
              AppTokens.gutter,
              AppTokens.s12,
              AppTokens.gutter,
              AppTokens.s20,
            ),
            child: footer,
          ),
        ],
      );

  // ── 화면 1 · 현재 역 선택 ───────────────────────────────────────
  Widget _entry() {
    final t = AppTokens.of(context);
    final pick = _boardingPick;
    return _setupPage(
      content: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          if (_reserved.leftover case final left?) ...<Widget>[
            WarningBar(
              key: const Key('leftover-alarm'),
              icon: Icons.alarm,
              text:
                  '${left.station} 하차 알람이 '
                  '${left.at.hour.toString().padLeft(2, '0')}:'
                  '${left.at.minute.toString().padLeft(2, '0')}에 울려요',
              action: '끄기',
              onTap: () {
                unawaited(_reserved.cancel(force: true));
                setState(() {});
              },
            ),
            const SizedBox(height: AppTokens.s20),
          ],
          // 큰 글자는 왼쪽 여백이 있어 보여서 2 당기고, 설명은 5 들여쓴다.
          Transform.translate(
            offset: const Offset(-2, 0),
            child: const ConsumerTitle('지금 어디서 탔어요?', singleLine: true),
          ),
          const SizedBox(height: AppTokens.s8),
          Padding(
            padding: const EdgeInsets.only(left: 5),
            child: Text(
              '현재 역과 도착역만 골라주세요',
              style: AppType.body.copyWith(color: t.inkSub),
            ),
          ),
          const SizedBox(height: AppTokens.s32),
          SoftPanel(
            padding: 0,
            child: Column(
              children: <Widget>[
                AppRow(
                  key: const Key('choose-current-station'),
                  leading: _rowLabel('현재 역'),
                  title: pick.label,
                  titleStyle: AppType.stationLg,
                  titleBadge: LineDots(pick.lines),
                  // 오른쪽 아이콘을 위 ∨, 아래 빠른 출발의 별과 같은 세로줄에 맞춘다.
                  padding: const EdgeInsets.fromLTRB(
                    AppTokens.s16,
                    9,
                    AppTokens.s8,
                    9,
                  ),
                  trailing: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: <Widget>[
                      FavoriteStar(
                        key: const Key('favorite-boarding'),
                        on: _isFavoritePick(pick),
                        onPressed: () => _togglePick(pick),
                      ),
                      IconButton(
                        key: const Key('locate-station'),
                        tooltip: '내 위치로 가까운 역 찾기',
                        visualDensity: VisualDensity.compact,
                        onPressed: _findNearby,
                        icon: Icon(
                          Icons.my_location,
                          color: t.brandStrong,
                          size: 22,
                        ),
                      ),
                    ],
                  ),
                  onTap: _chooseStation,
                ),
                const RowDivider(),
                _destinationRow(),
              ],
            ),
          ),
          const SizedBox(height: AppTokens.s20),
          const SectionLabel(
            '빠른 출발',
            description: '자주 이용하는 경로를 등록해 빠르게 선택할 수 있어요',
          ),
          if (_preferences.quickTrips.isEmpty)
            MintNote(
              _preferences.useRecents
                  ? '한 번 이용한 경로가 여기에 떠요. ☆로 고정할 수 있어요'
                  : '설정에서 최근 경로 사용하기를 켜면 여기에 떠요',
              icon: Icons.star_outline,
            )
          else
            for (final quick in _preferences.quickTrips)
              Padding(
                padding: const EdgeInsets.only(bottom: AppTokens.s8),
                child: _quickTripRow(quick),
              ),
        ],
      ),
      footer: ConsumerButton(
        label: _destination == null ? '도착역 고르기' : '열차 확인하기',
        onPressed: _checkTrains,
      ),
    );
  }

  /// '현재 역' · '도착역' 을 같은 폭으로 두어 역 이름이 세로로 맞는다.
  Widget _rowLabel(String text) => SizedBox(
    width: 48,
    child: FittedBox(
      fit: BoxFit.scaleDown,
      alignment: Alignment.centerLeft,
      child: Text(
        text,
        style: AppType.caption.copyWith(color: AppTokens.of(context).inkSub),
      ),
    ),
  );

  Widget _destinationRow() {
    final t = AppTokens.of(context);
    final destination = _destination;
    final legs = _planned;
    return AppRow(
      key: const Key('choose-destination'),
      leading: _rowLabel('도착역'),
      title: destination ?? '어디서 내려요?',
      titleStyle: destination == null ? AppType.stationMd : AppType.stationLg,
      mutedTitle: destination == null,
      titleBadge: legs.isEmpty ? null : LineDots(<SubwayLine>[legs.last.line]),
      padding: legs.isEmpty
          ? const EdgeInsets.symmetric(horizontal: AppTokens.s16, vertical: 16)
          : const EdgeInsets.fromLTRB(AppTokens.s16, 9, AppTokens.s8, 9),
      trailing: legs.isEmpty
          ? Icon(Icons.expand_more, color: t.inkSub, size: 22)
          : FavoriteStar(
              key: const Key('favorite-destination'),
              on: _isFavoriteStation(destination!),
              onPressed: () => _toggleStation(destination),
            ),
      onTap: _chooseDestination,
    );
  }

  /// '신도림 1·2' 처럼 골랐을 때: 호선별 도착 시간. 맨 위가 가장 빠르고, 눌러서 바꾼다.
  Widget _optionList() {
    final t = AppTokens.of(context);
    return Column(
      key: const Key('line-options'),
      children: <Widget>[
        for (var i = 0; i < _options.length; i++)
          Padding(
            padding: EdgeInsets.only(
              bottom: i == _options.length - 1 ? 0 : AppTokens.s8,
            ),
            child: SoftPanel(
              key: ValueKey('option-${_options[i].lineName}'),
              padding: 0,
              selected: _options[i].lineName == _leg.line.apiLineName,
              child: AppRow(
                leading: LineDot(
                  _options[i].legs.first.line.badge,
                  _options[i].legs.first.line.color,
                  size: 28,
                ),
                title: '약 ${_options[i].totalMinutes.round()}분 뒤 도착',
                titleStyle: AppType.bodyStrong,
                subtitle: _optionNote(_options[i]),
                padding: const EdgeInsets.symmetric(
                  horizontal: AppTokens.s16,
                  vertical: 8,
                ),
                trailing: i == 0
                    ? Text(
                        '가장 빨라요',
                        style: AppType.captionStrong.copyWith(
                          color: t.brandStrong,
                        ),
                      )
                    : null,
                onTap: () {
                  _keptLine = _options[i].lineName;
                  _useOption(_options[i]);
                },
              ),
            ),
          ),
      ],
    );
  }

  String _optionNote(LineOption option) {
    final wait = option.waitMinutes;
    final train = option.noTrains
        ? '30분 안에 열차 없음'
        : wait == null
        ? '열차 시간 모름'
        : wait == 0
        ? '열차 곧 도착'
        : '열차 $wait분 뒤';
    final changes = option.legs.length - 1;
    return '$train · ${changes == 0 ? '환승 없음' : '환승 $changes번'}';
  }

  /// 여러 호선 중 빠른 쪽을 처음 찾는 중
  bool get _comparing =>
      _querying && _legIndex == 0 && _options.isEmpty && _boardingPick.auto;

  /// 갈아타는 구간이면 환승통로와 가까운 문들, 마지막 구간이면 null.
  /// 자료가 없는 환승역은 빈 목록: 출구 쪽 칸을 대신 알려주면 오히려 멀어진다.
  List<QuickExit>? _transfersAt(int index) {
    if (index + 1 >= _legs.length) return null;
    final next = _legs[index + 1];
    return <QuickExit>[
      for (final at in FastTransfers.between(_legs[index], next))
        QuickExit(at, '${next.line.apiLineName} 환승'),
    ];
  }

  /// 구간 아래 한 줄: '빠른환승 9-1' / '빠른하차 4-1 · 6-1' (최대 4곳).
  /// 직접 저장한 곳이 있으면 그것만.
  String? _quickNote(int index) {
    final leg = _legs[index];
    final transfers = _transfersAt(index);
    final exits = exitsFor(
      ExitGuide(line: leg.line, station: leg.to, forward: leg.forward),
      _preferences,
      transfers: transfers,
    );
    if (exits.isEmpty) return null;
    final doors = quickDoors(exits);
    return '${transfers == null ? '빠른하차' : '빠른환승'} ${doors.join(' · ')}';
  }

  /// 앞으로 남은 구간의 이동 시간과 환승 횟수 (첫 열차 기다리는 시간은 빼고)
  String _routeSummary() {
    final rest = _legs.skip(_legIndex).toList();
    final changes = rest.length - 1;
    return '이동 약 ${RoutePlanner.minutesOf(rest).round()}분 · '
        '${changes == 0 ? '환승 없음' : '환승 $changes번'}';
  }

  Widget _confirmation() {
    final t = AppTokens.of(context);
    final at = _confirmedAt ?? DateTime.now();
    final time =
        '${at.hour.toString().padLeft(2, '0')}:${at.minute.toString().padLeft(2, '0')}';
    final trains = _upcoming ?? const <UpcomingTrain>[];
    final hasTrains = trains.isNotEmpty;
    final comparing = _comparing;
    return _setupPage(
      content: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          ConsumerTitle('이 열차 맞나요?', subtitle: '현재 시각 $time'),
          const SizedBox(height: AppTokens.s24),
          if (_options.length > 1) ...<Widget>[
            _optionList(),
            const SizedBox(height: AppTokens.s24),
          ],
          // 호선을 견주는 동안에는 경로가 바뀔 수 있어 아직 보여주지 않는다.
          if (!comparing) ...<Widget>[
            SectionLabel(
              '가는 경로',
              trailing: Text(
                _routeSummary(),
                style: AppType.caption.copyWith(color: t.inkSub),
              ),
            ),
            RouteMap(
              key: const Key('route-map'),
              legs: _legs,
              current: _legIndex,
              noteOf: _quickNote,
            ),
            const SizedBox(height: AppTokens.s24),
            SectionLabel(
              '탈 열차',
              trailing: Text(
                '${_leg.line.apiLineName} · 다음 역 ${_leg.nextStation}',
                style: AppType.caption.copyWith(color: t.inkSub),
              ),
            ),
          ],
          _upcomingBox(t, trains),
          const SizedBox(height: AppTokens.s12),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: <Widget>[
              Flexible(
                child: Text(
                  hasTrains
                      ? '$time 기준 실시간 · 탈 열차를 눌러주세요'
                      : '열차에 타면 아래 버튼을 눌러주세요',
                  textAlign: TextAlign.center,
                  style: AppType.caption.copyWith(color: t.inkSub),
                ),
              ),
              if (hasTrains)
                RefreshButton(
                  key: const Key('upcoming-refresh'),
                  tooltip: '다시 조회',
                  size: 18,
                  onRefresh: _reload,
                ),
            ],
          ),
          if (!hasTrains && !_querying) ...<Widget>[
            const SizedBox(height: AppTokens.s4),
            const MintNote('정보가 없을 땐 현재 역을 직접 바꿔주세요', icon: Icons.info_outline),
          ],
        ],
      ),
      footer: Column(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          ConsumerButton(
            label: hasTrains && _pickedTrain == null ? '탈 열차를 골라주세요' : '탑승했어요',
            busy: _querying || _starting,
            onPressed: hasTrains && _pickedTrain == null ? null : _confirmTrain,
          ),
          if (_leg.reversed != null) ...<Widget>[
            const SizedBox(height: AppTokens.s8),
            ConsumerSecondaryButton(
              label: '반대 방향으로 탈래요',
              onPressed: _querying ? null : _reverseLeg,
            ),
          ],
        ],
      ),
    );
  }

  /// '이 열차 맞나요?' 카드 안쪽: 들어오는 열차 목록 / 불러오는 중 / 못 불러옴.
  Widget _upcomingBox(AppTokens t, List<UpcomingTrain> trains) {
    final direction = _leg.direction;
    Widget box(Widget child) => Container(
      key: const Key('upcoming-box'),
      padding: const EdgeInsets.all(AppTokens.s8),
      decoration: BoxDecoration(
        color: t.surfaceAlt,
        borderRadius: BorderRadius.circular(AppTokens.rField),
      ),
      child: child,
    );
    if (_querying && _upcoming == null) {
      return box(
        Padding(
          padding: const EdgeInsets.symmetric(vertical: AppTokens.s24),
          child: Column(
            children: <Widget>[
              SizedBox(
                width: 22,
                height: 22,
                child: CircularProgressIndicator(
                  strokeWidth: 2.4,
                  color: t.brand,
                ),
              ),
              const SizedBox(height: AppTokens.s12),
              Text(
                _comparing ? '가장 빨리 도착하는 호선을 찾고 있어요' : '들어오는 열차를 찾고 있어요',
                style: AppType.caption.copyWith(color: t.inkSub),
              ),
            ],
          ),
        ),
      );
    }
    if (trains.isEmpty) {
      return box(
        Padding(
          padding: const EdgeInsets.symmetric(vertical: AppTokens.s16),
          child: Column(
            children: <Widget>[
              Text(
                _trackingError ?? _noTrains,
                textAlign: TextAlign.center,
                style: AppType.body.copyWith(color: t.inkSub),
              ),
              TextButton(
                onPressed: _querying ? null : _reload,
                child: const Text('다시 조회'),
              ),
            ],
          ),
        ),
      );
    }
    return box(
      Column(
        children: <Widget>[
          for (var i = 0; i < trains.length; i++)
            Padding(
              padding: EdgeInsets.only(
                bottom: i == trains.length - 1 ? 0 : AppTokens.s8,
              ),
              child: _UpcomingTrainRow(
                key: ValueKey('upcoming-$i'),
                from: direction.station,
                train: trains[i],
                first: i == trains.indexWhere((t) => !t.departed),
                selected: identical(_pickedTrain, trains[i]),
                onTap: () => setState(() => _pickedTrain = trains[i]),
              ),
            ),
        ],
      ),
    );
  }

  // ── 화면 2 · 승강장 현황 ────────────────────────────────────────
  Widget _journey() {
    final trip = _trip!;
    final t = AppTokens.of(context);
    return RefreshIndicator(
      onRefresh: () {
        _nextFetch = null;
        return _tick();
      },
      color: t.brand,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(
          AppTokens.gutter,
          AppTokens.s8,
          AppTokens.gutter,
          AppTokens.s32,
        ),
        children: <Widget>[
          if (!_backgroundReady) ...<Widget>[
            WarningBar(
              key: const Key('background-off'),
              text: '지금은 다른 앱을 보면 하차 알림이 안 와요',
              action: '켜기',
              onTap: _enableBackground,
            ),
            const SizedBox(height: AppTokens.s12),
          ] else if (!_reserved.exact) ...<Widget>[
            WarningBar(
              key: const Key('exact-off'),
              icon: Icons.alarm_off,
              text: '앱이 종료되면 하차 알람이 늦을 수 있어요',
              action: '허용',
              onTap: _allowExact,
            ),
            const SizedBox(height: AppTokens.s12),
          ],
          JourneyMap(
            key: const Key('journey-map'),
            trip: trip,
            legs: _legs,
            current: _legIndex,
            where: trip.whereLabel,
            title: '${stationLabel(trip.destinationName)}까지',
            subtitle: _nextLeg == null
                ? '${trip.destinationEta} 도착 예상'
                : '$_transferTo 갈아타요 · ${trip.destinationEta} 도착',
            exit: _exitSummary(flat: true),
            noteOf: _quickNote,
            footer: Row(
              children: <Widget>[
                Expanded(
                  child: Text(
                    _lostReason != null
                        ? '$_lostReason · 시간 기준으로 안내 중'
                        : trip.isTrackingLiveTrain
                        ? _lastUpdated == null
                              ? '위치를 확인하고 있어요'
                              : '실시간 갱신 중 · 열차 ${trip.trackedTrainNo}'
                        : trip.isEstimated
                        ? '시간으로 어림한 위치예요'
                        : '직접 확인 중이에요',
                    style: AppType.caption.copyWith(color: t.inkSub),
                  ),
                ),
                if (trip.isTrackingLiveTrain)
                  RefreshButton(
                    tooltip: '위치 새로고침',
                    onRefresh: () {
                      _nextFetch = null;
                      return _tick();
                    },
                  )
                else
                  TextButton(
                    onPressed: _manualPosition,
                    child: const Text('현재 역 수정'),
                  ),
              ],
            ),
          ),
          if (_trackingError != null) ...<Widget>[
            const SizedBox(height: AppTokens.s4),
            Text(
              _trackingError!,
              style: AppType.caption.copyWith(color: t.inkSub),
            ),
          ],
          const SizedBox(height: AppTokens.s12),
          ConsumerSecondaryButton(
            label: '도착역 바꾸기',
            danger: true,
            onPressed: _changeDestination,
          ),
          const SizedBox(height: AppTokens.s8),
          ConsumerSecondaryButton(
            label: '알림 종료',
            danger: true,
            onPressed: _confirmFinish,
          ),
        ],
      ),
    );
  }

  /// 열차가 내릴 역을 지났는데 '하차했어요' 를 안 눌렀을 때.
  /// 내리고 깜빡한 것인지 못 내린 것인지 앱은 알 수 없으므로 물어본다.
  Widget _askGotOff() {
    final trip = _trip!;
    final t = AppTokens.of(context);
    return ListView(
      padding: const EdgeInsets.fromLTRB(
        AppTokens.gutter,
        AppTokens.s12,
        AppTokens.gutter,
        AppTokens.s24,
      ),
      children: <Widget>[
        Text(
          '${stationLabel(trip.destinationName)}에서',
          style: AppType.display.copyWith(color: t.onBrand),
        ),
        Text('내리셨나요?', style: AppType.display.copyWith(color: t.onBrand)),
        const SizedBox(height: AppTokens.s12),
        Text(
          '열차는 지금 ${stationLabel(trip.currentName)}이에요',
          style: AppType.body.copyWith(color: t.onBrandSub),
        ),
        const SizedBox(height: AppTokens.s32),
        _OnBrandButton(label: '네, 하차했어요', onPressed: _getOff),
        const SizedBox(height: AppTokens.s8),
        _OnBrandButton(
          label: '아직 타고 있어요',
          outlined: true,
          onPressed: _stillOnboard,
        ),
      ],
    );
  }

  /// 못 내리고 지나쳤다: 지금 열차 위치에서 원래 도착역까지 다시 안내한다.
  void _stillOnboard() {
    unawaited(Alarm.stop());
    final destination = _destination;
    if (destination != null) _reroute(destination, quiet: true);
  }

  // ── 화면 3 · 하차 임박 ──────────────────────────────────────────
  Widget _imminentAlert() {
    final trip = _trip!;
    if (trip.passedStop) return _askGotOff();
    final t = AppTokens.of(context);
    final bool arrived = trip.arrived;
    final int left = trip.stopsLeft;
    final next = _nextLeg;
    return ListView(
      padding: const EdgeInsets.fromLTRB(
        AppTokens.gutter,
        AppTokens.s12,
        AppTokens.gutter,
        AppTokens.s24,
      ),
      children: <Widget>[
        Text(
          arrived
              ? next == null
                    ? '도착했어요'
                    : '환승역이에요'
              : left == 1
              ? '한 정거장 전이에요'
              : '$left정거장 남았어요',
          style: AppType.bodyStrong.copyWith(color: t.onBrandSub, fontSize: 18),
        ),
        const SizedBox(height: AppTokens.s4),
        Text(
          arrived
              ? next == null
                    ? '여기서 내리면 돼요'
                    : '여기서 갈아타요'
              : left == 1
              ? next == null
                    ? '다음 역에서 내려요'
                    : '다음 역에서 갈아타요'
              : '내릴 준비하세요',
          style: AppType.display.copyWith(color: t.onBrand),
        ),
        const SizedBox(height: AppTokens.s24),
        FittedBox(
          fit: BoxFit.scaleDown,
          alignment: Alignment.centerLeft,
          child: Text(
            trip.destinationName,
            maxLines: 1,
            style: AppType.stationHuge.copyWith(color: t.onBrand),
          ),
        ),
        const SizedBox(height: AppTokens.s24),
        Container(
          padding: const EdgeInsets.all(AppTokens.s20),
          decoration: BoxDecoration(
            color: t.brandDeep,
            borderRadius: BorderRadius.circular(AppTokens.rCard),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Row(
                children: <Widget>[
                  LineDot(trip.line.badge, trip.line.color, size: 26),
                  const SizedBox(width: AppTokens.s8),
                  Expanded(
                    child: Text(
                      '현재 ${trip.currentName}',
                      style: AppType.bodyStrong.copyWith(color: t.onBrand),
                    ),
                  ),
                  // 실시간 열차가 아니면 역이 바뀐 걸 직접 알려줘야 한다.
                  if (!trip.isTrackingLiveTrain && !arrived)
                    TextButton(
                      onPressed: _manualPosition,
                      style: TextButton.styleFrom(
                        foregroundColor: t.onBrandSub,
                        visualDensity: VisualDensity.compact,
                      ),
                      child: const Text('현재 역 수정'),
                    ),
                ],
              ),
              const SizedBox(height: AppTokens.s12),
              Text(
                arrived
                    ? '${trip.destinationEta} 도착'
                    : '${trip.destinationEta} 도착 예상 · 남은 ${trip.stopsLeft}정거장',
                style: AppType.caption.copyWith(
                  color: t.onBrandSub,
                  fontSize: 15,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: AppTokens.s12),
        _exitSummary(),
        const SizedBox(height: AppTokens.s24),
        _OnBrandButton(label: '하차했어요', onPressed: _getOff),
      ],
    );
  }

  /// 메인 화면 '빠른 출발' 한 줄. 호선은 배지로, 즐겨찾기는 ★(최근은 ☆)로만 알린다.
  Widget _quickTripRow(QuickTrip quick) {
    final t = AppTokens.of(context);
    final route = quick.route;
    final line = SeoulSubway.all.where((l) => l.id == route.lineId).firstOrNull;
    final leading = line == null
        ? null
        : LineDot(line.badge, line.color, size: 28);
    const starPadding = EdgeInsets.fromLTRB(AppTokens.s16, 6, AppTokens.s8, 6);
    return SoftPanel(
      key: ValueKey('quick-${route.boarding}-${route.destination}'),
      padding: 0,
      tint: quick.favorite ? null : (line?.color ?? t.brand),
      child: AppRow(
        leading: leading,
        title: route.label,
        titleStyle: AppType.bodyStrong,
        padding: starPadding,
        trailing: FavoriteStar(
          on: quick.favorite,
          onPressed: () => _toggleRoute(route),
        ),
        onTap: () => _startRoute(route),
      ),
    );
  }

  // ── 화면 4 · 설정 ──────────────────────────────────────────────
  Widget _settings() {
    final t = AppTokens.of(context);
    final note = AppType.caption.copyWith(color: t.inkSub);
    return ListView(
      padding: const EdgeInsets.fromLTRB(
        AppTokens.gutter,
        AppTokens.s8,
        AppTokens.gutter,
        AppTokens.s32,
      ),
      children: <Widget>[
        const ConsumerTitle('설정'),
        const SizedBox(height: AppTokens.s20),
        const SectionLabel('화면'),
        _ThemeSelector(
          dark: _preferences.darkMode,
          onChanged: _preferences.setDarkMode,
        ),
        const SizedBox(height: AppTokens.s20),
        const SectionLabel('하차 알림'),
        SoftPanel(
          padding: AppTokens.s4,
          child: Column(
            children: <Widget>[
              AppSwitchRow(
                title: '백그라운드 알림 허용 (권장)',
                subtitle: !_preferences.alerts
                    ? '지금은 앱을 보고 있을 때만 알려드려요'
                    : _notifications.allowed
                    ? null
                    : '아래 알림 권한도 허용해야 울려요',
                value: _preferences.alerts,
                onChanged: _setBackgroundAlerts,
              ),
              const RowDivider(),
              AppSwitchRow(
                title: '소리',
                value: _preferences.sound,
                onChanged: (value) => _preferences.setValue('sound', value),
              ),
              const RowDivider(),
              AppSwitchRow(
                title: '진동',
                value: _preferences.vibration,
                onChanged: (value) => _preferences.setValue('vibration', value),
              ),
            ],
          ),
        ),
        const SizedBox(height: AppTokens.s20),
        SectionLabel(
          '알림 시점',
          trailing: Text(
            '도착역 ${_preferences.alertStops}정거장 전',
            style: AppType.captionStrong.copyWith(color: t.brandStrong),
          ),
        ),
        AlertStopsSelector(
          value: _preferences.alertStops,
          onChanged: _preferences.setAlertStops,
        ),
        const SizedBox(height: AppTokens.s8),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 2),
          child: Text(
            '내리거나 갈아탈 역 ${_preferences.alertStops}정거장 전과 도착했을 때 알려드려요',
            style: note,
          ),
        ),
        const SizedBox(height: AppTokens.s20),
        _AlarmSettings(preferences: _preferences),
        const SizedBox(height: AppTokens.s20),
        const SectionLabel('빠른 출발'),
        SoftPanel(
          padding: AppTokens.s4,
          child: AppSwitchRow(
            key: const Key('use-recents'),
            title: '최근 경로 사용하기',
            value: _preferences.useRecents,
            onChanged: _preferences.setUseRecents,
          ),
        ),
        const SizedBox(height: AppTokens.s20),
        const SectionLabel('권한'),
        SoftPanel(
          padding: AppTokens.s4,
          child: Column(
            children: <Widget>[
              AppRow(
                leading: Icon(
                  Icons.notifications_none,
                  color: t.brandStrong,
                  size: 22,
                ),
                title: '알림 권한',
                titleStyle: AppType.bodyStrong,
                padding: const EdgeInsets.symmetric(
                  horizontal: AppTokens.s16,
                  vertical: 11,
                ),
                trailing: Text(
                  _notifications.allowed
                      ? '허용됨'
                      : _notifications.supported
                      ? '허용하기'
                      : '앱 내 알림',
                  style: AppType.captionStrong.copyWith(color: t.brandStrong),
                ),
                onTap: () async {
                  final allowed = await _notifications.requestPermission();
                  if (!mounted) return;
                  setState(() {});
                  if (!allowed) _message('기기 설정에서 이 앱의 알림 권한을 확인해주세요.');
                },
              ),
              const RowDivider(),
              AppRow(
                leading: Icon(
                  Icons.location_on_outlined,
                  color: t.inkSub,
                  size: 22,
                ),
                title: '기기 위치 권한',
                titleStyle: AppType.bodyStrong,
                padding: const EdgeInsets.symmetric(
                  horizontal: AppTokens.s16,
                  vertical: 11,
                ),
                trailing: Text('역 찾을 때만', style: note),
              ),
            ],
          ),
        ),
        const SizedBox(height: AppTokens.s20),
        ConsumerSecondaryButton(
          label: '기기 알림 설정 열기',
          onPressed: () async {
            final opened = await _notifications.openSettings();
            if (!opened) _message('브라우저 주소창의 사이트 설정에서 알림 권한을 바꿀 수 있어요.');
          },
        ),
      ],
    );
  }
}

/// 알람이 울리는 동안 탭바 위에 뜨는 큰 '알람 끄기' 버튼.
class _StopAlarmBar extends StatelessWidget {
  const _StopAlarmBar();

  @override
  Widget build(BuildContext context) => ValueListenableBuilder<bool>(
    valueListenable: Alarm.ringing,
    builder: (context, ringing, _) => !ringing
        ? const SizedBox.shrink()
        : Padding(
            padding: const EdgeInsets.fromLTRB(
              AppTokens.gutter,
              0,
              AppTokens.gutter,
              AppTokens.s12,
            ),
            child: SizedBox(
              width: double.infinity,
              height: 64,
              child: FilledButton.icon(
                key: const Key('stop-alarm'),
                onPressed: Alarm.stop,
                style: FilledButton.styleFrom(
                  backgroundColor: dangerTextColor(AppTokens.light),
                  foregroundColor: Colors.white,
                  elevation: 0,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(AppTokens.rButton),
                  ),
                  textStyle: AppType.button,
                ),
                icon: const Icon(Icons.alarm_off, size: 24),
                label: const Text('알람 끄기'),
              ),
            ),
          ),
  );
}

/// 설정: 알람음 고르기와 알람 크기. 고르거나 크기를 바꾸면 바로 들려준다.
class _AlarmSettings extends StatefulWidget {
  const _AlarmSettings({required this.preferences});
  final AppPreferences preferences;

  @override
  State<_AlarmSettings> createState() => _AlarmSettingsState();
}

class _AlarmSettingsState extends State<_AlarmSettings> {
  /// 손잡이를 끄는 동안의 값. 손을 떼면 저장한다.
  double? _dragging;

  Future<void> _preview(AlarmSound sound, double volume) async {
    if (volume == 0) {
      await Alarm.stop();
      return;
    }
    final result = await Alarm.preview(sound, volume);
    if (result == AlarmResult.playing || !mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(
            result == AlarmResult.muted
                ? '휴대폰이 무음·진동 모드예요. 소리 없이 진동만 울려요'
                : '소리를 재생하지 못했어요. 앱을 완전히 종료한 뒤 다시 실행해주세요',
          ),
        ),
      );
  }

  @override
  Widget build(BuildContext context) {
    final t = AppTokens.of(context);
    final prefs = widget.preferences;
    final enabled = prefs.sound;
    final volume = _dragging ?? prefs.alarmVolume;
    return IgnorePointer(
      ignoring: !enabled,
      child: Opacity(
        opacity: enabled ? 1 : 0.45,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            const SectionLabel('알람음'),
            SoftPanel(
              padding: AppTokens.s4,
              child: Column(
                children: <Widget>[
                  for (final sound in AlarmSound.values) ...<Widget>[
                    if (sound.index > 0) const RowDivider(),
                    AppRow(
                      key: ValueKey('alarm-${sound.name}'),
                      title: sound.label,
                      titleStyle: AppType.bodyStrong,
                      padding: const EdgeInsets.symmetric(
                        horizontal: AppTokens.s16,
                        vertical: 11,
                      ),
                      trailing: SelectDot(selected: sound == prefs.alarmSound),
                      onTap: () {
                        unawaited(prefs.setAlarmSound(sound));
                        unawaited(_preview(sound, prefs.alarmVolume));
                      },
                    ),
                  ],
                ],
              ),
            ),
            const SizedBox(height: AppTokens.s8),
            SoftPanel(
              padding: AppTokens.s4,
              child: AppSwitchRow(
                key: const Key('alarm-keep'),
                title: '알람 계속 울리기',
                subtitle: defaultTargetPlatform == TargetPlatform.iOS
                    ? '직접 꺼야 멈춰요. iOS 26부터는 앱을 나가 있으면 무음 모드에서도 울려요.'
                    : '사용자가 직접 알람을 해제해야 꺼져요.',
                value: prefs.alarmKeep,
                onChanged: (value) => prefs.setValue('alarmKeep', value),
              ),
            ),
            const SizedBox(height: AppTokens.s20),
            SectionLabel(
              '알람 크기',
              trailing: Text(
                '${(volume * 100).round()}%',
                style: AppType.captionStrong.copyWith(color: t.brandStrong),
              ),
            ),
            SoftPanel(
              padding: 2,
              child: Row(
                children: <Widget>[
                  const SizedBox(width: AppTokens.s8),
                  Icon(
                    volume == 0 ? Icons.volume_off : Icons.volume_down,
                    color: t.inkSub,
                    size: 22,
                  ),
                  Expanded(
                    child: Slider(
                      key: const Key('alarm-volume'),
                      value: volume,
                      divisions: 10,
                      activeColor: t.brand,
                      inactiveColor: t.surfaceAlt,
                      semanticFormatterCallback: (v) =>
                          '${(v * 100).round()}퍼센트',
                      onChanged: (v) => setState(() => _dragging = v),
                      onChangeEnd: (v) {
                        setState(() => _dragging = null);
                        unawaited(prefs.setAlarmVolume(v));
                        unawaited(_preview(prefs.alarmSound, v));
                      },
                    ),
                  ),
                  Icon(Icons.volume_up, color: t.inkSub, size: 22),
                  const SizedBox(width: AppTokens.s8),
                ],
              ),
            ),
            const SizedBox(height: AppTokens.s8),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 2),
              child: Text(
                '휴대폰이 무음 모드인지 확인해주세요.',
                style: AppType.caption.copyWith(color: t.inkSub),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// 들어오는 열차 한 줄: '인천 방면 (급)' · '신도림 → 인천' · '6분 후 도착'
class _UpcomingTrainRow extends StatelessWidget {
  const _UpcomingTrainRow({
    super.key,
    required this.from,
    required this.train,
    required this.first,
    required this.selected,
    required this.onTap,
  });

  final String from;
  final UpcomingTrain train;
  final bool first;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final t = AppTokens.of(context);
    return Semantics(
      button: true,
      selected: selected,
      child: Material(
        color: t.surface,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(14),
          side: BorderSide(
            color: selected ? t.brand : t.border,
            width: selected ? 1.6 : t.borderWidth,
          ),
        ),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(14),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(14, 12, 12, 12),
            child: Row(
              children: <Widget>[
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Wrap(
                        spacing: 6,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: <Widget>[
                          Text(
                            '${train.terminal} 방면',
                            style: AppType.bodyStrong.copyWith(color: t.ink),
                          ),
                          if (train.express)
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 6,
                                vertical: 1,
                              ),
                              decoration: BoxDecoration(
                                color: const Color(0xFFD32C45),
                                borderRadius: BorderRadius.circular(6),
                              ),
                              child: Text(
                                '급행',
                                style: AppType.chip.copyWith(
                                  color: Colors.white,
                                  fontSize: 11,
                                ),
                              ),
                            ),
                          if (first)
                            Text(
                              '가장 먼저 와요',
                              style: AppType.caption.copyWith(
                                color: t.brandStrong,
                                fontSize: 12,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                        ],
                      ),
                      const SizedBox(height: 2),
                      Text(
                        '$from → ${train.terminal}',
                        style: AppType.caption.copyWith(color: t.inkSub),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: AppTokens.s8),
                Text(
                  train.etaLabel,
                  style: AppType.bodyStrong.copyWith(
                    color: t.brandStrong,
                    fontSize: 15,
                  ),
                ),
                const SizedBox(width: AppTokens.s8),
                SelectDot(selected: selected, size: 22),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// 내 위치 근처 역 목록 시트.
class _NearbySheet extends StatefulWidget {
  const _NearbySheet();

  @override
  State<_NearbySheet> createState() => _NearbySheetState();
}

class _NearbySheetState extends State<_NearbySheet> {
  late Future<LocateResult> _result = DeviceLocation.locate();

  void _retry() => setState(() => _result = DeviceLocation.locate());

  @override
  Widget build(BuildContext context) {
    final t = AppTokens.of(context);
    return SafeArea(
      child: SizedBox(
        height: MediaQuery.sizeOf(context).height * 0.6,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(
            AppTokens.s24,
            0,
            AppTokens.s24,
            AppTokens.s16,
          ),
          child: FutureBuilder<LocateResult>(
            future: _result,
            builder: (context, snapshot) {
              final result = snapshot.data;
              final Widget body;
              if (result == null) {
                body = Center(
                  key: const Key('nearby-loading'),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: <Widget>[
                      CircularProgressIndicator(color: t.brand),
                      const SizedBox(height: AppTokens.s16),
                      Text(
                        '지금 위치를 확인하고 있어요',
                        style: AppType.body.copyWith(color: t.inkSub),
                      ),
                    ],
                  ),
                );
              } else if (result.failure != null) {
                body = _failure(t, result.failure!);
              } else {
                final (lat, lng) = result.position!;
                body = _list(t, NearbyStations.around(lat, lng));
              }
              return Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: <Widget>[
                  const ConsumerTitle('가까운 역', subtitle: '지금 있는 곳에서 가까운 순서예요'),
                  const SizedBox(height: AppTokens.s16),
                  Expanded(child: body),
                ],
              );
            },
          ),
        ),
      ),
    );
  }

  Widget _list(AppTokens t, List<NearbyStation> stations) {
    if (stations.isEmpty) {
      return Center(
        child: Text(
          '가까운 역을 찾지 못했어요',
          style: AppType.body.copyWith(color: t.inkSub),
        ),
      );
    }
    final far = stations.first.meters > 2500;
    return ListView(
      children: <Widget>[
        if (far)
          const Padding(
            padding: EdgeInsets.only(bottom: AppTokens.s12),
            child: MintNote(
              '근처 2.5km 안에는 역이 없어요. 그래도 가장 가까운 역을 보여드려요.',
              icon: Icons.info_outline,
            ),
          ),
        for (final s in stations)
          Padding(
            padding: const EdgeInsets.only(bottom: AppTokens.s8),
            child: SoftPanel(
              key: ValueKey('nearby-${s.line.apiLineName}-${s.name}'),
              padding: 0,
              child: AppRow(
                leading: LineDot(s.line.badge, s.line.color, size: 30),
                title: s.name,
                titleStyle: AppType.stationMd,
                subtitle: '${s.line.apiLineName} · ${s.walkLabel}',
                trailing: Text(
                  s.distanceLabel,
                  style: AppType.captionStrong.copyWith(color: t.brandStrong),
                ),
                onTap: () => Navigator.pop(context, s),
              ),
            ),
          ),
      ],
    );
  }

  Widget _failure(AppTokens t, LocateFailure failure) {
    final (message, canOpen) = switch (failure) {
      LocateFailure.serviceOff => ('기기의 위치 기능이 꺼져 있어요.', true),
      LocateFailure.denied => ('위치 권한을 허용하면 가까운 역을 찾아드려요.', false),
      LocateFailure.deniedForever => (
        '위치 권한이 꺼져 있어요. 설정에서 이 앱의 위치 권한을 허용해주세요.',
        true,
      ),
      LocateFailure.unavailable => (
        '지금은 위치를 확인하지 못했어요. 잠시 후 다시 시도하거나 역을 직접 골라주세요.',
        false,
      ),
    };
    return Column(
      key: const Key('nearby-failure'),
      mainAxisAlignment: MainAxisAlignment.center,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        Icon(Icons.location_off_outlined, size: 40, color: t.inkMuted),
        const SizedBox(height: AppTokens.s12),
        Text(
          message,
          textAlign: TextAlign.center,
          style: AppType.body.copyWith(color: t.inkSub),
        ),
        const SizedBox(height: AppTokens.s20),
        if (canOpen)
          ConsumerSecondaryButton(
            label: '설정 열기',
            onPressed: () => DeviceLocation.openSettings(failure),
          ),
        const SizedBox(height: AppTokens.s8),
        ConsumerButton(label: '다시 찾기', onPressed: _retry),
      ],
    );
  }
}

/// 다크 / 라이트 화면 고르기.
class _ThemeSelector extends StatelessWidget {
  const _ThemeSelector({required this.dark, required this.onChanged});
  final bool dark;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    final t = AppTokens.of(context);
    Widget option(bool value, String label, IconData icon) {
      final on = dark == value;
      return Expanded(
        child: Semantics(
          button: true,
          selected: on,
          child: InkWell(
            key: Key(value ? 'theme-dark' : 'theme-light'),
            onTap: () => onChanged(value),
            borderRadius: BorderRadius.circular(12),
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 160),
              height: 44,
              decoration: BoxDecoration(
                color: on ? t.brand : Colors.transparent,
                borderRadius: BorderRadius.circular(12),
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: <Widget>[
                  Icon(icon, size: 18, color: on ? t.onBrand : t.inkSub),
                  const SizedBox(width: 6),
                  Text(
                    label,
                    style: AppType.bodyStrong.copyWith(
                      color: on ? t.onBrand : t.ink,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      );
    }

    return Container(
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: t.surfaceAlt,
        borderRadius: BorderRadius.circular(AppTokens.rField),
        border: Border.all(color: t.border, width: t.borderWidth),
      ),
      child: Row(
        children: <Widget>[
          option(false, '라이트', Icons.light_mode_outlined),
          option(true, '다크', Icons.dark_mode_outlined),
        ],
      ),
    );
  }
}

/// 초록 바탕 위에 놓는 흰 버튼.
class _OnBrandButton extends StatelessWidget {
  const _OnBrandButton({
    required this.label,
    required this.onPressed,
    this.outlined = false,
  });

  final String label;
  final VoidCallback? onPressed;

  /// 주 버튼 아래의 보조 버튼: 바탕 없이 테두리만.
  final bool outlined;

  @override
  Widget build(BuildContext context) {
    final t = AppTokens.of(context);
    return SizedBox(
      width: double.infinity,
      height: AppTokens.buttonHeight,
      child: FilledButton(
        onPressed: onPressed,
        style: FilledButton.styleFrom(
          backgroundColor: outlined ? Colors.transparent : t.surface,
          foregroundColor: outlined ? t.onBrand : t.brandStrong,
          elevation: 0,
          shape: RoundedRectangleBorder(
            side: outlined
                ? BorderSide(color: t.onBrandSub, width: t.borderWidth)
                : BorderSide.none,
            borderRadius: BorderRadius.circular(AppTokens.rButton),
          ),
          textStyle: AppType.button,
        ),
        child: Text(label),
      ),
    );
  }
}

/// 하차 알림이 울렸을 때 화면 위에 뜨는 띠. ListTile 대신 직접 만든 Row.
class _AlertBanner extends StatelessWidget {
  const _AlertBanner({required this.message, required this.onClose});

  final String message;
  final VoidCallback onClose;

  @override
  Widget build(BuildContext context) {
    final t = AppTokens.of(context);
    return Container(
      padding: const EdgeInsets.fromLTRB(AppTokens.s16, 12, AppTokens.s8, 12),
      decoration: BoxDecoration(
        color: t.brandSoft,
        borderRadius: BorderRadius.circular(AppTokens.rCard),
      ),
      child: Row(
        children: <Widget>[
          SizedBox(
            width: 32,
            height: 32,
            child: Image.asset('assets/logo_transparent.png'),
          ),
          const SizedBox(width: AppTokens.s12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                Text(
                  message,
                  style: AppType.bodyStrong.copyWith(
                    color: t.inkOnTint,
                    fontSize: 15,
                  ),
                ),
                Text(
                  '현재 역을 확인해주세요.',
                  style: AppType.caption.copyWith(color: t.inkSub),
                ),
              ],
            ),
          ),
          IconButton(
            tooltip: '알림 닫기',
            onPressed: onClose,
            icon: Icon(Icons.close, size: 18, color: t.inkSub),
          ),
        ],
      ),
    );
  }
}

class _StationSheet extends StatefulWidget {
  const _StationSheet({
    required this.title,
    required this.picks,
    required this.preferences,
    required this.isFavorite,
    required this.onToggleFavorite,
    this.stars = _Stars.none,
  });
  final String title;
  final List<StationPick> picks;
  final AppPreferences preferences;
  final bool Function(StationPick pick) isFavorite;
  final Future<void> Function(StationPick pick) onToggleFavorite;

  /// 줄마다 즐겨찾기 ☆ 를 붙인다 (현재 역 고르기).
  final _Stars stars;
  @override
  State<_StationSheet> createState() => _StationSheetState();
}

class _StationSheetState extends State<_StationSheet> {
  final _search = TextEditingController();
  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: widget.preferences,
    builder: (context, _) => _build(context),
  );

  /// 목록 맨 위에 올릴 즐겨찾기한 역
  Set<StationPick> get _favorites => <StationPick>{
    if (widget.stars != _Stars.none)
      for (final pick in widget.picks)
        if (widget.isFavorite(pick)) pick,
  };

  Widget _build(BuildContext context) {
    final t = AppTokens.of(context);
    return SafeArea(
      child: Padding(
        padding: EdgeInsets.only(
          bottom: MediaQuery.viewInsetsOf(context).bottom,
        ),
        child: SizedBox(
          height: MediaQuery.sizeOf(context).height * pickerSheetHeight,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Padding(
                padding: const EdgeInsets.fromLTRB(
                  AppTokens.gutter,
                  0,
                  AppTokens.gutter,
                  AppTokens.s16,
                ),
                child: ConsumerTitle(
                  widget.title,
                  singleLine: true,
                  fontSize: pickerSheetTitleSize,
                ),
              ),
              Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: AppTokens.gutter,
                ),
                child: TextField(
                  key: const Key('station-search'),
                  controller: _search,
                  style: AppType.body.copyWith(color: t.ink),
                  // 글자마다 입력창을 다시 그리지 않는다 (한글 조합이 끊기지 않게).
                  decoration: InputDecoration(
                    hintText: '역 이름 · 초성(ㅅㄱ) · 영어(singil)',
                    prefixIcon: Icon(Icons.search, color: t.inkSub, size: 22),
                  ),
                ),
              ),
              Expanded(
                child: ValueListenableBuilder<TextEditingValue>(
                  valueListenable: _search,
                  builder: (context, value, _) => _results(context, value.text),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  /// 호선 배지. 현재 역에서 여러 호선을 묶은 줄은 뜻을 짧게 덧붙인다.
  Widget _badge(AppTokens t, StationPick pick) => Row(
    mainAxisSize: MainAxisSize.min,
    children: <Widget>[
      LineDots(pick.lines),
      if (widget.stars == _Stars.line && pick.auto) ...<Widget>[
        const SizedBox(width: AppTokens.s8),
        Text('빠른 쪽으로', style: AppType.caption.copyWith(color: t.inkSub)),
      ],
    ],
  );

  /// 검색 결과 부분만 글자마다 다시 그린다.
  Widget _results(BuildContext context, String query) {
    final t = AppTokens.of(context);
    final found = StationPick.search(widget.picks, query);
    // 검색하기 전에는 즐겨찾기한 역을 맨 위에, 나머지는 그 아래 원래 순서로.
    final favorites = _favorites;
    final picks = query.trim().isNotEmpty || favorites.isEmpty
        ? found
        : <StationPick>[
            ...favorites,
            ...found.where((pick) => !favorites.contains(pick)),
          ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        const SizedBox(height: AppTokens.s12),
        Expanded(
          child: picks.isEmpty
              ? Center(
                  child: Text(
                    '검색한 역이 없어요',
                    style: AppType.body.copyWith(color: t.inkSub),
                  ),
                )
              : ListView.builder(
                  padding: const EdgeInsets.fromLTRB(
                    AppTokens.gutter,
                    0,
                    AppTokens.gutter,
                    AppTokens.s16,
                  ),
                  itemCount: picks.length,
                  itemBuilder: (context, index) => Padding(
                    padding: const EdgeInsets.only(bottom: AppTokens.s8),
                    child: SoftPanel(
                      key: ValueKey('station-${picks[index].id}'),
                      padding: 0,
                      child: AppRow(
                        title: picks[index].label,
                        titleStyle: AppType.stationMd,
                        titleBadge: picks[index].lines.isEmpty
                            ? null
                            : _badge(t, picks[index]),
                        // 빠른 출발과 같은 얇은 줄. 별 버튼(40)은 자체 여백이 있어 덜 준다.
                        padding: widget.stars == _Stars.none
                            ? const EdgeInsets.symmetric(
                                horizontal: AppTokens.s16,
                                vertical: 13,
                              )
                            : const EdgeInsets.fromLTRB(
                                AppTokens.s16,
                                6,
                                AppTokens.s8,
                                6,
                              ),
                        trailing: widget.stars == _Stars.none
                            ? Icon(
                                Icons.chevron_right,
                                color: t.inkSub,
                                size: 22,
                              )
                            : FavoriteStar(
                                on: widget.isFavorite(picks[index]),
                                onPressed: () =>
                                    widget.onToggleFavorite(picks[index]),
                              ),
                        onTap: () => Navigator.pop(context, picks[index]),
                      ),
                    ),
                  ),
                ),
        ),
      ],
    );
  }
}

/// 하단 탭바. 카드와 같은 둥근 면 위에 떠 있고, 선택된 탭은 옅은 알약으로 표시한다.
class _FloatingTabBar extends StatelessWidget {
  const _FloatingTabBar({
    required this.selectedIndex,
    required this.onSelected,
  });

  final int selectedIndex;
  final ValueChanged<int> onSelected;

  static const List<(String, IconData, IconData)> _items =
      <(String, IconData, IconData)>[
        ('승강장', Icons.train_outlined, Icons.train),
        ('노선도', Icons.route_outlined, Icons.route),
        ('설정', Icons.settings_outlined, Icons.settings),
      ];

  @override
  Widget build(BuildContext context) {
    final t = AppTokens.of(context);
    return SafeArea(
      top: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
        child: Container(
          height: 72,
          padding: const EdgeInsets.all(6),
          decoration: BoxDecoration(
            color: t.surface,
            borderRadius: BorderRadius.circular(26),
            border: Border.all(color: t.border, width: t.borderWidth),
            boxShadow: t.isWire
                ? null
                : <BoxShadow>[
                    BoxShadow(
                      color: t.shadow,
                      blurRadius: 18,
                      offset: const Offset(0, 6),
                    ),
                  ],
          ),
          child: Row(
            children: <Widget>[
              for (var i = 0; i < _items.length; i++)
                Expanded(
                  child: Semantics(
                    button: true,
                    selected: i == selectedIndex,
                    label: _items[i].$1,
                    child: InkWell(
                      onTap: () => onSelected(i),
                      borderRadius: BorderRadius.circular(20),
                      child: Container(
                        decoration: BoxDecoration(
                          color: i == selectedIndex
                              ? t.brandSoft
                              : Colors.transparent,
                          borderRadius: BorderRadius.circular(20),
                        ),
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: <Widget>[
                            Icon(
                              i == selectedIndex ? _items[i].$3 : _items[i].$2,
                              size: 24,
                              color: i == selectedIndex
                                  ? t.inkOnTint
                                  : t.inkSub,
                            ),
                            const SizedBox(height: 3),
                            Text(
                              _items[i].$1,
                              style: AppType.chip.copyWith(
                                fontSize: 12,
                                fontWeight: i == selectedIndex
                                    ? FontWeight.w800
                                    : FontWeight.w500,
                                color: i == selectedIndex
                                    ? t.inkOnTint
                                    : t.inkSub,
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
        ),
      ),
    );
  }
}
