import 'exit_guide.dart';
import 'seoul_subway.dart';

/// 실시간 서버가 쓰는 역 이름과 앱이 쓰는 역 이름을 맞춘다.
/// 예: 서버 '서울' = 앱 '서울역', 서버 '천호(풍납토성)' = 앱 '천호'
class StationNames {
  StationNames._();

  /// 실시간 서버에 물어볼 때 쓰는 이름. 이 이름이 아니면 '데이터가 없다'고 나온다.
  static const Map<String, String> _server = <String, String>{
    '서울역': '서울',
    '이수': '총신대입구(이수)',
    '당고개': '불암산',
    '신창(순천향대)': '신창',
    '천호': '천호(풍납토성)',
    '군자': '군자(능동)',
    '신정': '신정(은행정)',
    '광나루': '광나루(장신대)',
    '아차산': '아차산(어린이대공원후문)',
    '오목교': '오목교(목동운동장앞)',
    '굽은다리': '굽은다리(강동구민회관앞)',
    '대흥': '대흥(서강대앞)',
    '상월곡': '상월곡(한국과학기술연구원)',
    '안암': '안암(고대병원앞)',
    '어린이대공원': '어린이대공원(세종대)',
    '공릉': '공릉(서울산업대입구)',
    '상도': '상도(중앙대앞)',
    '춘의': '춘의역',
    '숭실대입구': '숭실대입구(살피재)',
  };

  static String forServer(String station, String apiLineName) =>
      station == '신촌' && apiLineName == '경의중앙선'
      ? '신촌(경의중앙선)'
      : _server[station] ?? station;

  /// 괄호·'역'·'순환' 같은 군더더기를 뺀 비교용 이름
  static String plain(String name) {
    final s = ExitGuide.plain(name);
    if (s == '응암순환') return '응암';
    if (s == '성수지선') return '성수';
    if (s == '신도림지선') return '신도림';
    // 4호선 총신대입구와 7호선 이수는 같은 역이다.
    if (s == '이수') return '총신대입구';
    return s;
  }

  static bool same(String a, String b) => a == b || plain(a) == plain(b);

  /// [line] 에서 서버 이름 [name] 의 위치. 없으면 -1.
  static int indexOn(SubwayLine line, String name) {
    final exact = line.indexOf(name);
    if (exact >= 0) return exact;
    final p = plain(name);
    return line.stations.indexWhere((s) => plain(s) == p);
  }
}
