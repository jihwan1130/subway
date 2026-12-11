// 국토교통부 '철도역 빠른 환승 정보' CSV 로 assets/fast_transfers.json 을 만든다.
//
// 1. https://www.data.go.kr/data/15151816/fileData.do 에서 CSV 를 받는다
//    (무료, 이용허락범위 제한 없음, 해마다 갱신).
// 2. node tool/build_fast_transfers.js 받은파일.csv
//
// 결과 한 줄: [호선, 역, 방향, 갈아탈 호선, 갈아탄 뒤 다음 역, '칸-문']
// 방향: '인천' = 그쪽으로 가는 열차, '!인천' = 그 반대로 가는 열차, '*' = 어느 쪽이든
const fs = require('fs');
const path = require('path');

const file = process.argv[2];
if (!file) {
  console.error('CSV 파일 경로를 넣어주세요. 이 파일 맨 위 설명을 봐주세요.');
  process.exit(1);
}
const text = new TextDecoder('euc-kr').decode(fs.readFileSync(file));
const [head, ...lines] = text.split(/\r?\n/).filter(Boolean).map((l) =>
  // 따옴표 안의 쉼표는 나누지 않는다.
  (l.match(/("([^"]|"")*"|[^,]*)(,|$)/g) || []).map((c) => c.replace(/,$/, '').replace(/^"|"$/g, '')));

const operators = new Set(['서울교통공사', '한국철도공사', '공항철도주식회사', '서울시메트로9호선주식회사', '네오트랜스주식회사']);
const lineNames = { 경의중앙: '경의중앙선', 수인분당: '수인분당선', 경춘: '경춘선' };
const lineName = (s) => lineNames[s] || s;
const known = new Set(['1호선', '2호선', '3호선', '4호선', '5호선', '6호선', '7호선', '8호선', '9호선',
  '경의중앙선', '수인분당선', '경춘선', '공항철도', '신분당선']);
// lib/data/exit_guide.dart 의 ExitGuide.plain 과 같은 규칙이어야 한다.
const plain = (name) => {
  const s = String(name || '').replace(/\(.*?\)|\s/g, '');
  return s.length > 2 && s.endsWith('역') ? s.slice(0, -1) : s;
};

const col = Object.fromEntries(head.map((h, i) => [h.replace(/^﻿/, '').trim(), i]));
const groups = new Map();
for (const r of lines) {
  const get = (name) => (r[col[name]] || '').trim();
  if (!operators.has(get('철도운영기관명'))) continue;
  const from = lineName(get('노선명'));
  const to = lineName(get('환승선명'));
  if (!known.has(from) || !known.has(to)) continue;
  const row = {
    from, to,
    station: plain(get('역명')),
    towards: plain(get('종착역명')),
    next: plain(get('환승이후역명')),
    car: get('차량순서'),
    door: get('차량출입문번호'),
  };
  const key = [from, row.station, to, row.next].join('|');
  if (!groups.has(key)) groups.set(key, []);
  groups.get(key).push(row);
}

// 원본에 방향이 비어 있고 두 값이 서로 다른 역 중, 다른 안내로 방향을 확인한 곳.
// 서울역 1호선: 청량리 방면은 10번 칸, 인천·신창 방면은 1번 칸.
const confirmed = { '1호선|서울': { '10-4': '소요산', '1-2': '인천' } };

const out = [];
const skipped = new Set();
for (const rows of groups.values()) {
  const named = [...new Set(rows.map((r) => r.towards).filter(Boolean))];
  const doors = new Set(rows.map((r) => `${r.car}-${r.door}`));
  for (const r of rows) {
    if (!r.car || !r.door) continue; // 맞은편 승강장 등 칸이 없는 곳
    const at = `${r.car}-${r.door}`;
    let towards = r.towards;
    if (!towards) {
      const place = `${r.from}|${r.station}`;
      if (doors.size === 1) towards = '*';
      else if (named.length === 1) towards = `!${named[0]}`;
      else towards = (confirmed[place] || {})[at];
      if (!towards) {
        skipped.add(place); // 방향을 모르면 넣지 않는다 (반대로 알려주면 열차 끝까지 걷게 된다)
        continue;
      }
    }
    out.push([r.from, r.station, towards, r.to, r.next, at]);
  }
}
const unique = [...new Set(out.map((r) => JSON.stringify(r)))];
fs.writeFileSync(path.join(__dirname, '..', 'assets', 'fast_transfers.json'), `[${unique.join(',\n')}]\n`);
console.log(`${unique.length}건 저장, 방향을 몰라 뺀 역: ${[...skipped].join(', ')}`);
