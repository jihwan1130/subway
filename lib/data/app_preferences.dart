import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'exit_guide.dart';

/// 사용자가 자주 타는 역. 같은 이름의 역이 여러 호선에 있으므로 호선과 함께 저장한다.
@immutable
class FavoriteStation {
  const FavoriteStation(this.line, this.station);

  /// 호선 이름 (SubwayLine.apiLineName, 예: '2호선')
  final String line;
  final String station;

  String get _key => '$line|$station';

  static FavoriteStation? _parse(String raw) {
    final i = raw.indexOf('|');
    if (i <= 0 || i == raw.length - 1) return null;
    return FavoriteStation(raw.substring(0, i), raw.substring(i + 1));
  }

  @override
  bool operator ==(Object other) =>
      other is FavoriteStation &&
      other.line == line &&
      other.station == station;

  @override
  int get hashCode => Object.hash(line, station);
}

/// 승차역과 하차역을 한 세트로 묶은 경로. 같은 두 역이라도 방향(순환선)까지 맞춘다.
@immutable
class SavedRoute {
  const SavedRoute({
    required this.lineId,
    required this.lineName,
    required this.boarding,
    required this.destination,
    required this.forward,
  });

  /// SubwayLine.id (지선까지 구분)
  final String lineId;

  /// 호선 이름 (SubwayLine.apiLineName)
  final String lineName;
  final String boarding;
  final String destination;

  /// 역 번호가 커지는 방향이면 true
  final bool forward;

  String get label => '$boarding → $destination';

  String get _key => <String>[
    lineId,
    lineName,
    boarding,
    destination,
    forward ? 'f' : 'b',
  ].join('|');

  static SavedRoute? _parse(String raw) {
    final parts = raw.split('|');
    if (parts.length != 5 || parts.any((p) => p.isEmpty)) return null;
    return SavedRoute(
      lineId: parts[0],
      lineName: parts[1],
      boarding: parts[2],
      destination: parts[3],
      forward: parts[4] == 'f',
    );
  }

  @override
  bool operator ==(Object other) =>
      other is SavedRoute &&
      other.lineId == lineId &&
      other.boarding == boarding &&
      other.destination == destination &&
      other.forward == forward;

  @override
  int get hashCode => Object.hash(lineId, boarding, destination, forward);
}

/// 메인 화면 '빠른 출발' 한 줄: 즐겨찾기 경로나 최근 경로.
/// 즐겨찾기한 역은 여기가 아니라 역 고르기 창 맨 위에 나온다.
@immutable
class QuickTrip {
  const QuickTrip(this.route, {required this.favorite});

  final SavedRoute route;
  final bool favorite;
}

/// 고를 수 있는 하차 알람음. 파일은 tool/make_alarm_sounds.py 가 만든다.
enum AlarmSound {
  bell('자명종'),
  digital('디지털 알람'),
  watch('손목시계'),
  buzzer('버저');

  const AlarmSound(this.label);
  final String label;

  String get asset => 'alarms/$name.wav';
}

class AppPreferences extends ChangeNotifier {
  /// 메인 화면에 띄우는 빠른 출발 개수.
  static const int quickLimit = 5;
  static const int _recentLimit = 10;

  /// 몇 정거장 전에 알려줄지 고를 수 있는 범위.
  static const int minAlertStops = 1;
  static const int maxAlertStops = 3;

  /// 백그라운드 알림: 다른 앱을 보거나 화면을 꺼도 알린다.
  /// 끄면 앱을 보고 있을 때만 알린다.
  bool alerts = true;
  bool sound = true;
  bool vibration = true;
  AlarmSound alarmSound = AlarmSound.digital;

  /// 켜면 사용자가 끌 때까지 알람이 울린다 (자는 사람용). 끄면 10초만 울린다.
  bool alarmKeep = false;

  /// 알람 크기 (0~1). 휴대폰에서 정한 음량 안에서의 비율이다.
  /// 0 이면 소리만 안 나고, [sound] 는 켜진 채라 다시 올리면 바로 들린다.
  double alarmVolume = 0.8;

  /// 실제로 소리가 나는 설정인지
  bool get audible => sound && alarmVolume > 0;

  /// 도착역 몇 정거장 전에 미리 알려줄지.
  int alertStops = 1;

  /// 최근 경로를 남기고 빠른 출발에 보여줄지. 끄면 기록도 지운다.
  bool useRecents = true;

  /// 화면 테마. 기본은 라이트.
  bool darkMode = false;

  final List<FavoriteStation> _favorites = <FavoriteStation>[];
  List<FavoriteStation> get favorites => List.unmodifiable(_favorites);

  final List<SavedRoute> _favoriteRoutes = <SavedRoute>[];
  List<SavedRoute> get favoriteRoutes => List.unmodifiable(_favoriteRoutes);

  /// 최근 이용한 경로. 맨 앞이 가장 최근.
  final List<SavedRoute> _recentRoutes = <SavedRoute>[];
  List<SavedRoute> get recentRoutes => List.unmodifiable(_recentRoutes);

  /// 즐겨찾기 경로를 먼저 최대 5개 채우고, 빈자리는 최근 경로로 채운다.
  List<QuickTrip> get quickTrips {
    final out = <QuickTrip>[
      for (final route in _favoriteRoutes) QuickTrip(route, favorite: true),
    ].take(quickLimit).toList();
    for (final route in _recentRoutes) {
      if (out.length >= quickLimit) break;
      if (_favoriteRoutes.contains(route)) continue;
      out.add(QuickTrip(route, favorite: false));
    }
    return out;
  }

  /// 내가 저장한 빠른하차 문. 키는 [ExitGuide.key].
  final Map<String, CarDoor> _savedExits = <String, CarDoor>{};
  CarDoor? savedExit(String key) => _savedExits[key];

