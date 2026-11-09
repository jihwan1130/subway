import 'dart:convert';

import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:http/http.dart' as http;

/// 서울 열린데이터광장 실시간 지하철 API 응답 한 줄.
class RealtimeArrival {
  const RealtimeArrival({
    required this.lineName,
    required this.directionLabel,
    required this.destinationName,
    required this.message,
    required this.secondsLeft,
  });

  factory RealtimeArrival.fromJson(Map<String, dynamic> json) {
    return RealtimeArrival(
      lineName: json['subwayId'] as String? ?? '',
      directionLabel: json['trainLineNm'] as String? ?? '',
      destinationName: json['bstatnNm'] as String? ?? '',
      message: json['arvlMsg2'] as String? ?? '',
      secondsLeft: int.tryParse('${json['barvlDt'] ?? ''}') ?? 0,
    );
  }

  final String lineName;

  /// 예: '성수행 - 사당방면'
  final String directionLabel;

  /// 열차 종착역
  final String destinationName;

  /// 예: '전역 도착', '2분 30초 후 도착'
  final String message;
  final int secondsLeft;
}

/// 실시간 열차 위치 한 대.
class RealtimePosition {
  const RealtimePosition({
    required this.trainNo,
    required this.currentStationName,
    required this.isUpDirection,
    required this.statusLabel,
  });

  factory RealtimePosition.fromJson(Map<String, dynamic> json) {
    return RealtimePosition(
      trainNo: json['trainNo'] as String? ?? '',
      currentStationName: json['statnNm'] as String? ?? '',
      isUpDirection: '${json['updnLine']}' == '0',
      statusLabel: _statusLabel('${json['trainSttus']}'),
    );
  }

  final String trainNo;
  final String currentStationName;
  final bool isUpDirection;
  final String statusLabel;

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

/// API 키가 없거나(.env 미설정) 서버 응답이 실패했을 때 던지는 예외.
class SeoulRealtimeException implements Exception {
  const SeoulRealtimeException(this.message);
  final String message;

  @override
  String toString() => message;
}

/// 서울 열린데이터광장 — 지하철 실시간 도착정보 / 실시간 위치정보 API.
///
/// 발급받은 키는 `.env` 파일의 SEOUL_SUBWAY_ARRIVAL_API_KEY,
/// SEOUL_SUBWAY_POSITION_API_KEY 에 각각 넣는다.
class SeoulRealtimeService {
  SeoulRealtimeService._();

  static const String _baseUrl = 'http://swopenapi.seoul.go.kr/api/subway';

  static String? get _arrivalKey => dotenv.isInitialized
      ? dotenv.maybeGet('SEOUL_SUBWAY_ARRIVAL_API_KEY')
      : null;
  static String? get _positionKey => dotenv.isInitialized
      ? dotenv.maybeGet('SEOUL_SUBWAY_POSITION_API_KEY')
      : null;

  static bool get hasArrivalKey =>
      _arrivalKey != null && _arrivalKey!.isNotEmpty;
  static bool get hasPositionKey =>
      _positionKey != null && _positionKey!.isNotEmpty;

  /// [stationName] 역의 실시간 도착정보 (최대 5건).
  static Future<List<RealtimeArrival>> fetchArrivals(
    String stationName,
  ) async {
    final String? key = _arrivalKey;
    if (key == null || key.isEmpty) {
      throw const SeoulRealtimeException('실시간 도착정보 API 키가 설정되지 않았습니다.');
    }

    final Uri uri = Uri.parse(
      '$_baseUrl/$key/json/realtimeStationArrival/0/5/'
      '${Uri.encodeComponent(stationName)}',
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
    final String? key = _positionKey;
    if (key == null || key.isEmpty) {
      throw const SeoulRealtimeException('실시간 위치정보 API 키가 설정되지 않았습니다.');
    }

    final Uri uri = Uri.parse(
      '$_baseUrl/$key/json/realtimePosition/0/100/'
      '${Uri.encodeComponent(apiLineName)}',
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
