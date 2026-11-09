// 서울 열린데이터광장 실시간 도착정보 프록시.
//
// 키는 서버(Vercel 프로젝트 환경변수)에만 있고 클라이언트로 내려가지 않는다.
// 같은 역을 짧은 시간 안에 여러 사용자가 조회해도 Vercel CDN 캐시가
// 흡수하도록 Cache-Control 을 걸어 서울 API 호출 횟수를 줄인다.
// Vercel 서버리스 함수의 req.query 는 멀티바이트(한글) 쿼리 파라미터를
// 깨뜨려 전달하는 경우가 있어, req.url 원본을 WHATWG URL로 직접 파싱한다.
function readQuery(req) {
  const parsed = new URL(req.url, 'http://internal');
  return parsed.searchParams;
}

module.exports = async (req, res) => {
  const query = readQuery(req);
  const station = query.get('station');
  if (!station) {
    res.status(400).json({ error: 'station 쿼리 파라미터가 필요합니다.' });
    return;
  }

  const key = process.env.SEOUL_SUBWAY_ARRIVAL_API_KEY;
  if (!key) {
    res.status(500).json({ error: 'SEOUL_SUBWAY_ARRIVAL_API_KEY 가 설정되지 않았습니다.' });
    return;
  }

  const url =
    `http://swopenapi.seoul.go.kr/api/subway/${key}/json/realtimeStationArrival/0/5/` +
    encodeURIComponent(station);

  if (query.get('debug') === '1') {
    res.status(200).json({
      rawUrl: req.url,
      stationRaw: station,
      stationCharCodes: Array.from(station).map((c) => c.codePointAt(0)),
      keyLength: key.length,
      keyPrefix: key.slice(0, 4),
      url,
    });
    return;
  }

  try {
    const upstream = await fetch(url, { signal: AbortSignal.timeout(8000) });
    const body = await upstream.text();
    res.setHeader('Cache-Control', 'public, s-maxage=20, stale-while-revalidate=60');
    res.setHeader('Content-Type', 'application/json; charset=utf-8');
    res.status(upstream.status).send(body);
  } catch (err) {
    res.status(502).json({ error: '서울 열린데이터광장 호출에 실패했습니다.', message: String(err) });
  }
};
