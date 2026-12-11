import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;

/// 서울 열린데이터광장 실시간 지하철 API 응답 한 줄.
class RealtimeArrival {
  const RealtimeArrival({
    required this.lineName,
    required this.directionLabel,
    required this.destinationName,
    required this.message,
    required this.secondsLeft,
    this.trainNo = '',
    this.trainKind = '',
    this.arrivalCode = '',
  });

  factory RealtimeArrival.fromJson(Map<String, dynamic> json) {
    return RealtimeArrival(
      lineName: json['subwayId'] as String? ?? '',
      directionLabel: json['trainLineNm'] as String? ?? '',
      destinationName: json['bstatnNm'] as String? ?? '',
      message: json['arvlMsg2'] as String? ?? '',
      secondsLeft: int.tryParse('${json['barvlDt'] ?? ''}') ?? 0,
      trainNo: '${json['btrainNo'] ?? ''}',
      trainKind: '${json['btrainSttus'] ?? ''}',
      arrivalCode: '${json['arvlCd'] ?? ''}',
    );
  }

  final String lineName;

  /// 예: '성수행 - 사당방면'
  final String directionLabel;

  /// 열차 종착역
  final String destinationName;

  /// 원본 API 문구. 예: '전역 도착', '2분 30초 후', '[2]번째 전역 (선바위)'
  final String message;
  final int secondsLeft;

  /// 열차 번호 (실시간 위치 API 의 trainNo 와 같다)
  final String trainNo;

  /// 열차 종류: '일반', '급행', 'ITX', '특급' 등
  final String trainKind;

  /// 도착 코드: 0 진입, 1 도착, 2 출발, 3 전역출발, 4 전역진입, 5 전역도착, 99 운행중
  final String arrivalCode;

  static final RegExp _nthStationPattern = RegExp(r'^\[(\d+)\]번째 전역');

  /// 화면에 보여줄 짧은 문구. '[2]번째 전역 (선바위)' → '2전역'
  String get displayMessage {
    final RegExpMatch? m = _nthStationPattern.firstMatch(message);
    if (m == null) return message;
    return '${m.group(1)}전역';
  }
}

/// 실시간 열차 위치 한 대.
class RealtimePosition {
  const RealtimePosition({
    required this.trainNo,
    required this.currentStationName,
    required this.terminalStationName,
    required this.isUpDirection,
    required this.statusLabel,
    required this.isDeparted,
    this.statusCode = '1',
    this.recordedAt,
    this.express = false,
  });

  factory RealtimePosition.fromJson(Map<String, dynamic> json) {
    final String statusCode = '${json['trainSttus']}';
    return RealtimePosition(
      trainNo: json['trainNo'] as String? ?? '',
      currentStationName: json['statnNm'] as String? ?? '',
      // statnTnm 은 '광운대', '인천' 처럼 이 열차가 최종적으로 향하는 종착역 이름이다.
      terminalStationName: json['statnTnm'] as String? ?? '',
      isUpDirection: '${json['updnLine']}' == '0',
      statusLabel: _statusLabel(statusCode),
      // 실제 열차를 지켜보면 같은 역에서 0(진입) → 1(도착) → 2(출발) 순서로 바뀐 뒤
      // 다음 역으로 넘어간다. 3(전역 출발)은 바로 앞 역을 떠나 이 역으로 오는 중이다.
      isDeparted: statusCode == '2',
      statusCode: statusCode,
      recordedAt: _parseTime(json['recptnDt']),
      express: !<String>{'0', '', 'null'}.contains('${json['directAt']}'),
    );
  }

  final String trainNo;
  final String currentStationName;
  final String terminalStationName;
  final bool isUpDirection;
  final String statusLabel;
  final bool isDeparted;

  /// 0 진입, 1 도착, 2 출발, 3 전역 출발
  final String statusCode;

  /// 서버가 이 위치를 기록한 시각. 받은 때보다 보통 1분쯤 이르다.
  final DateTime? recordedAt;

  static DateTime? _parseTime(Object? raw) => raw is String
      ? DateTime.tryParse('${raw.replaceFirst(' ', 'T')}+09:00')?.toLocal()
      : null;

  /// 급행 열차인지 (directAt: 0 일반, 1 급행, 7 특급, 9 ITX)
  final bool express;

