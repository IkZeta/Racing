// Recorre la oficina en Edge o Chrome sin ventana, con datos simulados. No usa cuentas ni la pizarra real.
// node roadmap/test_vista.mjs [escena|uso|todo] [carpeta de capturas]
// Las dos partes son independientes y pueden ejecutarse a la vez.
import {spawn} from 'node:child_process';
import {createServer} from 'node:http';
import {existsSync,mkdirSync,mkdtempSync,readFileSync,rmSync,writeFileSync} from 'node:fs';
import {tmpdir} from 'node:os';
import {join,resolve} from 'node:path';

const here=import.meta.dirname,part=process.argv[2]||'todo',out=process.argv[3]&&resolve(process.argv[3]);
if(!['escena','uso','todo'].includes(part))throw Error('Parte desconocida: '+part);
if(out)mkdirSync(out,{recursive:true});
const exe=[process.env.NAVEGADOR,'C:/Program Files (x86)/Microsoft/Edge/Application/msedge.exe',
 'C:/Program Files/Google/Chrome/Application/chrome.exe','/usr/bin/chromium','/usr/bin/google-chrome'].find(p=>p&&existsSync(p));
if(!exe)throw Error('Indica el navegador en NAVEGADOR');
const wait=ms=>new Promise(r=>setTimeout(r,ms));
const check=(ok,text)=>{if(!ok)throw Error('Fallo: '+text);console.log('·',text)};

const now=Math.floor(Date.now()/1000),key='a'.repeat(64);
const api={
 quotas:{codex:[{label:'5 horas',remaining:62,at:now,reset:now+9000}],claude:[{label:'Semana',remaining:18,at:now,reset:now+90000}]},
 jobs:[
  {id:'a'.repeat(12),agent:'claude',status:'Ejecutando',prompt:'Mejora la oficina <img src=x onerror=window.mal=1>',at:now-754,branch:'claude/nota-x',answer:''},
  {id:'b'.repeat(12),agent:'codex',status:'Respuesta',prompt:'Revisa la isla',share:'Reparto: principal.',at:now-9000,end:now-8000,branch:'codex-local/nota-y',answer:'**Listo** <b>sin</b> fallos.\n\n- Uno\n- Dos\n\n| A | B |\n|---|---|\n| 1 | 2 |\n\n[malo](javascript:window.mal=2) [bueno](https://example.org)'}],
 updates:[{id:'c'.repeat(12),agent:'claude',at:now-600,branch:'claude/prueba',title:'T000 Entrega de prueba',body:'Pruebas OK'}],seen:[]};
const posts=[];
const server=createServer((q,s)=>{
 if(q.url==='/api'){let body='';q.on('data',d=>body+=d);q.on('end',()=>{if(q.method==='POST')posts.push(JSON.parse(body))});s.setHeader('Content-Type','application/json');return s.end(JSON.stringify(q.method==='GET'?api:{ok:true}))}
 s.setHeader('Content-Type','text/html; charset=utf-8');
 s.setHeader('Content-Security-Policy',"default-src 'none'; script-src 'unsafe-inline'; style-src 'unsafe-inline'; img-src data:; connect-src 'self'");s.end(readFileSync(join(here,'index.html')));
});
await new Promise(r=>server.listen(0,'127.0.0.1',r));
const profile=mkdtempSync(join(tmpdir(),'rafaga-vista-'));
const browser=spawn(exe,['--headless=new','--mute-audio','--no-first-run','--enable-unsafe-swiftshader','--use-angle=swiftshader',
 '--remote-debugging-port=0','--user-data-dir='+profile,'about:blank'],{windowsHide:true,stdio:'ignore'});
