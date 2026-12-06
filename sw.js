/* 왕이 되는 그날까지 — 웹 게임은 2026-12 문을 닫음. 예전에 설치된 서비스 워커를 스스로 지우는 파일 (tools/build_sw.py 쓰지 말 것) */
self.addEventListener('install',()=>self.skipWaiting());
self.addEventListener('activate',e=>{e.waitUntil((async()=>{
  for(const k of await caches.keys())await caches.delete(k);
  await self.registration.unregister();
  for(const c of await self.clients.matchAll({type:'window'}))try{c.navigate(c.url)}catch(_){}
})())});
