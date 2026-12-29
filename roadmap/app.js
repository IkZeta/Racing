const $=id=>document.getElementById(id);
const esc=x=>String(x).replaceAll('&','&amp;').replaceAll('<','&lt;').replaceAll('>','&gt;').replaceAll('"','&quot;');
const unique=a=>[...new Set(a)], done=a=>a.filter(t=>t.status==='Hecho').length;
const pct=a=>Math.round(100*done(a)/a.length)+'%';
const paths={
 box:'M12 2 2 7v10l10 5 10-5V7L12 2Zm0 20V12M2 7l10 5 10-5M7 5l10 5',
 tasks:'m2 6 2 2 4-5M11 6h11M2 13l2 2 4-5m3 3h11M2 20h5m4 0h11',
 pen:'M4 3h9M4 3v18h16v-8M9 15l1-4L19 2l3 3-9 9-4 1Zm8-11 3 3',
 git:'M6 8a3 3 0 1 1 0-6 3 3 0 1 1 0 6Zm0 14a3 3 0 1 1 0-6 3 3 0 1 1 0 6Zm0-6V8m0 8c0-6 12 0 12-8m0 0a3 3 0 1 1 0-6 3 3 0 1 1 0 6Z',
 gauge:'M3 19a10 10 0 1 1 18 0ZM12 14l5-6M5 12h1m6-7v1m6 6h1',
 home:'M2 11 12 2l10 9M5 9v12h5v-6h4v6h5V9',full:'M3 9V3h6m6 0h6v6m0 6v6h-6m-6 0H3v-6',
 sun:'M17 12a5 5 0 1 1-10 0 5 5 0 1 1 10 0ZM12 2v2m0 16v2M2 12h2m16 0h2M5 5l1 1m12 12 1 1M5 19l1-1M18 6l1-1',
 users:'M13 8a4 4 0 1 1-8 0 4 4 0 1 1 8 0ZM2 21v-2c0-6 14-6 14 0v2m1-17q6 4 0 8m1 3q4 1 4 6',
 mouse:'M5 9a7 7 0 1 1 14 0v6a7 7 0 1 1-14 0Zm7-3v4',close:'M5 5l14 14m0-14L5 19',
 send:'M2 9 22 2l-7 20-4-10L2 9Zm9 3L22 2',right:'m9 5 7 7-7 7',
 menu:'M4 6h16M4 12h16M4 18h16',code:'m8 6-6 6 6 6m8-12 6 6-6 6M14 4l-4 16',star:'M12 2v20M2 12h20M5 5l14 14M5 19 19 5M8 3l8 18M3 16l18-8M16 3 8 21M3 8l18 8'
};
const icon=k=>'<svg aria-hidden="true" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="1.85" stroke-linecap="round" stroke-linejoin="round"><path d="'+paths[k]+'"/></svg>';
document.querySelectorAll('[data-ico]').forEach(b=>b.insertAdjacentHTML('afterbegin',icon(b.dataset.ico)));
const states=['Hecho','En curso','Comprometido','Provisional'];
const repo='https://github.com/IkZeta/Racing/';
const link=(v,title)=>'<a target="_blank" rel="noopener" href="'+repo+'commit/'+encodeURIComponent(v)+'">'+esc(title)+' ↗</a>';
const badge=t=>'<strong class="badge '+(t.delivery&&!t.commit?'review':'s'+states.indexOf(t.status))+'">'+(t.delivery&&!t.commit?'Por revisar':esc(t.status))+'</strong>';
const row=t=>'<button class="task" data-id="'+esc(t.id)+'"><span>'+esc(t.title)+'<small>'+esc(t.id+' · '+t.owner)+'</small></span>'+badge(t)+'</button>';
const palette=['#58e9cb','#ffa07c','#93bdff','#d79afb','#ffd25c','#b3e984'];
const images=['cerezos','surf','orilla','cristales','lava','adelantamiento'];
const symbol=i=>'<span class="symbol" style="--accent:'+palette[i]+'">'+icon(['code','star','box','pen','git','tasks'][i])+'</span>';
let running=[];
const agentId=name=>name==='Claude Code'?'claude':name==='Codex Local'||name==='Codex'&&!team.some(p=>p.name==='Codex Local')?'codex':'';
let list,team,scene,tab,filter='',owner='',expand=false,search='',fromDesk=-1;
const priority=t=>t.delivery&&!t.commit?-1:[3,0,1,2][states.indexOf(t.status)];
const versions=unique(tasks.map(t=>t.version)).reverse();
$('version').innerHTML=versions.map(v=>'<option value="'+esc(v)+'">v'+esc(v)+'</option>').join('');
$('version').value=tasks.find(t=>t.status==='En curso')?.version||versions[0];
function refresh(){
 list=tasks.filter(t=>t.version===$('version').value);
 const order=['Codex Local','Claude Code','Codex','Escenarios','Arte','IA','Pruebas'];
 team=unique(list.map(t=>t.owner)).sort((a,b)=>order.indexOf(a)-order.indexOf(b)).map(name=>{
  const all=list.filter(t=>t.owner===name).reverse().sort((a,b)=>priority(a)-priority(b));
  const pending=all.filter(t=>t.delivery&&!t.commit).length;
  const n=all.filter(t=>t.status==='En curso').length;
  return {name,all,caption:pending?pending+' por revisar':n?n+' en curso':done(all)+' de '+all.length+' hechas'};
 });
 $('percent').textContent=pct(list);
 $('total').textContent=done(list)+' de '+list.length+' tareas';
 $('summary').querySelector('.track div').style.width=pct(list);
 render(); scene?.update();
 $('fallback').innerHTML='<h1>Directorio</h1><p>El navegador no ha podido iniciar la oficina 3D. Puedes consultar los puestos aquí.</p>'+people();
}
function render(){
 const opts=(a,v)=>a.map(k=>'<option '+(k===v?'selected ':'')+'value="'+esc(k)+'">'+esc(k||'Todo el equipo')+'</option>').join('');
 $('filters').innerHTML=['',...states].map(s=>'<button data-state="'+s+'" class="'+(filter===s?'on':'')+'">'+(s||'Todas')+' · '+list.filter(t=>!s||t.status===s).length+'</button>').join('')+
 '<select id="owner" aria-label="Responsable">'+opts(['',...team.map(p=>p.name)],owner)+'</select><button id="expand">'+(expand?'Plegar':'Desplegar')+' todo</button><input id="search" type="search" placeholder="Buscar tarea…" aria-label="Buscar tarea" value="'+esc(search)+'">';
 $('owner').onchange=e=>{owner=e.target.value;board()};
 $('search').oninput=e=>{search=e.target.value;board()};
 $('expand').onclick=()=>{expand=!expand;render();$('board').querySelectorAll('details').forEach(d=>d.open=expand)};
 board();
}
function board(){
 let n=0;
 const norm=s=>s.normalize('NFD').replace(/[\u0300-\u036f]/g,'').toLowerCase();
 $('board').innerHTML=unique(list.map(t=>t.phase)).map((p,i)=>{
  const all=list.filter(t=>t.phase===p),rows=all.filter(t=>(!owner||t.owner===owner)&&(!filter||t.status===filter)&&norm([t.id,t.title,t.category,t.progress,t.acceptance].join(' ')).includes(norm(search)));
  if(!rows.length)return '';
  n+=rows.length;
  return '<section class="panel phase '+(done(all)===all.length?'complete':'')+'"><small class="between">FASE '+(i+1)+'<span>'+done(all)+' / '+all.length+' · '+pct(all)+'</span></small><h2>'+esc(p)+'</h2><div class="track"><div style="width:'+pct(all)+'"></div></div>'+
  unique(rows.map(t=>t.category)).map(c=>{
   const g=rows.filter(t=>t.category===c);
   return '<details '+(expand||filter||owner||search||g.some(t=>t.status==='En curso')?'open':'')+'><summary>'+esc(c)+'<small>'+done(g)+' / '+g.length+'</small></summary>'+g.map(row).join('')+'</details>';
  }).join('')+'</section>';
 }).join('')||'<p>Sin tareas para estos filtros.</p>';
 $('count').textContent=n+' visibles · '+pct(list)+' completado';
}
function people(){
 return team.map(({name,all,caption},i)=>'<div class="row"><button class="person" style="flex:1" data-person="'+i+'">'+symbol(i)+'<span>'+esc(name)+'<small>'+caption+' · '+pct(all)+'</small></span>'+icon('right')+'</button>'+(scene?'<button data-go="'+i+'">Ir al puesto</button>':'')+'</div>').join('');
}
function modal(markup){
 $('info').innerHTML=markup;
 if(!$('card').open)$('card').showModal();
 document.exitPointerLock?.();
 $('card').scrollTop=0;
 $('close').focus({preventScroll:true});
}
function desk(i){
 if(!team[i])return;
 fromDesk=i;
 const {name,all}=team[i],open=all.filter(t=>t.status!=='Hecho');
 const agent=agentId(name);
 modal('<div class="cover" style="--accent:'+palette[i]+';background-image:url('+pictures[images[i]]+')"></div><small class="tiny">Puesto '+(i+1)+' · v'+esc($('version').value)+' · '+done(all)+' / '+all.length+' hechas</small><h2>'+esc(name)+'</h2>'+
 (agent?'<button class="primary" data-note="'+agent+'">'+icon('pen')+(running.includes(agent)?' Ver encargo en ejecución':' Escribir encargo')+'</button>':'')+
 '<p>Asignaciones del roadmap. El estado de una tarea no indica si hay una sesión abierta.</p>'+
 (open.length?'<h3>Pendientes</h3>'+open.map(row).join(''):'')+'<h3>Terminadas</h3>'+all.filter(t=>t.status==='Hecho').map(row).join(''));
}
function showTask(id){
 const t=list.find(t=>t.id===id);
 modal((fromDesk>=0?'<button data-person="'+fromDesk+'">‹ Volver al puesto</button>':'')+
 '<div class="row">'+esc(id)+' '+badge(t)+'</div><h2>'+esc(t.title)+'</h2><small>'+esc([t.owner,t.phase,t.category].join(' · '))+'</small>'+
 (t.progress?'<h3>Avance</h3><p>'+esc(t.progress)+'</p>':'')+'<h3>Criterio de cierre</h3><p>'+esc(t.acceptance)+'</p>'+
 (t.commit?link(t.commit,'Ver commit '+t.commit):t.delivery?link(t.delivery,'Entrega '+t.delivery+' · '+t.branch):'<small>Sin commit de cierre</small>'));
}
$('log').innerHTML=changes.map(([h,date,title,a,d])=>'<a class="log" target="_blank" rel="noopener" href="'+repo+'commit/'+encodeURIComponent(h)+'"><small>'+esc(date)+'</small><b>'+esc(h)+'</b><span>'+esc(title)+'</span><i class="plus">+'+a+'</i><i class="minus">−'+d+'</i></a>').join('');
function change(next){
 if(next!=='updates')highlight.clear();
 tab=next;
 document.exitPointerLock?.();
 $('card').close();fromDesk=-1;
 document.querySelectorAll('main').forEach(m=>m.hidden=m.id!==tab);
 document.querySelectorAll('nav button').forEach(b=>b.classList.toggle('active',b.dataset.tab===tab));
 if(tab==='office')scene?.resize();
 if(tab==='updates')news();
 if(tab==='notes'||tab==='updates')sync();
}
$('close').onclick=()=>$('card').close();
$('card').onclose=()=>{fromDesk=-1;scene?.resume()};
$('card').onclick=e=>{if(e.target===$('card'))$('card').close()};
$('directory').onclick=()=>modal('<h2>Directorio</h2>'+people()+'<button data-note="both">'+icon('pen')+' Pizarra</button>');
$('version').onchange=()=>{owner=filter=search='';expand=false;refresh()};
document.addEventListener('click',e=>{
 const b=e.target.closest('button');if(!b)return;
 const d=b.dataset;
 if(d.tab)change(d.tab);
 if(d.person)desk(+d.person);
 if(d.go){$('card').close();scene.go(+d.go)}
 if(d.id)showTask(d.id);
 if('state' in d){filter=d.state;render()}
 if(d.note){choose(d.note);change('notes');$('prompt').focus()}
 if(d.agent)choose(d.agent);
});
$('full').onclick=async()=>{if(document.fullscreenElement)await document.exitFullscreen();else await document.documentElement.requestFullscreen()};
// El HTML descargable no incluye credenciales, cuotas ni mensajes.
const localKey=location.hostname==='127.0.0.1'&&location.hash.match(/^#local=([a-f0-9]{64})$/)?.[1];
const headers={'X-Office':localKey,'Content-Type':'application/json'};
const agentNames={codex:'Codex',claude:'Claude'};
let target='auto',connected=false,quotas={},sending=false,reading=false;
const stamp=t=>new Date(t*1000).toLocaleString('es-ES',{dateStyle:'short',timeStyle:'short'});
// Novedades: respuestas de la pizarra y commits locales. El HTML publicado no incluye estos datos.
let jobs=[],updates=[],seen=[],fresh=[],lastNews='';
const highlight=new Set(),painted=new Map();
const active=j=>['Preparando','Ejecutando'].includes(j.status);
const ended=j=>j.end||j.at;
const finished=id=>jobs.filter(j=>j.agent===id&&!active(j)).sort((a,b)=>ended(b)-ended(a));
const newsIds=()=>[...jobs.filter(j=>!active(j)),...updates].map(x=>x.id);
const agentColor={codex:palette[0],claude:palette[1]};
const place=u=>u.branch==='main'?'Integrado en main local':'Sin integrar en main local · '+u.branch;
const tagNew=id=>highlight.has(id)?'<span class="new">Nuevo</span>':'';
function paint(id,markup){
 if(painted.get(id)===markup)return;
 painted.set(id,markup);
 const open=Array.from($(id).querySelectorAll('details[open]'),e=>e.dataset.job);
 $(id).innerHTML=markup;
 $(id).querySelectorAll('details').forEach(e=>e.open=open.includes(e.dataset.job));
}
function headlines(){
 return {
  fresh:fresh.length,
  replies:Object.entries(agentNames).map(([id,name])=>{
   const last=finished(id)[0];
   return {name,color:agentColor[id],
    state:running.includes(id)?'Trabajando en un encargo':last?last.status+' · '+stamp(ended(last)):connected?'Sin respuestas todavía':'Sin conexión local',
    text:last?last.answer.slice(0,600).replace(/[*`#|]/g,''):connected?'Envía un encargo desde la pizarra.':'Abre «Ráfaga Oficina» en el escritorio para recibir sus respuestas.'};
  }),
  updates:updates.length?updates.map(u=>({who:agentNames[u.agent],color:agentColor[u.agent],title:u.title})):
   changes.map(([,date,title])=>({who:date.slice(5).split('-').reverse().join('/'),color:'#aab8cf',title}))
 };
}
async function markSeen(ids){
 seen=[...seen,...ids];
 try{
  const res=await fetch('/api',{method:'POST',headers,body:JSON.stringify({seen:ids})});
  if(!res.ok)throw Error();
 }catch{seen=seen.filter(id=>!ids.includes(id))}
}
function news(){
 fresh=newsIds().filter(id=>!seen.includes(id));
 if(connected&&tab==='updates'&&!document.hidden&&fresh.length){
  fresh.forEach(id=>highlight.add(id));markSeen(fresh);fresh=[];
 }
 $('fresh').textContent=fresh.length||'';
 document.title=(fresh.length?'('+fresh.length+') ':'')+'Ráfaga — Oficina del equipo';
 $('newsnote').textContent=connected?'Respuestas a tus encargos y commits guardados en este equipo. Se actualiza cada pocos segundos.':
  'Las respuestas y las actualizaciones en directo aparecen al abrir «Ráfaga Oficina» en el escritorio.';
 paint('replies',Object.entries(agentNames).map(([id,name])=>{
  const [last,...older]=finished(id);
  return '<section class="panel"><div class="between"><h2 style="color:'+agentColor[id]+'">'+name+'</h2><button data-note="'+id+'">'+icon('pen')+(running.includes(id)?'Ver encargo':'Escribir')+'</button></div>'+
   (running.includes(id)?'<p class="s1">Trabajando en un encargo…</p>':'')+
   (last?'<p>'+tagNew(last.id)+'<b>'+esc(last.status)+'</b> · '+stamp(ended(last))+'<br><small>'+esc(last.prompt.slice(0,160))+(last.prompt.length>160?'…':'')+'</small></p><div class="answer" tabindex="0">'+esc(last.answer)+'</div><small>'+esc(last.branch)+'</small>':
    '<p>'+(connected?'Todavía no hay respuestas.':'Sin conexión con la oficina local.')+'</p>')+
   older.slice(0,4).map(j=>'<details data-job="'+esc(j.id)+'"><summary>'+tagNew(j.id)+esc(j.prompt.slice(0,80))+'<small>'+esc(j.status)+' · '+stamp(ended(j))+'</small></summary><div class="answer" tabindex="0">'+esc(j.answer)+'</div></details>').join('')+'</section>';
 }).join(''));
 $('commits').hidden=!updates.length;
 paint('feed',updates.map(u=>'<details data-job="'+esc(u.id)+'"><summary>'+tagNew(u.id)+'<b style="color:'+agentColor[u.agent]+'">'+agentNames[u.agent]+'</b> · '+esc(u.title)+'<small>'+stamp(u.at)+' · '+esc(place(u))+'</small></summary><p>'+esc(u.body||'Sin más detalles en el commit.')+'</p><small>'+esc(u.id)+'</small></details>').join(''));
 const text=JSON.stringify(headlines());
 if(scene&&text!==lastNews){lastNews=text;scene.news()}
}
document.addEventListener('visibilitychange',()=>{if(!document.hidden)news()});
function choose(v){
 target=v;
 document.querySelectorAll('[data-agent]').forEach(b=>b.classList.toggle('on',b.dataset.agent===v));
}
function quotaDetails(){
 modal('<h2>Cuota restante</h2>'+Object.entries(agentNames).map(([id,name])=>{
  const data=quotas[id]||[];
  return '<h3>'+name+'</h3>'+ (data.map(q=>'<div class="between"><b>'+q.label+'</b><strong class="'+(q.remaining<=5?'minus':q.remaining<=20?'s1':'plus')+'">'+q.remaining+' % restante</strong></div><div class="track"><div style="width:'+q.remaining+'%"></div></div><p>Lectura del '+stamp(q.at)+' · Se renueva el '+stamp(q.reset)+'</p>').join('')||'<p>Sin lectura vigente.</p>');
 }).join('')+'<p>'+(connected?'Codex usa la última lectura local. Claude se actualiza al recibir una respuesta en la pizarra.':'Abre el acceso «Ráfaga Oficina» para leer las cuotas locales.')+'</p><small>Aviso al 20 % y alerta al 5 %. Las aplicaciones informan del porcentaje disponible, sin una cifra exacta de tokens.</small>');
}
$('quota').onclick=$('signals').onclick=quotaDetails;
function indicators(){
 const q=Object.entries(quotas).flatMap(([k,a])=>a.map(v=>({...v,name:agentNames[k]}))).sort((a,b)=>a.remaining-b.remaining)[0];
 $('quota').className=!q?'':q.remaining<=5?'danger':q.remaining<=20?'warn':'';
 $('quota').innerHTML=icon('gauge')+(q?(q.remaining<=20?'⚠ ':'')+q.name+' '+q.remaining+'%':'Cuotas');
 $('quota').title=q?'Menor cuota restante · '+q.label+' · Ver las dos cuentas':'Ver cuotas';
 $('send').disabled=!connected||sending;
 $('privacy').textContent=connected?'Al enviar se abre una sesión nueva por destinatario en una rama local independiente. Puede editar archivos y consumir cuota. El historial se guarda en este equipo.':'Para enviar y consultar cuotas, abre «Ráfaga Oficina» en el escritorio. Aquí puedes preparar y copiar el texto.';
}
async function sync(){
 if(!localKey||reading)return;
 reading=true;
 try{
  const res=await fetch('/api',{headers,cache:'no-store'});
  if(!res.ok)throw Error();
  const data=await res.json();
  connected=true;quotas=data.quotas;
  jobs=data.jobs;updates=data.updates;
  running=jobs.filter(active).map(j=>j.agent);
  // La primera vez, lo anterior se da por leído para no avisar de todo el historial.
  if(data.seen)seen=unique([...seen,...data.seen]);
  else await markSeen(newsIds());
  $('busy').textContent=running.length||'';
  scene?.activity();
  paint('jobs',jobs.map(j=>'<details data-job="'+esc(j.id)+'"><summary><b>'+agentNames[j.agent]+' · '+esc(j.status)+'</b><br><small>'+stamp(j.at)+'</small><p>'+esc(j.prompt.slice(0,100))+(j.prompt.length>100?'…':'')+'</p></summary><small>'+esc(j.branch)+(j.share?'<br>'+esc(j.share):'')+'</small>'+(j.prompt.length>100?'<p>'+esc(j.prompt)+'</p>':'')+'<p>'+esc(j.answer||'Esperando respuesta…')+'</p></details>').join('')||'<p>Todavía no hay encargos.</p>');
 }catch{connected=false;quotas={};running=[];scene?.activity();$('busy').textContent=''}
 finally{reading=false;indicators();news()}
}
$('send').onclick=async()=>{
 const prompt=$('prompt').value.trim();
 if(!prompt||sending||!connected){$('feedback').textContent='Escribe tu encargo antes de enviar.';return}
 sending=true;indicators();$('feedback').textContent='Enviando…';
 try{
  const res=await fetch('/api',{method:'POST',headers,body:JSON.stringify({target,prompt})});
  const data=await res.json();
  if(!res.ok){$('feedback').textContent=data.error||'No se ha podido enviar.';return}
  if($('prompt').value.trim()===prompt)$('prompt').value='';
  $('feedback').textContent='Encargo registrado. Consulta su estado en Actividad.';
  await sync();

 }catch{$('feedback').textContent='Sin confirmación. Revisa la actividad antes de repetir.'}
 finally{sending=false;indicators()}
};
$('copy').onclick=async()=>{
 try{await navigator.clipboard.writeText($('prompt').value);$('feedback').textContent='Copiado.'}
 catch{$('prompt').select();$('feedback').textContent='Usa Ctrl+C para copiar.'}
};
choose('auto');indicators();sync();
if(localKey)setInterval(sync,6000);
else $('jobs').innerHTML='<p>El historial está disponible en la oficina local.</p>';
change('office');refresh();news();
try{scene=makeOffice();scene.update()}catch(e){
 console.warn('Modo directorio',e);
 $('office').classList.add('flat');$('fallback').hidden=false;
}