  /// 빠른하차 문을 저장한다. null 이면 지운다.
  Future<void> saveExit(String key, CarDoor? door) async {
    if (door == null) {
      _savedExits.remove(key);
    } else {
      _savedExits[key] = door;
    }
    notifyListeners();
    await _storage?.setStringList('savedExits', <String>[
      for (final e in _savedExits.entries) '${e.key}=${e.value}',
    ]);
  }

  bool _disposed = false;
  SharedPreferences? _storage;

  Future<void> load() async {
    try {
      final storage = await SharedPreferences.getInstance();
      if (_disposed) return;
      _storage = storage;
      alerts = storage.getBool('alerts') ?? alerts;
      sound = storage.getBool('sound') ?? sound;
      vibration = storage.getBool('vibration') ?? vibration;
      alarmKeep = storage.getBool('alarmKeep') ?? alarmKeep;
      useRecents = storage.getBool('useRecents') ?? useRecents;
      alarmSound =
          AlarmSound.values.asNameMap()[storage.getString('alarmSound')] ??
          alarmSound;
      alarmVolume = (storage.getDouble('alarmVolume') ?? alarmVolume).clamp(
        0.0,
        1.0,
      );
      darkMode = storage.getBool('darkMode') ?? darkMode;
      alertStops = (storage.getInt('alertStops') ?? alertStops).clamp(
        minAlertStops,
        maxAlertStops,
      );
      _favorites
        ..clear()
        ..addAll(
          (storage.getStringList('favorites') ?? const <String>[])
              .map(FavoriteStation._parse)
              .whereType<FavoriteStation>(),
        );
      _favoriteRoutes
        ..clear()
        ..addAll(_routes(storage, 'favoriteRoutes'));
      _recentRoutes
        ..clear()
        ..addAll(_routes(storage, 'recentRoutes'));
      _savedExits.clear();
      for (final row in storage.getStringList('savedExits') ?? <String>[]) {
        final at = row.lastIndexOf('=');
        final door = CarDoor.parse(row.substring(at + 1));
        if (at > 0 && door != null) _savedExits[row.substring(0, at)] = door;
      }
      notifyListeners();
    } catch (_) {
      // Session preferences still work on platforms without persistent storage.
    }
  }

  Future<void> setValue(String key, bool value) async {
    switch (key) {
      case 'alerts':
        alerts = value;
      case 'sound':
        sound = value;
      case 'vibration':
        vibration = value;
      case 'alarmKeep':
        alarmKeep = value;
      default:
        throw ArgumentError.value(key);
    }
    notifyListeners();
    await _storage?.setBool(key, value);
  }

  Future<void> setDarkMode(bool value) async {
    if (value == darkMode) return;
    darkMode = value;
    notifyListeners();
    await _storage?.setBool('darkMode', value);
  }

  Future<void> setAlarmSound(AlarmSound value) async {
    alarmSound = value;
    notifyListeners();
    await _storage?.setString('alarmSound', value.name);
  }

  Future<void> setAlarmVolume(double value) async {
    alarmVolume = value.clamp(0.0, 1.0);
    notifyListeners();
    await _storage?.setDouble('alarmVolume', alarmVolume);
  }

  Future<void> setAlertStops(int value) async {
    final next = value.clamp(minAlertStops, maxAlertStops);
    if (next == alertStops) return;
    alertStops = next;
    notifyListeners();
    await _storage?.setInt('alertStops', next);
  }

  bool isFavorite(String line, String station) =>
      _favorites.contains(FavoriteStation(line, station));

  /// 즐겨찾기에 없으면 추가하고, 있으면 뺀다. 추가했으면 true.
  Future<bool> toggleFavorite(String line, String station) async {
    final favorite = FavoriteStation(line, station);
    final added = !_favorites.remove(favorite);
    if (added) _favorites.add(favorite);
    notifyListeners();
    await _storage?.setStringList(
      'favorites',
      _favorites.map((f) => f._key).toList(),
    );
    return added;
  }

  static Iterable<SavedRoute> _routes(SharedPreferences storage, String key) =>
      (storage.getStringList(key) ?? const <String>[])
          .map(SavedRoute._parse)
          .whereType<SavedRoute>();

  Future<void> _saveRoutes(String key, List<SavedRoute> routes) async =>
      _storage?.setStringList(key, routes.map((r) => r._key).toList());

  bool isFavoriteRoute(SavedRoute route) => _favoriteRoutes.contains(route);

  /// 경로 즐겨찾기를 켜고 끈다. 추가했으면 true.
  Future<bool> toggleFavoriteRoute(SavedRoute route) async {
    final added = !_favoriteRoutes.remove(route);
    if (added) _favoriteRoutes.add(route);
    notifyListeners();
    await _saveRoutes('favoriteRoutes', _favoriteRoutes);
    return added;
  }

  /// 출발한 경로를 최근 기록 맨 앞에 둔다 (같은 경로는 하나만).
  Future<void> addRecentRoute(SavedRoute route) async {
    if (!useRecents) return;
    _recentRoutes
      ..remove(route)
      ..insert(0, route);
    if (_recentRoutes.length > _recentLimit) {
      _recentRoutes.removeRange(_recentLimit, _recentRoutes.length);
    }
    notifyListeners();
    await _saveRoutes('recentRoutes', _recentRoutes);
  }

  /// 끄는 순간 남아 있던 기록도 지운다. 즐겨찾기한 경로는 그대로 둔다.
  Future<void> setUseRecents(bool value) async {
    useRecents = value;
    if (!value) _recentRoutes.clear();
    notifyListeners();
    await _storage?.setBool('useRecents', value);
    if (!value) await _saveRoutes('recentRoutes', _recentRoutes);
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}
