// 로컬 개발용 지하철 API 서버.
//
// 에뮬레이터·기기에서 Vercel 배포 없이 api/arrival.js, api/position.js 를 그대로 돌린다.
// 서울 열린데이터광장 키는 프로젝트 폴더의 .env.local (git 제외) 에 넣는다:
//
//   SEOUL_SUBWAY_ARRIVAL_API_KEY=발급받은키
//   SEOUL_SUBWAY_POSITION_API_KEY=발급받은키
//
// 실행:  node tool/dev_proxy.js
// 앱:    flutter run --dart-define=SUBWAY_API_BASE_URL=http://10.0.2.2:8787/api
//        (10.0.2.2 = 안드로이드 에뮬레이터에서 본 내 노트북. 웹은 http://localhost:8787/api)
const fs = require('fs');
const http = require('http');
const path = require('path');

const envFile = path.join(__dirname, '..', '.env.local');
if (fs.existsSync(envFile)) {
  for (const line of fs.readFileSync(envFile, 'utf8').split(/\r?\n/)) {
    const m = line.match(/^\s*([A-Z0-9_]+)\s*=\s*(.*?)\s*$/);
    if (m && !process.env[m[1]]) process.env[m[1]] = m[2].replace(/^['"]|['"]$/g, '');
  }
}

const routes = {
  '/api/arrival': require('../api/arrival.js'),
  '/api/position': require('../api/position.js'),
};

const port = Number(process.env.PORT || 8787);

http
  .createServer(async (req, res) => {
    const url = new URL(req.url, 'http://localhost');
    res.setHeader('Access-Control-Allow-Origin', '*');
    const handler = routes[url.pathname];
    if (!handler) {
      res.statusCode = 404;
      res.end('not found');
      return;
    }
    // Vercel 함수가 쓰는 req.query / res.status().json() / res.send() 를 흉내낸다.
    req.query = Object.fromEntries(url.searchParams);
    res.status = (code) => {
      res.statusCode = code;
      return res;
    };
    res.json = (body) => {
      res.setHeader('Content-Type', 'application/json; charset=utf-8');
      res.end(JSON.stringify(body));
    };
    res.send = (body) => res.end(body);

    const started = Date.now();
    try {
      await handler(req, res);
    } catch (err) {
      res.statusCode = 500;
      res.end(String(err));
    }
    // 키는 찍지 않는다 (경로와 역/노선 이름만).
    console.log(
      `${new Date().toLocaleTimeString()} ${url.pathname}${url.search} → ${res.statusCode} (${Date.now() - started}ms)`,
    );
  })
  .listen(port, () => {
    const keys = ['SEOUL_SUBWAY_ARRIVAL_API_KEY', 'SEOUL_SUBWAY_POSITION_API_KEY']
      .map((k) => `${k}: ${process.env[k] ? '있음' : '없음'}`)
      .join(', ');
    console.log(`로컬 지하철 API: http://localhost:${port}/api  (에뮬레이터: http://10.0.2.2:${port}/api)`);
    console.log(`키 ${keys}`);
  });