  static String _statusLabel(String code) {
    switch (code) {
      case '0':
        return '진입';
      case '1':
        return '도착';
      case '2':
        return '출발';
      case '3':
        return '전역 출발';
      default:
        return '운행중';
    }
  }
}

/// 서버 응답이 실패했을 때 던지는 예외.
class SeoulRealtimeException implements Exception {
  const SeoulRealtimeException(this.message);
  final String message;

  @override
  String toString() => message;
}

/// 서울 열린데이터광장 — 지하철 실시간 도착정보 / 실시간 위치정보 API.
///
/// 앱이 서울 API를 직접 호출하지 않고, 같은 Vercel 프로젝트의 `/api` 서버리스
/// 함수(`api/arrival.js`, `api/position.js`)를 거친다. 키는 그 함수들 안에서만
/// 쓰이는 Vercel 환경변수로 존재해서 클라이언트(웹·APK·IPA)에는 전혀 들어가지
/// 않는다. 그 서버리스 함수가 짧게 CDN 캐시도 걸어주기 때문에 여러 사용자가
/// 같은 역·노선을 동시에 봐도 서울 API 호출은 한 번으로 묶인다.
class SeoulRealtimeService {
  SeoulRealtimeService._();

  /// 테스트에서 네트워크 호출·타이머를 막기 위한 스위치. 평소에는 항상 true.
  static bool enabled = true;

  static bool get hasArrivalKey => enabled;
  static bool get hasPositionKey => enabled;

  static const String _configuredBase = String.fromEnvironment(
    'SUBWAY_API_BASE_URL',
  );

  // Web uses its own origin so local previews and deployed copies avoid CORS.
  static String get _proxyBaseUrl => _configuredBase.isNotEmpty
      ? _configuredBase
      : kIsWeb
      ? Uri.base.resolve('/api').toString()
      : 'https://subway-black.vercel.app/api';

  /// [stationName] 역의 실시간 도착정보 (최대 5건).
  static Future<List<RealtimeArrival>> fetchArrivals(String stationName) async {
    if (!enabled) {
      throw const SeoulRealtimeException('실시간 도착정보가 꺼져 있습니다.');
    }

    final Uri uri = Uri.parse(
      '$_proxyBaseUrl/arrival?station=${Uri.encodeQueryComponent(stationName)}',
    );
    final Map<String, dynamic> body = await _get(uri);

    final Object? errorMessage = body['errorMessage'];
    if (errorMessage is Map && errorMessage['status'] != 200) {
      throw SeoulRealtimeException(
        '${errorMessage['message'] ?? '도착정보를 불러오지 못했습니다.'}',
      );
    }

    final Object? list = body['realtimeArrivalList'];
    if (list is! List) return const <RealtimeArrival>[];
    return list
        .whereType<Map<String, dynamic>>()
        .map(RealtimeArrival.fromJson)
        .toList();
  }

  /// [apiLineName] 노선의 실시간 열차 위치 (예: '2호선').
  static Future<List<RealtimePosition>> fetchPositions(
    String apiLineName,
  ) async {
    if (!enabled) {
      throw const SeoulRealtimeException('실시간 위치정보가 꺼져 있습니다.');
    }

    final Uri uri = Uri.parse(
      '$_proxyBaseUrl/position?line=${Uri.encodeQueryComponent(apiLineName)}',
    );
    final Map<String, dynamic> body = await _get(uri);

    final Object? errorMessage = body['errorMessage'];
    if (errorMessage is Map && errorMessage['status'] != 200) {
      throw SeoulRealtimeException(
        '${errorMessage['message'] ?? '위치정보를 불러오지 못했습니다.'}',
      );
    }

    final Object? list = body['realtimePositionList'];
    if (list is! List) return const <RealtimePosition>[];
    return list
        .whereType<Map<String, dynamic>>()
        .map(RealtimePosition.fromJson)
        .toList();
  }

  static Future<Map<String, dynamic>> _get(Uri uri) async {
    final http.Response response = await http
        .get(uri)
        .timeout(const Duration(seconds: 8));
    if (response.statusCode != 200) {
      throw SeoulRealtimeException('서버 오류 (${response.statusCode})');
    }
    final Object? decoded = json.decode(utf8.decode(response.bodyBytes));
    if (decoded is! Map<String, dynamic>) {
      throw const SeoulRealtimeException('응답 형식이 올바르지 않습니다.');
    }
    return decoded;
  }
}
