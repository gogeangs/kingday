// 신년축제(윷놀이 판·복주머니·출석·등불 상점·새해 첫날·설날·전투 등불·윷)를 웹 코드로 그대로 돌려
// 앱(core/event.dart)과 비교할 정답 값을 만든다. 같은 난수(mulberry32)·같은 날짜·같은 조작 순서.
//   node tools/parity/make_ny_fixtures.js          → app/test/fixtures/ny_parity.json 갱신
//   node tools/parity/make_ny_fixtures.js --check  → 최신인지만 확인
'use strict';
const fs = require('fs');
const path = require('path');
const { loadWeb } = require('./load_web.js');

const KST = (y, m, d, h = 12) => Date.UTC(y, m - 1, d, h - 9);
const w = loadWeb({ now: KST(2027, 1, 1) });
const ID = 'newyear2027';
w.ctx.renderAll = () => {};
w.ctx.performance = { now: () => 0 };
w.run('titleOpen = false');
const J = (x) => JSON.parse(JSON.stringify(x === undefined ? null : x));
const q = (x) => JSON.stringify(x);
const base = JSON.parse(fs.readFileSync(path.join(__dirname, '..', '..', 'app', 'test', 'fixtures', 'web_parity.json'), 'utf8')).saves;

// 상태 한 장 (앱 테스트가 같은 칸을 비교)
function snap() {
  return J(
    w.run(`(()=>{const e=S.evs&&S.evs.${ID};return {ev:e?{sf:e.sf,day:e.day,att:e.att,shop:e.shop,yut:e.yut,bok:e.bok,first:e.first,hi:e.hi}:null,
      cards:S.cards||{},gem:S.gem,ore:(S.items&&S.items.ore)||0,tbox:(S.tix&&S.tix.box)||0,gold:S.gold,bd:S.bdUnl||{},pf:S.pfUnl||{},seol:S.seol||null}})()`)
  );
}

// 조작 하나 (앱 테스트도 같은 이름으로)
function op(o) {
  const [k, a] = o.split(':');
  switch (k) {
    case 'day': {
      w.setNow(w.run('Date.now()') + Number(a) * 864e5);
      return null;
    }
    case 'daily': return w.run(`yutDaily(EVT.${ID})`), null;
    case 'first': return w.run(`evFirstSheet(${q(ID)})`), null;
    case 'kill': return w.run(`evKill(${a})`), null;
    case 'idle': return w.run(`evIdle(${a})`);
    case 'att': return w.run(`evAttClaim(${q(ID)})`), null;
    case 'bok': return w.run(`bokGo(${q(ID)}, ${q(a)})`), null;
    case 'yut': {
      // 한 번 던지기는 yutThrow 결과를 함께 남김 (말 길·멈춘 칸·바퀴)
      if (a === 'all') return w.run(`yutGo(${q(ID)}, true)`), null;
      const r = w.run(`(()=>{const e=evToday(evS(${q(ID)}));if(evBack(e)||!yutCan(EVT.${ID})||e.yut.n<=0)return null;const r=yutThrow(${q(ID)});evGive(${q(ID)}, r.got);return {res:r.res.n,flat:r.flat,from:r.from,path:r.path,cell:r.cell,lap:r.lap}})()`);
      return J(r);
    }
    case 'buy': return w.run(`evBuy(${q(ID)}, ${q(a)})`), null;
    case 'seol': return w.run('seolCheck()'), null;
    case 'set': {
      const [f, v] = a.split('=');
      return w.run(`(()=>{const e=evS(${q(ID)});${f}=${v}})()`), null;
    }
    case 'rate': return J(w.run('({rate:goldRate(),idle:idleGold(3600),mul:evGoldMul()})'));
  }
  throw new Error('모르는 조작 ' + o);
}