let id=0;const calls=new Map(),errors=[];
try{
 const file=join(profile,'DevToolsActivePort');
 for(let i=0;i<100&&!existsSync(file);i++)await wait(100);
 await wait(200);
 const port=readFileSync(file,'utf8').split('\n')[0];
 const page=(await (await fetch('http://127.0.0.1:'+port+'/json')).json()).find(p=>p.type==='page');
 const ws=new WebSocket(page.webSocketDebuggerUrl);
 await new Promise((r,j)=>{ws.onopen=r;ws.onerror=j});
 ws.onmessage=e=>{
  const m=JSON.parse(e.data);
  if(m.id){const [r,j]=calls.get(m.id);calls.delete(m.id);m.error?j(Error(m.error.message)):r(m.result)}
  if(m.method==='Runtime.exceptionThrown')errors.push(m.params.exceptionDetails.exception?.description||m.params.exceptionDetails.text);
  if(m.method==='Runtime.consoleAPICalled'&&['error','warning'].includes(m.params.type))errors.push(m.params.args.map(a=>a.value??a.description).join(' '));
 };
 const send=(method,params={})=>new Promise((r,j)=>{calls.set(++id,[r,j]);ws.send(JSON.stringify({id,method,params}))});
 const run=async expression=>{
  const r=await send('Runtime.evaluate',{expression,awaitPromise:true,returnByValue:true});
  if(r.exceptionDetails)throw Error(r.exceptionDetails.exception?.description);
  return r.result.value;
 };
 const size=(width,height,mobile=false)=>send('Emulation.setDeviceMetricsOverride',{width,height,deviceScaleFactor:1,mobile});
 const shot=async name=>{if(out)writeFileSync(join(out,name+'.png'),Buffer.from((await send('Page.captureScreenshot')).data,'base64'))};
 const press=async(code,ms=60)=>{
  await run(`document.body.dispatchEvent(new KeyboardEvent('keydown',{code:'${code}',bubbles:true}))`).catch(()=>{});
  await wait(ms);await run(`document.body.dispatchEvent(new KeyboardEvent('keyup',{code:'${code}',bubbles:true}))`);
 };
 await send('Runtime.enable');await send('Page.enable');await size(1200,675);
 await send('Page.navigate',{url:'http://127.0.0.1:'+server.address().port+'/#local='+key});
 for(let i=0;i<150&&!await run(`document.readyState==='complete'&&typeof scene!=='undefined'&&!!scene`);i++)await wait(200);
 await steps({run,shot,press,size,wait,check,send});
 check(!errors.length,'sin errores en la consola'+(errors.length?': '+errors.join(' | '):''));
 console.log('Oficina OK');
}finally{
 browser.kill();server.close();server.closeAllConnections();
 await wait(700);
 try{rmSync(profile,{recursive:true,force:true,maxRetries:5,retryDelay:300})}catch{}
}

