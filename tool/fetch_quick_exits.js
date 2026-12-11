// 서울교통공사 빠른하차정보(getFstExit)를 받아 assets/quick_exits.json 을 만든다.
//
// 1. https://data.seoul.go.kr 에서 '일반 인증키' 를 발급받는다 (실시간 지하철 키와 다르다).
// 2. 프로젝트 폴더의 .env.local (git 제외) 에 넣는다:  SEOUL_OPEN_API_KEY=발급받은키
// 3. node tool/fetch_quick_exits.js
//
// 서울교통공사가 운영하는 1~8호선 역만 들어 있다 (코레일·9호선 등은 없음).
const fs = require('fs');
const path = require('path');

const root = path.join(__dirname, '..');
const envFile = path.join(root, '.env.local');
if (fs.existsSync(envFile)) {
  for (const line of fs.readFileSync(envFile, 'utf8').split(/\r?\n/)) {
    const m = line.match(/^\s*([A-Z0-9_]+)\s*=\s*(.*?)\s*$/);
    if (m && !process.env[m[1]]) process.env[m[1]] = m[2].replace(/^['"]|['"]$/g, '');
  }
}
const key = process.env.SEOUL_OPEN_API_KEY;
if (!key) {
  console.error('SEOUL_OPEN_API_KEY 가 없습니다. 이 파일 맨 위 설명을 봐주세요.');
  process.exit(1);
}

// lib/data/exit_guide.dart 의 ExitGuide._plain 과 같은 규칙이어야 한다.
const plain = (name) => {
  const s = String(name || '').replace(/\(.*?\)|\s/g, '');
  return s.length > 2 && s.endsWith('역') ? s.slice(0, -1) : s;
};

(async () => {
  const rows = [];
  for (let start = 1, total = 1; start <= total; start += 1000) {
    const url = `http://openapi.seoul.go.kr:8088/${key}/json/getFstExit/${start}/${start + 999}/`;
    const body = await (await fetch(url, { signal: AbortSignal.timeout(20000) })).json();
    const page = body.response && body.response.body;
    if (!page) throw new Error(`응답 오류: ${JSON.stringify(body.RESULT || body).slice(0, 200)}`);
    total = page.totalCount;
    rows.push(...[].concat((page.items && page.items.item) || []));
  }

  const out = {};
  for (const r of rows) {
    if (!/^\s*\d+\s*-\s*\d+\s*$/.test(r.qckgffVhclDoorNo || '')) continue;
    // 종착역은 방면에 자기 역 이름이 들어 있다. 앱에서는 다음 역이 없으니 비워 둔다.
    const station = plain(r.stnNm);
    const next = plain(r.drtnInfo);
    const k = `${r.lineNm}|${station}|${next === station ? '' : next}`;
    const item = [r.qckgffVhclDoorNo.replace(/\s/g, ''), r.plfmCmgFac || '출구'];
    const list = (out[k] = out[k] || []);
    if (!list.some((x) => x[0] === item[0] && x[1] === item[1])) list.push(item);
  }
  const order = (s) => s.split('-').reduce((a, n) => a * 10 + Number(n), 0);
  for (const list of Object.values(out)) list.sort((a, b) => order(a[0]) - order(b[0]));
  fs.writeFileSync(path.join(root, 'assets', 'quick_exits.json'), `${JSON.stringify(out)}\n`);
  console.log(`${rows.length}건 → ${Object.keys(out).length}개 역·방향 저장`);
})().catch((err) => {
  // 주소에 키가 들어 있으니 메시지만 찍는다.
  console.error(String(err.message).split(key).join('***'));
  process.exit(1);
});
