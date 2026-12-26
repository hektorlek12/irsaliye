const C='irsaliye-v29',LIB=['cdnjs.cloudflare.com','cdn.jsdelivr.net','www.gstatic.com'];
self.addEventListener('install',e=>{self.skipWaiting();e.waitUntil(caches.open(C).then(c=>c.addAll(['./','manifest.webmanifest','icon-192.png'])))});
self.addEventListener('activate',e=>e.waitUntil(clients.claim()));
self.addEventListener('fetch',e=>{const q=e.request,u=new URL(q.url),own=u.origin===location.origin,lib=LIB.includes(u.hostname);
 if(q.method!=='GET'||!(own||lib))return; // Supabase istekleri saklanmaz
 const net=()=>fetch(q,own?{cache:'no-cache'}:{}).then(r=>{if(r.ok||r.type==='opaque'){const k=r.clone();caches.open(C).then(c=>c.put(q,k))}return r});
 e.respondWith(own?net().catch(()=>caches.match(q,{ignoreSearch:true})):caches.match(q).then(h=>{const n=net();if(h){n.catch(()=>{});return h}return n}))});
