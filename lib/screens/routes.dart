/// 프로토타입 화면 경로.
///
/// 연결 흐름:
/// 시작 → 열차 확인 → 하차역 선택 → 알림 권한 안내 → 노선도
///      → 한 정거장 전 알림 → 1분 전 배너 → 하차 완료
class AppRoutes {
  AppRoutes._();

  static const String splash = '/';
  static const String trainCheck = '/train-check';
  static const String destination = '/destination';
  static const String permission = '/permission';
  static const String lineMap = '/line-map';
  static const String oneStopAlert = '/alert-one-stop';
  static const String oneMinuteBanner = '/alert-one-minute';
  static const String arrived = '/arrived';
  static const String styleGuide = '/style-guide';
}
