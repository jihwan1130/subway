import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:geolocator/geolocator.dart';

import 'seoul_subway.dart';
import 'station_coords.dart';

/// 내 위치에서 가까운 역 하나 (호선별로 한 줄).
@immutable
class NearbyStation {
  const NearbyStation({
    required this.name,
    required this.line,
    required this.meters,
  });

  final String name;
  final SubwayLine line;
  final double meters;

  /// '350m' / '1.2km'
  String get distanceLabel => meters < 1000
      ? '${(meters / 10).round() * 10}m'
      : '${(meters / 1000).toStringAsFixed(1)}km';

  /// 걸어서 분당 약 75m
  String get walkLabel => '도보 약 ${math.max(1, (meters / 75).round())}분';
}

class NearbyStations {
  NearbyStations._();

  /// [lat], [lng] 에서 가까운 역들. 같은 역이라도 호선이 다르면 따로 나온다
  /// (예: 신도림 · 1호선, 신도림 · 2호선). [radius] 안에 하나도 없으면
  /// 가장 가까운 몇 개를 그대로 돌려준다.
  static List<NearbyStation> around(
    double lat,
    double lng, {
    int limit = 6,
    double radius = 2500,
  }) {
    final best = <String, NearbyStation>{};
    for (final line in SeoulSubway.all) {
      for (final name in line.stations) {
        final point = stationCoords['${line.id}|$name'];
        if (point == null) continue;
        final meters = distanceMeters(lat, lng, point.$1, point.$2);
        final key = '${line.apiLineName}|$name';
        final old = best[key];
        if (old == null || meters < old.meters) {
          best[key] = NearbyStation(name: name, line: line, meters: meters);
        }
      }
    }
    final sorted = best.values.toList()
      ..sort((a, b) => a.meters.compareTo(b.meters));
    final inside = sorted.where((s) => s.meters <= radius).take(limit).toList();
    return inside.isNotEmpty ? inside : sorted.take(3).toList();
  }

  /// 두 지점 사이 거리 (m)
  static double distanceMeters(
    double lat1,
    double lng1,
    double lat2,
    double lng2,
  ) {
    const r = 6371000.0;
    double rad(double d) => d * math.pi / 180;
    final dLat = rad(lat2 - lat1);
    final dLng = rad(lng2 - lng1);
    final a =
        math.sin(dLat / 2) * math.sin(dLat / 2) +
        math.cos(rad(lat1)) *
            math.cos(rad(lat2)) *
            math.sin(dLng / 2) *
            math.sin(dLng / 2);
    return 2 * r * math.asin(math.min(1, math.sqrt(a)));
  }
}

/// 위치를 못 가져온 이유
enum LocateFailure { serviceOff, denied, deniedForever, unavailable }

@immutable
class LocateResult {
  const LocateResult.found(double lat, double lng)
    : position = (lat, lng),
      failure = null;
  const LocateResult.failed(LocateFailure this.failure) : position = null;

  final (double, double)? position;
  final LocateFailure? failure;
}

/// 기기 위치. 근처 역을 찾는 순간에만 한 번 읽는다 (이동 중 추적은 하지 않음).
class DeviceLocation {
  DeviceLocation._();

  /// 테스트에서 가짜 위치로 바꿔 끼울 수 있다.
  static Future<LocateResult> Function() locate = _locate;

  static Future<LocateResult> _locate() async {
    try {
      if (!await Geolocator.isLocationServiceEnabled()) {
        return const LocateResult.failed(LocateFailure.serviceOff);
      }
      var permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied) {
        permission = await Geolocator.requestPermission();
      }
      if (permission == LocationPermission.deniedForever) {
        return const LocateResult.failed(LocateFailure.deniedForever);
      }
      if (permission == LocationPermission.denied ||
          permission == LocationPermission.unableToDetermine) {
        return const LocateResult.failed(LocateFailure.denied);
      }
      try {
        final p = await Geolocator.getCurrentPosition(
          locationSettings: const LocationSettings(
            accuracy: LocationAccuracy.high,
            timeLimit: Duration(seconds: 12),
          ),
        );
        return LocateResult.found(p.latitude, p.longitude);
      } catch (_) {
        // 실내 등에서 새 위치를 못 받으면 마지막으로 알던 위치라도 쓴다.
        if (!kIsWeb) {
          final last = await Geolocator.getLastKnownPosition();
          if (last != null) {
            return LocateResult.found(last.latitude, last.longitude);
          }
        }
        return const LocateResult.failed(LocateFailure.unavailable);
      }
    } catch (_) {
      return const LocateResult.failed(LocateFailure.unavailable);
    }
  }

  /// 권한을 영구 거부했거나 위치가 꺼져 있을 때 기기 설정 열기.
  static Future<bool> openSettings(LocateFailure failure) async {
    try {
      return failure == LocateFailure.serviceOff
          ? await Geolocator.openLocationSettings()
          : await Geolocator.openAppSettings();
    } catch (_) {
      return false;
    }
  }
}
