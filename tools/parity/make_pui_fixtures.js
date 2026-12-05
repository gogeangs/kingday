// 원정대 화면 개선 A~C (claude/PROTO_PARTY_UI.md · 0.0.12): 추천 편성 전투력(autoPick·autoGain)·출전 바꾸기(swapGain)·
// 카드 도감 「곧 만날 동료」 순서(soonList)·만난 동료 수(metCount)가 웹과 앱에서 같은지 비교할 정답 값.
//   node tools/parity/make_pui_fixtures.js          → app/test/fixtures/pui_parity.json 갱신
//   node tools/parity/make_pui_fixtures.js --check  → 최신인지만 확인
'use strict';
const fs = require('fs');
const path = require('path');
const { loadWeb } = require('./load_web.js');

const WP = JSON.parse(fs.readFileSync(path.join(__dirname, '..', '..', 'app', 'test', 'fixtures', 'web_parity.json'), 'utf8'));
const w = loadWeb({ now: WP.now });
const J = (x) => JSON.parse(JSON.stringify(x));
const out = { now: WP.now, cases: {} };
// 저장마다 + 동료를 더 모은 변형 (대기 동료·카드·유니크 조건이 있게)
const extra = {
  more: { base: 'late', add: { rec: { daisy: 3, luka: 2, oscar: 1, gemgem: 2, nella: 1, brida: 3 }, cards: { gordon: 12, polly: 29, bao: 5, flora: 1 }, retires: 3, lv: { daisy: 70, oscar: 40 } } },
};
const cases = Object.assign({}, ...Object.keys(WP.saves).map((k) => ({ [k]: WP.saves[k] })));
for (const [k, v] of Object.entries(extra)) cases[k] = Object.assign(J(WP.saves[v.base]), v.add, { rec: Object.assign({}, WP.saves[v.base].rec || {}, v.add.rec) });
for (const [name, sv] of Object.entries(cases)) {
  w.setS(w.run(`hydrate(${JSON.stringify(sv)})`));
  out.cases[name] = {
    save: sv,
    power: w.run('power()'),
    pick: J(w.run('autoPick()')),
    gain: w.run('autoGain()'),
    gainTx: w.run('pctTx(autoGain())'),
    swap: J(w.run(`Object.fromEntries(JSLOT.filter(j=>j!=='kael').flatMap(j=>jobMembers(j)).map(id=>[id,swapGain(id)]))`)),
    soon: J(w.run('soonList()')),
    met: J(w.run('metCount()')),
    partyAfter: J(w.run('S.party || null')),
  };
}
const txt = JSON.stringify(out) + '\n';
const file = path.join(__dirname, '..', '..', 'app', 'test', 'fixtures', 'pui_parity.json');
if (process.argv.includes('--check')) {
  if ((fs.existsSync(file) ? fs.readFileSync(file, 'utf8') : '') !== txt) {
    console.error('pui_parity.json 이 index.html 과 맞지 않아요. node tools/parity/make_pui_fixtures.js 를 실행해 갱신하세요.');
    process.exit(1);
  }
  console.log('pui_parity.json 최신 상태');
} else {
  fs.writeFileSync(file, txt);
  console.log('저장:', path.relative(process.cwd(), file), (txt.length / 1024).toFixed(0) + 'KB');
}
