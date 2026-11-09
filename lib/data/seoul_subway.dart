import 'package:flutter/painting.dart';

/// 서울 지하철 1~9호선 노선 · 역 데이터.
///
/// 시안용 데이터라 각 호선의 **본선 한 계통**만 순서대로 담았다.
/// (1호선은 연천~인천, 5호선은 마천지선 제외, 2호선은 지선 제외 등)
/// 실제 앱에서는 지선·급행·환승 정보를 별도 데이터로 다뤄야 한다.
class SubwayLine {
  const SubwayLine({
    required this.id,
    required this.name,
    required this.badge,
    required this.color,
    required this.stations,
    this.isLoop = false,
    this.inboundLabel,
    this.outboundLabel,
    String? apiLineName,
  }) : apiLineName = apiLineName ?? name;

  final String id;
  final String name;

  /// 서울 열린데이터광장 실시간 API가 쓰는 공식 노선명 (예: '2호선').
  /// [name] 에 방면·지선 표기가 붙어 있어도 API 호출에는 이 값을 쓴다.
  final String apiLineName;

  /// 원형 배지에 들어가는 숫자
  final String badge;

  /// 공식 노선 색
  final Color color;

  /// 기점 → 종점 순서
  final List<String> stations;

  /// 순환선 여부 (2호선)
  final bool isLoop;

  /// 순환선에서 쓰는 방향 이름
  final String? inboundLabel;
  final String? outboundLabel;

  int indexOf(String station) => stations.indexOf(station);
}

class SeoulSubway {
  SeoulSubway._();

  static const SubwayLine line1 = SubwayLine(
    id: '1',
    name: '1호선 (인천 방면)',
    badge: '1',
    color: Color(0xFF0052A4),
    apiLineName: '1호선',
    stations: <String>[
      '연천', '전곡', '청산', '소요산', '동두천', '보산', '동두천중앙', '지행',
      '덕정', '덕계', '양주', '녹양', '가능', '의정부', '회룡', '망월사',
      '도봉산', '도봉', '방학', '창동', '녹천', '월계', '광운대', '석계',
      '신이문', '외대앞', '회기', '청량리', '제기동', '신설동', '동묘앞',
      '동대문', '종로5가', '종로3가', '종각', '시청', '서울역', '남영', '용산',
      '노량진', '대방', '신길', '영등포', '신도림', '구로', '구일', '개봉',
      '오류동', '온수', '역곡', '소사', '부천', '중동', '송내', '부개', '부평',
      '백운', '동암', '간석', '주안', '도화', '제물포', '도원', '동인천', '인천',
    ],
  );

  /// 1호선 경부선 계통 — 구로에서 경인선과 갈라져 수원·천안을 지나 신창까지 간다.
  static const SubwayLine line1GyeongbuBranch = SubwayLine(
    id: '1-gyeongbu',
    name: '1호선 (천안·신창 방면)',
    badge: '1',
    color: Color(0xFF0052A4),
    apiLineName: '1호선',
    stations: <String>[
      '청량리', '제기동', '신설동', '동묘앞', '동대문', '종로5가', '종로3가',
      '종각', '시청', '서울역', '남영', '용산', '노량진', '대방', '신길',
      '영등포', '신도림', '구로', '가산디지털단지', '금천구청', '석수', '관악',
      '안양', '명학', '금정', '군포', '당정', '의왕', '성균관대', '화서',
      '수원', '세류', '병점', '세마', '오산대', '오산', '진위', '송탄',
      '서정리', '지제', '평택', '성환', '직산', '두정', '천안', '봉명',
      '쌍용', '아산', '배방', '온양온천', '신창(순천향대)',
    ],
  );

  static const SubwayLine line2 = SubwayLine(
    id: '2',
    name: '2호선 (본선·순환)',
    badge: '2',
    color: Color(0xFF00A84D),
    apiLineName: '2호선',
    isLoop: true,
    inboundLabel: '내선',
    outboundLabel: '외선',
    stations: <String>[
      '시청', '을지로입구', '을지로3가', '을지로4가', '동대문역사문화공원', '신당',
      '상왕십리', '왕십리', '한양대', '뚝섬', '성수', '건대입구', '구의', '강변',
      '잠실나루', '잠실', '잠실새내', '종합운동장', '삼성', '선릉', '역삼', '강남',
      '교대', '서초', '방배', '사당', '낙성대', '서울대입구', '봉천', '신림',
      '신대방', '구로디지털단지', '대림', '신도림', '문래', '영등포구청', '당산',
      '합정', '홍대입구', '신촌', '이대', '아현', '충정로',
    ],
  );

  /// 2호선 성수지선 — 성수 ~ 신설동.
  static const SubwayLine line2SeongsuBranch = SubwayLine(
    id: '2-seongsu',
    name: '2호선 성수지선',
    badge: '2',
    color: Color(0xFF00A84D),
    apiLineName: '2호선',
    stations: <String>['성수', '용답', '신답', '용두', '신설동'],
  );

