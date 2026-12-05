// 전투 화면 개선 A~D (claude/PROTO_BATTLE_UI.md · 0.0.12): 성주 준비도(bossReady)·진 기록(bossLossRec)·기다림(bossHold)·
// 화력 알림 이유(pwrReason)·졌을 때 강화 3개(bossUps)가 웹과 앱에서 같은 값인지 비교할 정답 값.
//   node tools/parity/make_bui_fixtures.js          → app/test/fixtures/bui_parity.json 갱신
//   node tools/parity/make_bui_fixtures.js --check  → 최신인지만 확인
'use strict';
const fs = require('fs');
const path = require('path');
const { loadWeb } = require('./load_web.js');

const WP = JSON.parse(fs.readFileSync(path.join(__dirname, '..', '..', 'app', 'test', 'fixtures', 'web_parity.json'), 'utf8'));
const w = loadWeb({ now: WP.now });
const J = (x) => JSON.parse(JSON.stringify(x, (k, v) => (typeof v === 'number' && !isFinite(v) ? 'inf' : v)));
const saves = WP.saves;
const out = { now: WP.now, cases: {} };
for (const [name, sv] of Object.entries(saves)) {
  w.setS(w.run(`hydrate(${JSON.stringify(sv)})`));
  const r = {};
  const rd = () => w.run('(()=>{const r=bossReady();return {st:r.st,dps:r.dps,k:r.k,hp:r.hp,lim:r.lim,eta:r.eta}})()');
  r.ready0 = J(rd());
  r.hold0 = w.run('bossHold(fightSt())');
  // 두 번 짐: 성주 체력 60%·남은 시간 4초 → 40%·0초
  const st = r.ready0.st;
  r.loss1 = J(w.run(`(()=>{const hp=monHp(${st},true);bossT=4;return bossLossRec({hp:hp*0.6,max:hp})})()`));
  r.loss2 = J(w.run(`(()=>{const hp=monHp(${st},true);bossT=0;return bossLossRec({hp:hp*0.4,max:hp})})()`));
  r.ready2 = J(rd());
  r.hold2 = w.run('bossHold(fightSt())');
  r.auto0 = w.run('(S.bossAuto=false, bossHold(fightSt()))');
  w.run('delete S.bossAuto');
  r.ups = J(w.run('bossUps().map(u=>({n:u.n,cost:u.cost,g:u.g}))'));
  r.save = J(w.run('S.bossLoss'));
  // 화력 알림 이유: 단련 공격 +12 · 첫 동료 레벨 +3 · 편성 그대로
  r.why = w.run(`(()=>{const a=pwrSig();S.up.atk+=12;const id=members().find(x=>x!=='kael'&&x!==CHIEF);if(id)S.lv[id]=(S.lv[id]||1)+3;const b=pwrSig();return [pwrReason(a,b), b.dps/a.dps]})()`);
  out.cases[name] = r;
}
const txt = JSON.stringify(out) + '\n';
const file = path.join(__dirname, '..', '..', 'app', 'test', 'fixtures', 'bui_parity.json');
if (process.argv.includes('--check')) {
  if ((fs.existsSync(file) ? fs.readFileSync(file, 'utf8') : '') !== txt) {
    console.error('bui_parity.json 이 index.html 과 맞지 않아요. node tools/parity/make_bui_fixtures.js 를 실행해 갱신하세요.');
    process.exit(1);
  }
  console.log('bui_parity.json 최신 상태');
} else {
  fs.writeFileSync(file, txt);
  console.log('저장:', path.relative(process.cwd(), file), (txt.length / 1024).toFixed(0) + 'KB');
}
