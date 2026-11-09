// 서울 열린데이터광장 실시간 열차 위치 프록시.
//
// arrival.js 와 동일한 이유로 키는 서버에만 두고, 응답은 CDN 에 짧게
// 캐시해 같은 노선을 조회하는 여러 사용자가 호출 한 번을 나눠 쓰게 한다.
module.exports = async (req, res) => {
  const line = req.query.line;
  if (!line || typeof line !== 'string') {
    res.status(400).json({ error: 'line 쿼리 파라미터가 필요합니다.' });
    return;
  }

  const key = process.env.SEOUL_SUBWAY_POSITION_API_KEY;
  if (!key) {
    res.status(500).json({ error: 'SEOUL_SUBWAY_POSITION_API_KEY 가 설정되지 않았습니다.' });
    return;
  }

  const url =
    `http://swopenapi.seoul.go.kr/api/subway/${key}/json/realtimePosition/0/100/` +
    encodeURIComponent(line);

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