  /// 2호선 신정지선 — 신도림 ~ 까치산.
  static const SubwayLine line2SinjeongBranch = SubwayLine(
    id: '2-sinjeong',
    name: '2호선 신정지선',
    badge: '2',
    color: Color(0xFF00A84D),
    apiLineName: '2호선',
    stations: <String>['신도림', '도림천', '양천구청', '신정네거리', '까치산'],
  );

  static const SubwayLine line3 = SubwayLine(
    id: '3',
    name: '3호선',
    badge: '3',
    color: Color(0xFFEF7C1C),
    stations: <String>[
      '대화', '주엽', '정발산', '마두', '백석', '대곡', '화정', '원당', '원흥',
      '삼송', '지축', '구파발', '연신내', '불광', '녹번', '홍제', '무악재',
      '독립문', '경복궁', '안국', '종로3가', '을지로3가', '충무로', '동대입구',
      '약수', '금호', '옥수', '압구정', '신사', '잠원', '고속터미널', '교대',
      '남부터미널', '양재', '매봉', '도곡', '대치', '학여울', '대청', '일원',
      '수서', '가락시장', '경찰병원', '오금',
    ],
  );

  static const SubwayLine line4 = SubwayLine(
    id: '4',
    name: '4호선',
    badge: '4',
    color: Color(0xFF00A5DE),
    stations: <String>[
      '진접', '오남', '별내별가람', '당고개', '상계', '노원', '창동', '쌍문',
      '수유', '미아', '미아사거리', '길음', '성신여대입구', '한성대입구', '혜화',
      '동대문', '동대문역사문화공원', '충무로', '명동', '회현', '서울역',
      '숙대입구', '삼각지', '신용산', '이촌', '동작', '총신대입구(이수)', '사당',
      '남태령', '선바위', '경마공원', '대공원', '과천', '정부과천청사', '인덕원',
      '평촌', '범계', '금정', '산본', '수리산', '대야미', '반월', '상록수',
      '한대앞', '중앙', '고잔', '초지', '안산', '신길온천', '정왕', '오이도',
    ],
  );

  static const SubwayLine line5 = SubwayLine(
    id: '5',
    name: '5호선',
    badge: '5',
    color: Color(0xFF996CAC),
    stations: <String>[
      '방화', '개화산', '김포공항', '송정', '마곡', '발산', '우장산', '화곡',
      '까치산', '신정', '목동', '오목교', '양평', '영등포구청', '영등포시장',
      '신길', '여의도', '여의나루', '마포', '공덕', '애오개', '충정로', '서대문',
      '광화문', '종로3가', '을지로4가', '동대문역사문화공원', '청구', '신금호',
      '행당', '왕십리', '마장', '답십리', '장한평', '군자', '아차산', '광나루',
      '천호', '강동', '길동', '굽은다리', '명일', '고덕', '상일동', '강일',
      '미사', '하남풍산', '하남시청', '하남검단산',
    ],
  );

  static const SubwayLine line6 = SubwayLine(
    id: '6',
    name: '6호선',
    badge: '6',
    color: Color(0xFFCD7C2F),
    stations: <String>[
      '응암', '역촌', '불광', '독바위', '연신내', '구산', '새절', '증산',
      '디지털미디어시티', '월드컵경기장', '마포구청', '망원', '합정', '상수',
      '광흥창', '대흥', '공덕', '효창공원앞', '삼각지', '녹사평', '이태원',
      '한강진', '버티고개', '약수', '청구', '신당', '동묘앞', '창신', '보문',
      '안암', '고려대', '월곡', '상월곡', '돌곶이', '석계', '태릉입구', '화랑대',
      '봉화산', '신내',
    ],
  );

  static const SubwayLine line7 = SubwayLine(
    id: '7',
    name: '7호선',
    badge: '7',
    color: Color(0xFF747F00),
    stations: <String>[
      '장암', '도봉산', '수락산', '마들', '노원', '중계', '하계', '공릉',
      '태릉입구', '먹골', '중화', '상봉', '면목', '사가정', '용마산', '중곡',
      '군자', '어린이대공원', '건대입구', '뚝섬유원지', '청담', '강남구청', '학동',
      '논현', '반포', '고속터미널', '내방', '이수', '남성', '숭실대입구', '상도',
      '장승배기', '신대방삼거리', '보라매', '신풍', '대림', '남구로',
      '가산디지털단지', '철산', '광명사거리', '천왕', '온수', '까치울',
      '부천종합운동장', '춘의', '신중동', '부천시청', '상동', '삼산체육관',
      '굴포천', '부평구청', '산곡', '석남',
    ],
  );