async function steps({run,shot,press,size,wait,check,send}){
 const text=id=>run(`document.getElementById('${id}').textContent`);
 const click=q=>run(`document.querySelector('${q}').click()`);
 const until=async(expression,label,ms=9000)=>{
  for(const end=Date.now()+ms;Date.now()<end;await wait(60))if(await run(expression))return check(true,label);
  check(false,label);
 };
 const drawn=async()=>{const from=await run('scene.stats().frame');await until(`scene.stats().frame>${from+3}`,'se dibuja')};
 const look=async(...at)=>{await run(`scene.view(${at})`);await wait(130);await drawn()};
 check(await run(`!!scene&&!document.getElementById('office').classList.contains('flat')`),'la escena 3D arranca');
 await run(`document.getElementById('quality')||(document.cookie='rafaga=1_0_1_0; path=/')`);
 if(part!=='uso')await room();
 if(part!=='escena')await usage();

 async function room(){
  await until('scene.stats().still','termina la entrada');await shot('entrada');
  for(const [name,at,hint,opens] of [['pizarra',[2.6,-1.7,-1.57],'Abrir la pizarra','notes'],['novedades',[-2.6,-1.7,1.57],'Leer las novedades','updates'],
   ['central',[0,-1,0,.1],'Ver las tareas','work'],['cuotas',[-4.1,-2.6,0,.2],'Consultar las cuotas','Cuota restante'],['puesto',[-1.35,2.28,.44,-.2],'Ver el puesto de Codex Local','Codex Local']]){
   await look(...at);
   check((await text('prompt3d')).endsWith(hint),name+': aviso «'+hint+'»');await shot(name);
   await press('KeyE');await wait(60);
   check(await run(`tab==='${opens}'||(document.getElementById('card').open&&document.getElementById('info').textContent.includes('${opens}'))`),name+': E lo abre');
   await click('#close');await run(`change('office')`);
  }
  const busy=await run(`[...document.querySelectorAll('.tag.working small')].map(e=>e.textContent).join()`);
  check(busy==='Pizarra en curso','un único puesto ocupado');
  // Mobiliario y mampara detienen el paso; el pasillo comunica las dos salas.
  await look(-4,3.2,Math.PI);await press('KeyW',1700);let at=await run('scene.stats()');check(at.z>3.35&&at.z<3.56,'la barra detiene el paso');
  await look(0,3,Math.PI);await run(`document.body.dispatchEvent(new KeyboardEvent('keydown',{code:'KeyW',bubbles:true}))`);await until('scene.stats().z>4.9','el pasillo está libre',15000);await press('KeyW');
  await click('#home');await until('scene.stats().still&&Math.abs(scene.stats().z-4.18)<.01','volver a la entrada');
  await click('#spots button:nth-child(3)');await until('scene.stats().still&&scene.stats().z>4.7','el plano lleva al archivo');await shot('archivo');
  await click('#light');check(await run(`document.getElementById('light').getAttribute('aria-pressed')==='true'&&document.cookie.includes('_1')`),'las luces cambian y se recuerdan');
  await look(0,4.18,0,-.13);await wait(900);await shot('noche');
  console.log('  dibujo:',JSON.stringify(await run('scene.stats()')));
  for(const v of await run('versions')){
   await run(`{const s=document.getElementById('version');s.value='${v}';s.dispatchEvent(new Event('change'))}`);await drawn();
   check(await run(`document.querySelectorAll('#spots button').length===team.length`),'versión '+v+': un puesto por responsable');
  }
  await size(390,780,true);await run('scene.view(0,6.51,0,-.08)');await drawn();await shot('movil');
 }
 async function usage(){
  await press('Digit3');check(await run(`tab==='notes'`),'la tecla 3 abre la pizarra');
  await click('[data-start=fix]');check((await run(`document.getElementById('prompt').value`)).startsWith('Qué ocurre'),'las plantillas rellenan el encargo');
  await click('[data-agent=both]');
  await run(`document.getElementById('prompt').value='Prueba';document.getElementById('prompt').dispatchEvent(new KeyboardEvent('keydown',{key:'Enter',ctrlKey:true,cancelable:true}))`);
  await until(`document.getElementById('feedback').textContent.startsWith('Encargo registrado')`,'Ctrl+Intro envía');
  const sent=posts.find(p=>p.prompt);check(posts.filter(p=>p.prompt).length===1&&sent.prompt==='Prueba'&&sent.target==='both','se envía una vez, con su destinatario');
  await click('[data-jobs=on]');check(await run(`document.querySelectorAll('#jobs details').length===1`),'filtro de encargos en marcha');
  await click('[data-jobs=""]');await run(`document.querySelectorAll('#jobs details').forEach(d=>d.open=true)`);await shot('pizarra-web');
  await click('[data-reuse]');check((await run(`document.getElementById('prompt').value`)).includes('<img'),'se recupera el texto de un encargo');
  check(await run(`window.mal===undefined&&!document.querySelector('#jobs img')&&!document.querySelector('[href^="javascript"]')`),'los textos no se ejecutan como HTML');
  check(await run(`!!document.querySelector('#jobs table')&&!!document.querySelector('#jobs li')&&document.querySelector('#jobs a').href==='https://example.org/'`),'las respuestas conservan su formato');
  await run('document.activeElement.blur()');await press('Digit4');check(await run(`tab==='updates'`)&&await run(`document.querySelectorAll('.new').length>0`),'Novedades marca lo no leído');
  await until(`${'!'}document.getElementById('fresh').textContent`,'el contador se vacía');
  check(posts.some(p=>p.seen?.includes('c'.repeat(12))),'lo leído se guarda');
  await click('[data-feed=codex]');check((await text('feed')).includes('No hay actualizaciones'),'filtro de actualizaciones');await click('[data-feed=""]');await shot('novedades-web');
  await run(`document.dispatchEvent(new KeyboardEvent('keydown',{code:'KeyK',ctrlKey:true}))`);
  await run(`{const n=document.getElementById('needle');n.value='permisos pizarra';n.oninput()}`);await shot('buscador');
  await run(`document.getElementById('needle').dispatchEvent(new KeyboardEvent('keydown',{key:'Enter',bubbles:true}))`);
  check((await text('info')).includes('Criterio de cierre'),'el buscador abre una tarea');await click('#close');
  await press('Digit2');check(await run(`document.querySelectorAll('#board .task').length===list.length`),'el tablero conserva todas las tareas');await shot('tareas');
  await click('#quota');check((await text('info')).includes('62 %'),'cuotas');await click('#close');
  await run(`change('office');document.getElementById('options').click()`);check(await run(`!!document.getElementById('sense')&&!!document.getElementById('invert')&&!!document.getElementById('quality')`),'opciones');await click('#close');
  await size(390,780,true);await run(`change('notes')`);await wait(100);await shot('movil-pizarra');
  check(await run(`document.documentElement.scrollWidth<=390&&document.getElementById('notes').scrollWidth<=390`),'el móvil no desborda');
  // Sin WebGL queda el directorio.
  await send('Page.addScriptToEvaluateOnNewDocument',{source:'HTMLCanvasElement.prototype.getContext=()=>null'});
  await send('Page.reload');await wait(500);
  await until(`document.readyState==='complete'&&document.getElementById('office')?.classList.contains('flat')`,'sin WebGL aparece el directorio');
  check(await run(`document.querySelectorAll('#fallback .person').length===team.length`),'el directorio lista a todo el equipo');
  errors.splice(0,errors.length,...errors.filter(e=>!/WebGL|Modo directorio/.test(e)));
 }
}