const YUTS = Array.from({ length: 40 }, () => 'yut:1');
const CASES = {
  // 1/1: 새해 첫날 선물 → 매일 윷 → 사냥 → 출석 → 복주머니 → 윷 여러 번 (첫날 선물 윷 5 · 복 5)
  firstday: { save: 'mid', at: KST(2027, 1, 1, 9), seed: 11, steps: ['first', 'first', 'daily', 'daily', 'kill:250', 'kill:30', 'att', 'att', 'bok:free', 'bok:free', 'bok:one', 'bok:all', ...YUTS.slice(0, 12)] },
  // 중간 날들: 하루씩 넘기며 매일 윷·출석·무료 복주머니·사냥 → 모두 던지기 · 상점
  days: {
    save: 'late',
    at: KST(2027, 1, 3, 20),
    seed: 22,
    steps: [
      ...[0, 1, 2, 3, 4, 5, 6, 7].flatMap((d) => [...(d ? ['day:1'] : []), 'daily', 'att', 'bok:free', 'kill:230', 'idle:7200', 'yut:all', 'bok:all']),
      'set:e.sf=5000',
      'buy:mong', 'buy:mong', 'buy:mong', 'buy:frame', 'buy:frame', 'buy:badge', 'buy:yut', 'buy:yut', 'buy:yut', 'buy:yut', 'buy:yut', 'buy:yut',
      'buy:lcard', 'buy:gem', 'buy:tbox', 'buy:ore', 'day:1', 'buy:yut', 'yut:all',
    ],
  },
  // 윷만 많이: 지름길·바퀴 보상(1·3·5·7·10·12바퀴)·윷/모 한 번 더 — 한 번씩 던져 말 길을 비교
  laps: { save: 'mid', at: KST(2027, 1, 8), seed: 33, steps: ['set:e.yut.n=160', ...Array.from({ length: 170 }, () => 'yut:1')] },
  laps2: { save: 'late', at: KST(2027, 1, 9), seed: 44, steps: ['set:e.yut.n=90', ...Array.from({ length: 30 }, () => 'yut:1'), 'yut:all'] },
  // 시계 되돌림: 하루 뒤 → 이틀 앞으로 돌리면 윷·출석·복주머니 없음
  back: { save: 'mid', at: KST(2027, 1, 12), seed: 55, steps: ['daily', 'att', 'bok:free', 'day:-2', 'daily', 'att', 'bok:free', 'set:e.yut.n=3', 'yut:1', 'kill:300', 'day:3', 'daily', 'att'] },
  // 상점만 열린 때 (1/25): 윷·출석은 막히고 복주머니 열기·상점은 됨
  shoponly: { save: 'late', at: KST(2027, 1, 25), seed: 66, steps: ['set:e.yut.n=4', 'set:e.bok.n=3', 'set:e.sf=900', 'daily', 'att', 'yut:1', 'bok:free', 'bok:all', 'buy:mong', 'buy:yut', 'kill:300'] },
  // 설날 2/6~2/8: 사흘 선물 · 떡국 골드 +30% · 하루 두 번은 없음
  seol: { save: 'late', at: KST(2027, 2, 5, 22), seed: 77, steps: ['rate', 'seol', 'day:1', 'rate', 'seol', 'seol', 'day:1', 'seol', 'day:1', 'seol', 'rate', 'day:1', 'seol', 'rate'] },
  // 영지 10 전: 아무것도 안 됨
  locked: { save: 'g2', at: KST(2027, 1, 1, 10), seed: 88, steps: ['first', 'daily', 'kill:300', 'att', 'bok:free', 'yut:1'] },
};

const out = { cases: {} };
for (const [name, cs] of Object.entries(CASES)) {
  w.setNow(cs.at);
  w.setSeed(cs.seed);
  w.setS(w.run(`hydrate(${JSON.stringify(base[cs.save])})`));
  w.run('S.started = S.started || 1');
  const steps = [];
  for (const st of cs.steps) {
    const r = op(st);
    steps.push({ op: st, r: r === undefined ? null : r, after: snap() });
  }
  out.cases[name] = { save: cs.save, at: cs.at, seed: cs.seed, steps };
}

const txt = JSON.stringify(out, null, 0) + '\n';
const file = path.join(__dirname, '..', '..', 'app', 'test', 'fixtures', 'ny_parity.json');
if (process.argv.includes('--check')) {
  const cur = fs.existsSync(file) ? fs.readFileSync(file, 'utf8') : '';
  if (cur !== txt) {
    console.error('ny_parity.json 이 index.html 과 맞지 않아요. node tools/parity/make_ny_fixtures.js 를 실행해 갱신하세요.');
    process.exit(1);
  }
  console.log('ny_parity.json 최신 상태');
} else {
  fs.writeFileSync(file, txt);
  console.log('저장:', path.relative(process.cwd(), file), (txt.length / 1024).toFixed(0) + 'KB');
}
