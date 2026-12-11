import 'seoul_subway.dart';
import 'station_names.dart';

/// 급행이 서지 않는 역.
///
/// 출처: 한국어 위키백과의 각 노선 정차역 표 (2026년 5월 경인선 특급 폐지 반영).
/// 일부 급행만 서는 역(금천구청, 의왕 등)도 안 서는 역으로 친다.
/// 안 서는 열차를 타게 하는 것보다 다음 열차를 기다리게 하는 편이 낫다.
class ExpressStops {
  ExpressStops._();

  static const Set<String> _gyeongin = <String>{
    '구일', '오류동', '온수', '소사', '중동', '부개', '백운', '간석', '도화', '도원', //
  };
  static const Set<String> _gyeongwon = <String>{
    '월계', '녹천', '방학', '도봉', '망월사', '가능', '녹양', '덕계', '보산', //
  };
  static const Set<String> _gyeongbu = <String>{
    '독산', '금천구청', '석수', '관악', '명학', '군포', '당정', '의왕', '화서', '세류', //
    '세마', '오산대', '진위', '송탄', '지제', '직산',
  };

  static const Map<String, Set<String>> _skipped = <String, Set<String>>{
    '4호선': <String>{'수리산', '대야미', '반월', '한대앞', '고잔', '신길온천'},
    '9호선': <String>{
      '공항시장', '신방화', '양천향교', '증미', '등촌', '신목동', '선유도', '국회의사당', //
      '샛강', '노들', '흑석', '구반포', '신반포', '사평', '언주', '삼성중앙', //
      '삼전', '석촌고분', '송파나루', '한성백제', '둔촌오륜',
    },
    '경의중앙선': <String>{
      '파주', '월롱', '금릉', '풍산', '곡산', '능곡', '강매', '한국항공대', '수색', //
      '서강대', '효창공원앞', '서빙고', '한남', '응봉', '중랑', '망우', '양원', //
      '양정', '팔당', '운길산', '신원', '국수', '아신', '오빈', '원덕',
    },
    '수인분당선': <String>{
      '보정', '구성', '신갈', '상갈', '청명', '영통', '매탄권선', '매교', //
      '달월', '월곶', '호구포', '남동인더스파크', '송도', '학익', '숭의', '신포',
    },
    '경춘선': <String>{
      '망우', '신내', '갈매', '별내', '퇴계원', '사릉', '금곡', '천마산', '마석', //
      '대성리', '상천', '굴봉산', '백양리', '김유정',
    },
    // 직통열차는 서울역과 인천공항에만 선다.
    '공항철도': <String>{
      '공덕', '홍대입구', '디지털미디어시티', '마곡나루', '김포공항', '계양', '검암', //
      '청라국제도시', '영종', '운서', '공항화물청사',
    },
  };

  /// [terminal] 행 급행이 [station] 에 서는지
  static bool stopsAt(SubwayLine line, String station, String terminal) {
    final name = StationNames.plain(station);
    final end = StationNames.plain(terminal);
    bool skips(Set<String> names) =>
        names.any((s) => StationNames.plain(s) == name);
    if (line.apiLineName != '1호선') {
      return !skips(_skipped[line.apiLineName] ?? const <String>{});
    }
    // 동두천~인천 급행은 광운대 북쪽에서만, 용산~동인천 급행은 구로 서쪽에서만 건너뛴다.
    if (skips(_gyeongbu) || skips(_gyeongwon)) return false;
    return !skips(_gyeongin) || end == '인천' || end.startsWith('동두천');
  }

  /// 검사용: 노선별 안 서는 역 전부
  static Map<String, Set<String>> get all => <String, Set<String>>{
    ..._skipped,
    '1호선': <String>{..._gyeongin, ..._gyeongwon, ..._gyeongbu},
  };
}