  static const SubwayLine line8 = SubwayLine(
    id: '8',
    name: '8호선',
    badge: '8',
    color: Color(0xFFE6186C),
    stations: <String>[
      '별내', '다산', '동구릉', '구리', '장자호수공원', '암사역사공원', '암사',
      '천호', '강동구청', '몽촌토성', '잠실', '석촌', '송파', '가락시장', '문정',
      '장지', '복정', '남위례', '산성', '남한산성입구', '단대오거리', '신흥',
      '수진', '모란',
    ],
  );

  static const SubwayLine line9 = SubwayLine(
    id: '9',
    name: '9호선',
    badge: '9',
    color: Color(0xFFBB8336),
    stations: <String>[
      '개화', '김포공항', '공항시장', '신방화', '마곡나루', '양천향교', '가양',
      '증미', '등촌', '염창', '신목동', '선유도', '당산', '국회의사당', '여의도',
      '샛강', '노량진', '노들', '흑석', '동작', '구반포', '신반포', '고속터미널',
      '사평', '신논현', '언주', '선정릉', '삼성중앙', '봉은사', '종합운동장',
      '삼전', '석촌고분', '석촌', '송파나루', '한성백제', '올림픽공원', '둔촌오륜',
      '중앙보훈병원',
    ],
  );

  /// 수인분당선 — 청량리 ~ 인천.
  static const SubwayLine suinBundang = SubwayLine(
    id: 'su-bundang',
    name: '수인분당선',
    badge: '수인',
    color: Color(0xFFF5A200),
    stations: <String>[
      '청량리', '왕십리', '서울숲', '압구정로데오', '강남구청', '선정릉', '선릉',
      '한티', '도곡', '구룡', '개포동', '대모산입구', '수서', '복정', '가천대',
      '태평', '모란', '야탑', '이매', '서현', '수내', '정자', '미금', '오리',
      '죽전', '보정', '구성', '신갈', '기흥', '상갈', '청명', '영통', '망포',
      '매탄권선', '수원', '고색', '오목천', '어천', '야목', '사리', '한대앞',
      '중앙', '고잔', '초지', '안산', '신길온천', '정왕', '오이도', '달월',
      '월곡', '인천논현', '호구포', '남동인더스파크', '원인재', '연수', '송도',
      '인하대', '숭의', '신포', '인천',
    ],
  );

  /// 경의중앙선 — 문산 ~ 지평.
  static const SubwayLine gyeonguiJungang = SubwayLine(
    id: 'gyeongui-jungang',
    name: '경의중앙선',
    badge: '경의',
    color: Color(0xFF77C4A3),
    stations: <String>[
      '문산', '파주', '월롱', '금촌', '금릉', '운정', '야당', '탄현', '일산',
      '풍산', '백마', '곡산', '대곡', '디지털미디어시티', '홍대입구', '공덕',
      '서울역', '용산', '이촌', '서빙고', '한남', '옥수', '응봉', '왕십리',
      '청량리', '회기', '중랑', '상봉', '망우', '양정', '덕소', '도농',
      '양수', '신원', '국수', '아신', '오빈', '양평', '용문', '지평',
    ],
  );

  /// 경춘선 — 상봉 ~ 춘천.
  static const SubwayLine gyeongchun = SubwayLine(
    id: 'gyeongchun',
    name: '경춘선',
    badge: '경춘',
    color: Color(0xFF178C72),
    stations: <String>[
      '상봉', '평내호평', '마석', '대성리', '청평', '상천', '가평', '굴봉산',
      '백양리', '강촌', '김유정', '남춘천', '춘천',
    ],
  );

  /// 공항철도 (AREX) — 서울역 ~ 인천공항2터미널.
  static const SubwayLine arex = SubwayLine(
    id: 'arex',
    name: '공항철도',
    badge: '공항',
    color: Color(0xFF0090D2),
    stations: <String>[
      '서울역', '공덕', '홍대입구', '디지털미디어시티', '마곡나루', '김포공항',
      '계양', '검암', '운서', '공항화물청사', '인천공항1터미널',
      '인천공항2터미널',
    ],
  );

  /// 신분당선 — 강남 ~ 광교.
  static const SubwayLine sinbundang = SubwayLine(
    id: 'sinbundang',
    name: '신분당선',
    badge: '신분',
    color: Color(0xFFD4003B),
    stations: <String>[
      '강남', '양재', '양재시민의숲', '청계산입구', '판교', '정자', '미금',
      '동천', '수지구청', '성복', '상현', '광교중앙', '광교',
    ],
  );

  static const List<SubwayLine> all = <SubwayLine>[
    line1, line1GyeongbuBranch,
    line2, line2SeongsuBranch, line2SinjeongBranch,
    line3, line4, line5, line6, line7, line8, line9,
    suinBundang, gyeonguiJungang, gyeongchun, arex, sinbundang,
  ];

  static SubwayLine byId(String id) =>
      all.firstWhere((SubwayLine l) => l.id == id, orElse: () => line2);
}
