function makeOffice(){
 const T=THREE, canvas=$('world'), scene=new T.Scene(), camera=new T.PerspectiveCamera(60,1,.04,60);
 const renderer=new T.WebGLRenderer({canvas,antialias:true,alpha:false,powerPreference:'low-power'});
 renderer.setPixelRatio(Math.min(1.6,devicePixelRatio));
 const V=(...args)=>new T.Vector3(...args);
 const ambient=new T.HemisphereLight(0xfffaff,0xabbcde,1.9),sun=new T.DirectionalLight(0xffeed9,2.1);
 sun.position.set(-5,9,4);scene.add(ambient,sun);
 scene.background=new T.Color(0xcbe5fa);
 const navy=0x20344d,ink=0x182439,dark=0x0d1523,steel=0x61778e,white=0xf5f6f7,yellow=0xffc42c;
 let seed=812;
 const rand=()=>((seed=seed*16807%2147483647)/2147483647);
 const group=(parent,x=0,y=0,z=0,a=0)=>{
  const o=new T.Group();parent.add(o);o.position.set(x,y,z);o.rotation.y=a;return o;
 };
 const cube=new T.BoxGeometry(),ball=new T.SphereGeometry(.5,16,12),plane=new T.PlaneGeometry();
 const tube=new T.CylinderGeometry(.5,.5,1,16),cone=new T.CylinderGeometry(.5,.37,1,12);
 const cache=new Map();
 function material(c){
  if(c.isMaterial)return c;
  if(!cache.has(c))cache.set(c,new T.MeshLambertMaterial({color:c}));
  return cache.get(c);
 }
 function item(p,g,c,x,y,z,w,h,d){
  const o=new T.Mesh(g,material(c));p.add(o);o.position.set(x,y,z);o.scale.set(w,h,d);return o;
 }
 const box=(p,c,...v)=>item(p,cube,c,...v);
 const orb=(p,c,...v)=>item(p,ball,c,...v);
 const cylinder=(p,c,x,y,z,w,h)=>item(p,tube,c,x,y,z,w,h,w);
 const panel=(p,c,x,y,z,w,h,a=0)=>{const o=item(p,plane,c,x,y,z,w,h,1);o.rotation.y=a;return o};
 function rod(p,c,a,b,r){
  const v=V(...a),d=V(...b).sub(v);v.addScaledVector(d,.5);
  const o=cylinder(p,c,v.x,v.y,v.z,r,d.length());
  o.quaternion.setFromUnitVectors(V(0,1,0),d.normalize());return o;
 }
 function texture(w,h,draw,lit=false,alpha=false){
  const node=document.createElement('canvas');node.width=w;node.height=h;
  const ctx=node.getContext('2d'),map=new T.CanvasTexture(node);
  map.colorSpace=T.SRGBColorSpace;map.anisotropy=Math.min(8,renderer.capabilities.getMaxAnisotropy());
  const m=new (lit?T.MeshLambertMaterial:T.MeshBasicMaterial)({map,transparent:alpha,depthWrite:!alpha});
  draw(ctx,()=>map.needsUpdate=true);return m;
 }
 const glow=c=>new T.MeshBasicMaterial({color:c});
 const lamps=glow(0xffffff),goldLight=glow(0xffdb53);
 const floor=texture(512,512,c=>{
  c.fillStyle='#47627f';c.fillRect(0,0,512,512);
  for(let i=0;i<4;i++)for(let j=0;j<4;j++){
   c.save();c.translate(i*128+64,j*128+64);c.rotate((i+j)%2*Math.PI/2);
   c.fillStyle='rgba(10,31,60,'+rand()*.16+')';c.fillRect(-64,-64,128,128);
   for(let n=0;n<8000;n++){c.fillStyle=rand()<.5?'#ffffff0d':'#09102e24';c.fillRect(rand()*125-64,rand()*128-64,3,1)}
   c.restore();
  }
 },true);
 const shadow=texture(128,128,c=>{
  const g=c.createRadialGradient(64,64,3,64,64,64);
  g.addColorStop(0,'#07111dd1');g.addColorStop(.55,'#05122868');g.addColorStop(1,'#02163400');c.fillStyle=g;c.fillRect(0,0,128,128);
 },false,true);
 function ao(p,x,z,w,d,y=.007){panel(p,shadow,x,y,z,w,d).rotation.x=-Math.PI/2}
 function poster(name,banner=false){
  return texture(1280,640,(c,done)=>{
   c.fillStyle='#1f3145';c.fillRect(0,0,1280,640);
   const img=new Image();
   img.onload=()=>{
    c.drawImage(img,65,56,590,272,0,0,1280,640);
    if(banner){
     const g=c.createLinearGradient(0,0,0,640);
     g.addColorStop(0,'#18112d42');g.addColorStop(.55,'#1419396b');g.addColorStop(1,'#0e1335b0');
     c.fillStyle=g;c.fillRect(0,0,1280,640);
     c.save();c.translate(652,325);c.transform(1,0,-.22,1,0,0);
     c.font='1000 185px Arial';c.textAlign='center';c.lineWidth=7;
     c.shadowColor='#182445';c.shadowOffsetY=12;c.shadowBlur=6;
     c.strokeStyle=c.fillStyle='white';c.strokeText('RÁFAGA',0,0);c.fillText('RÁFAGA',0,0);
     c.shadowOffsetY=0;c.shadowBlur=0;c.fillStyle='#ffda47';c.fillRect(-304,39,608,75);
     c.fillStyle='#151a38';c.font='900 43px Arial';c.fillText('C O P A   D E L   A L B A',0,93);
     c.restore();
    }
    done();
   };img.src=pictures[name];
  });
 }
 function sign(txt,sub,color='#fed045'){
  return texture(1024,180,c=>{
   c.fillStyle='#102039';c.fillRect(0,0,1024,180);c.fillStyle=color;c.fillRect(0,0,20,180);
   c.font='900 102px Arial';c.fillText(txt,50,127);c.font='bold 62px Arial';c.fillStyle='white';c.fillText(sub,235,112);
  });
 }
 const outer=group(scene);
 const half=Math.PI/2;
 floor.map.wrapS=floor.map.wrapT=T.RepeatWrapping;floor.map.repeat.set(3.2,5);
 panel(outer,floor,0,0,4,12,19).rotation.x=-half;
 box(outer,0xe5e9ef,0,3.98,4,12,.14,19);
 for(let i=-5;i<14;i++){
  box(outer,0xc0cbd8,0,3.895,i,12,.03,.021);
  if(i%3===0)for(const x of [-4,0,4]){
   box(outer,0xa7b7c8,x,3.86,i+.5,1.94,.09,.91);
   box(outer,lamps,x,3.8,i+.5,1.83,.04,.8);
  }
 }
 for(let x=-5;x<=5;x++)box(outer,0xc5cfd7,x,3.894,4,.02,.03,19);
 const sky=texture(1024,512,c=>{
  const g=c.createLinearGradient(0,0,0,512);g.addColorStop(0,'#6cb9ea');g.addColorStop(.69,'#fefaff');g.addColorStop(1,'#aecae8');c.fillStyle=g;c.fillRect(0,0,1024,512);
  for(let i=0;i<50;i++){
   const x=rand()*1024,y=260+rand()*172,w=40+rand()*90;
   c.fillStyle=i<22?'#a1c9de':'#82aaca';c.fillRect(x,y,w,300);
   c.fillStyle='#d5ecfa';for(let j=0;j<16;j++)c.fillRect(x+5,y+5+j*18,w-10,7);
  }
 });
 for(let i=0;i<3;i++)panel(outer,sky,-7,2,-3+i*8,8,7,half);
 for(let z=-5;z<=13;z+=1.5)box(outer,navy,-5.95,2,z,.2,4,.085);
 for(const y of [.48,2.94,3.65])box(outer,navy,-5.95,y,4,.2,.08,19);
 box(outer,white,-5.95,.25,4,.25,.5,19);
 box(outer,white,-5.95,3.76,4,.28,.46,19);
 box(outer,0xedf2f5,6,2,4,.22,4,19);
 for(const x of [-5.8,5.8])box(outer,navy,x,.09,4,.17,.18,19);
 for(const z of [-5.32,13.3]){
  box(outer,navy,0,2,z,12,4,.24);
  for(let x=-5.85;x<6;x+=.19)box(outer,0x344962,x,2,z+(z<0?.16:-.16),.103,4,.075);
 }
 function display(p,x,y,z,w,h,m,a=0){
  const o=group(p,x,y,z,a);box(o,ink,0,0,0,w+.12,h+.12,.13);
  panel(o,m,0,0,.07,w,h);return o;
 }
 const screen=display(outer,0,2.04,-4.95,5.45,2.72,poster('cerezos',true));
 for(const side of [-1,1]){
  box(outer,goldLight,side*2.88,2.04,-5, .038,2.86,.05);
  box(outer,0x18263b,side*4.05,2,-5.07,1.5,4,.1);
  for(let k=0;k<3;k++)box(outer,k===1?yellow:white,side*4.05,2.48+k*.3,-4.96,.68,.14,.12).rotation.z=.28;
  box(outer,0xd3dae3,side*5.7,2,-5.01,.5,4,.5);
  box(outer,white,side*4.7,.45,4.6,2.65,.9,.22);
  box(outer,navy,side*3.35,2,4.6,.15,4,.28);
  box(outer,navy,side*2,2,4.6,.16,4,.28);
  box(outer,navy,side*4,3.47,4.6,4,.97,.27);
  const glass=new T.MeshBasicMaterial({color:0x91d5f5,transparent:true,opacity:.16,side:T.DoubleSide,depthWrite:false});
  panel(outer,glass,side*4,1.5,4.6,4,3);
  box(outer,navy,side*4,1.03,4.6,4,.08,.23);
  panel(outer,sign('02','ARCHIVO'),side*3.93,3.47,4.44,3.7,.68,Math.PI);
  panel(outer,sign('01','ESTUDIO'),side*3.93,3.47,4.76,3.7,.68);
 }
 box(outer,navy,0,3.52,4.6,4,.86,.27);
 panel(outer,sign('02','ARCHIVO  →'),0,3.49,4.44,3.76,.7,Math.PI);
 panel(outer,sign('01','ESTUDIO  →'),0,3.49,4.76,3.76,.7);
 for(const side of [-1,1]){
  box(outer,yellow,side*1.12,.004,3,.035,.005,13);
  for(const z of [1.32,1.61,1.9,5.35,5.64,5.93]){
   box(outer,z===1.32||z===5.35?yellow:0x92aec4,side*.18,.005,z,.41,.007,.084).rotation.y=-side*.43;
  }
 }
 const whiteboard=texture(960,550,c=>{
  c.fillStyle='#f9fbff';c.fillRect(0,0,960,550);c.fillStyle='#19334e';c.font='900 58px Arial';c.fillText('PIZARRA   /   +',56,87);
  for(let i=0;i<8;i++){
   c.save();c.translate(127+i%4*223,221+Math.floor(i/4)*176);c.rotate(rand()*.18-.09);c.fillStyle=['#ffd53d','#6ddbc0','#ff846b'][i%3];c.fillRect(-78,-72,156,144);
   c.fillStyle='#29415b';for(let n=0;n<4;n++)c.fillRect(-57,-40+20*n,55+rand()*64,5);
   c.restore();
  }
 });
 const board3d=display(outer,5.74,1.86,-1.7,3.6,2.05,whiteboard,-half);
 // Pantalla de novedades, frente a la pizarra. Se redibuja solo cuando cambia su contenido.
 let redraw;
 const newsboard=texture(1280,729,(c,done)=>{
  const wrap=(text,x,y,width,lines,step)=>{
   const words=text.split(/\s+/).filter(Boolean);let line='';
   while(words.length&&lines>0){
    const next=line?line+' '+words[0]:words[0];
    if(c.measureText(next).width<=width||!line){line=next;words.shift();if(words.length)continue}
    lines--;
    if(!lines&&words.length)line+='…';
    c.fillText(line,x,y,width);y+=step;line='';
   }
  };
  redraw=()=>{
   const {replies,updates,fresh}=headlines();
   c.fillStyle='#0c1728';c.fillRect(0,0,1280,729);c.fillStyle='#ffda4b';c.fillRect(0,0,1280,10);
   c.font='900 66px Arial';c.fillText('NOVEDADES',46,88);
   if(fresh){
    c.fillStyle='#56e4c2';c.font='900 42px Arial';c.textAlign='right';
    c.fillText(fresh+(fresh===1?' NUEVA':' NUEVAS'),1234,82);c.textAlign='left';
   }
   replies.forEach((r,i)=>{
    const x=40+i*610;
    c.fillStyle='#1b2b43';c.fillRect(x,118,590,322);c.fillStyle=r.color;c.fillRect(x,118,8,322);
    c.font='900 48px Arial';c.fillText(r.name,x+32,176);
    c.fillStyle='#ffda4b';c.font='bold 27px Arial';c.fillText(r.state,x+32,216,530);
    c.fillStyle='#f4f7ff';c.font='30px Arial';wrap(r.text,x+32,264,526,5,38);
   });
   c.fillStyle='#aab8cf';c.font='bold 28px Arial';c.fillText('ÚLTIMAS ACTUALIZACIONES',46,494);
   updates.slice(0,4).forEach((u,i)=>{
    const y=544+i*49;
    c.fillStyle=u.color;c.font='bold 30px Arial';c.fillText(u.who,46,y,130);
    c.fillStyle='#f4f7ff';c.font='30px Arial';wrap(u.title,190,y,1040,1,0);
   });
   done();
  };
  redraw();
 });
 const news3d=display(outer,-5.72,1.86,-1.7,3.6,2.05,newsboard,half);
 for(const [z,name] of [[2,'lava'],[7,'cristales'],[10.9,'orilla']])display(outer,5.75,2.08,z,3.15,1.75,poster(name),-half);
 display(outer,0,2.08,12.95,4.8,2.4,poster('surf',true),Math.PI);
 function plant(p,x,z,s=1,y=0){
  const o=group(p,x,y,z);o.scale.setScalar(s);
  ao(o,0,0,1.5,1.3);
  item(o,cone,white,0,.31,0,.72,.62,.72);cylinder(o,ink,0,.62,0,.64,.04);
  for(let i=0;i<24;i++){
   const a=rand()*Math.PI*2,r=.12+.48*rand(),h=1.6-r+rand()*.65;
   const leaf=group(o,0,.6,0,a);
   rod(leaf,0x246552,[0,0,0],[r,h-.6,0],.022);
   orb(leaf,[0x3f9566,0x359d78,0x5ca962,0x1e745b][i%4],r,h-.57,0,.28,.77,.1).rotation.z=-r*1.4;
  }
 }
 for(const x of [-3.78,3.78])plant(outer,x,-4.13);
 plant(outer,5.02,3.76,.94);plant(outer,-5,3.64,.85);
 const codeScreen=texture(500,280,c=>{
  c.fillStyle='#0a1325';c.fillRect(0,0,500,280);c.fillStyle='#1f3146';c.fillRect(0,0,500,22);c.fillRect(0,22,83,260);
  for(let i=0;i<20;i++){
   c.fillStyle='#8cabc5';c.fillRect(8,30+12*i,20+rand()*45,4);
   let x=100+Math.floor(rand()*5)*12;
   for(let j=0;j<2+rand()*5;j++){c.fillStyle=['#a38bec','#88d3fc','#e8c259','#8adbac'][Math.floor(rand()*4)];const w=rand()*67+20;c.fillRect(x,30+12*i,w,5);x+=w+9}
  }
 });
 const wood=texture(256,256,c=>{
  c.fillStyle='#efbe82';c.fillRect(0,0,256,256);
  for(let i=0;i<3000;i++){c.fillStyle=rand()<.5?'#73411e11':'#ffffff21';c.fillRect(rand()*256,rand()*256,rand()*150,1)}
 },true);
 const desks=[],heads=[],labels=[];
 const sites=[[-2.65,-.48,.44],[2.65,-.48,-.44],[-3.05,7.36,2.1],[3.05,7.36,-2.1],[-3.05,10.65,.83],[3.05,10.65,-.83]];
 function station(i){
  const [x,z,a]=sites[i],p=group(scene,x,0,z,a),accent=[0x31c9b8,0xff784d,0x699ffc,0xa990ee,0xffc241,0x91ce66][i];
  desks.push(p);
  ao(p,0,.2,4.7,2.3);ao(p,0,.98,1.9,1.5);
  box(p,wood,0,.81,0,2.66,.102,1.03);box(p,navy,0,.74,0,2.6,.049,.96);
  for(const s of [-1,1]){
   box(p,ink,s*1.17,.38,0,.13,.72,.24);box(p,ink,s*1.17,.055,0,.2,.08,.91);
   ao(p,s*1.17,0,.71,1.7);
   const monitor=group(p,s*.55,.865,-.22,-s*.18);
   box(monitor,ink,0,.028,0,.39,.045,.24);box(monitor,ink,0,.19,0,.081,.31,.06);
   box(monitor,dark,0,.49,0,1.05,.616,.07);
   panel(monitor,s===(i%2?1:-1)?poster(images[i]):codeScreen,0,.49,.038,1,.561);
   box(monitor,lamps,.44,.199,.037,.023,.009,.005);
   box(p,ink,s*.354,.62,.9,.056,.42,.061);box(p,dark,s*.354,.8,.886,.09,.055,.35);
  }
  const side=i%2?-1:1;
  box(p,ink,side*.8,.38,0,.39,.73,.75);box(p,dark,side*.8,.4,.38,.35,.64,.03);
  for(let j=0;j<2;j++){
   cylinder(p,accent,side*.8,.28+j*.27,.408,.235,.03).rotation.x=half;
   cylinder(p,navy,side*.8,.28+j*.27,.422,.192,.03).rotation.x=half;
  }
  box(p,navy,0,.869,.255,1.36,.018,.43);box(p,ink,-.083,.894,.272,.62,.039,.206);
  for(let r=0;r<4;r++)for(let k=0;k<14;k++)box(p,k===0?accent:steel,-.37+k*.044,.921,.203+r*.044,.038,.016,.034);
  orb(p,white,.43,.91,.29,.118,.074,.178);
  const mx=side*.884;cylinder(p,accent,mx,.975,.298,.17,.22);cylinder(p,0x4b2b28,mx,1.087,.298,.144,.009);
  const handle=new T.Mesh(new T.TorusGeometry(.065,.015,8,16),material(accent));p.add(handle);handle.position.set(mx+side*.09,.99,.298);
  plant(p,-side*1.16,.22,.235,.87);
  for(let j=0;j<3;j++)box(p,[white,accent,yellow][j],-side*.84,.89+j*.037,.23,.29,.035,.37).rotation.y=.13*j;
  const chair=group(p,0,0,1.02);
  cylinder(chair,steel,0,.33,0,.113,.46);
  for(let j=0;j<5;j++){
   const leg=group(chair,0,0,0,j*Math.PI*.4);
   box(leg,ink,0,.135,.205,.072,.062,.46).rotation.x=.12;
   cylinder(leg,dark,0,.059,.4,.119,.078).rotation.z=half;
  }
  box(chair,dark,0,.512,0,.69,.127,.65);
  const back=group(chair,0,.93,.295);back.rotation.x=.14;
  box(back,ink,0,0,0,.626,.76,.14);box(back,0x344256,0,.04,.074,.54,.56,.052);
  for(let j=-4;j<=4;j++)box(back,navy,0,.04+j*.046,.102,.492,.015,.013);
  box(back,ink,0,-.17,.127,.107,.63,.055);
  box(back,accent,0,-.13,.161,.064,.175,.021);
  const skin=[0xd59a71,0xf5bd8d,0x995939,0xdaa47c,0x87513d,0xd18c66][i],hair=[0x362a27,0x892f20,0x1b2537,0xf4bc6d,0x291e1a,0x584135][i];
  const body=group(p,0,0,.96);
  for(const s of [-1,1]){
   rod(body,navy,[s*.14,.64,0],[s*.17,.58,-.54],.234);
   rod(body,navy,[s*.17,.58,-.54],[s*.2,.12,-.608],.195);
   orb(body,white,s*.2,.103,-.691,.24,.192,.402);
   rod(body,accent,[s*.24,1.18,0],[s*.414,.942,-.17],.21);
   orb(body,accent,s*.414,.942,-.17,.21,.211,.21);
   rod(body,accent,[s*.414,.942,-.17],[s*.31,.988,-.54],.169);
   orb(body,skin,s*.31,.977,-.61,.14,.116,.22);
  }
  orb(body,accent,0,.959,0,.698,.943,.52);
  orb(body,accent,0,1.287,.073,.68,.283,.537);
  cylinder(body,skin,0,1.36,0,.21,.24);
  const head=group(body,0,1.616,-.082);heads.push(head);
  orb(head,skin,0,0,0,.516,.59,.488);
  orb(head,hair,0,.118,.04,.568,.49,.562);
  orb(head,hair,0,.026,.148,.511,.444,.324);
  for(let j=0;j<8;j++)orb(head,hair,(rand()-.5)*.37,.234+rand()*.054,-.074+rand()*.23,.237,.18,.29);
  if(i%2)orb(head,hair,0,.306,.214,.36,.33,.352);
  for(const s of [-1,1]){
   orb(head,dark,s*.093,-.012,-.232,.041,.067,.028);
   cylinder(head,ink,s*.26,.025,-.031,.252,.098).rotation.z=half;
   cylinder(head,accent,s*.314,.025,-.031,.164,.021).rotation.z=half;
   cylinder(head,dark,s*.326,.025,-.031,.12,.021).rotation.z=half;

   box(head,ink,s*.246,.152,-.036,.048,.253,.099).rotation.z=s*.18;
  }
  const band=new T.Mesh(new T.TorusGeometry(.278,.033,8,24,Math.PI),material(ink));band.position.set(0,.141,-.03);head.add(band);
  const b=document.createElement('button');b.className='tag';b.dataset.person=i;b.style.setProperty('--accent',palette[i]);$('labels').append(b);labels.push(b);
 }
 sites.forEach((_,i)=>station(i));
 // Una llamada de dibujo por material y geometría para el mobiliario fijo.
 function batch(root){
  root.updateWorldMatrix(true,true);
  const sets=new Map(),inverse=root.matrixWorld.clone().invert();
  root.traverse(o=>{
   if(!o.isMesh||heads.some(h=>o.parent===h))return;
   const key=o.geometry.uuid+o.material.uuid;
   if(!sets.has(key))sets.set(key,[]);
   sets.get(key).push(o);
  });
  sets.forEach(items=>{
   if(items.length<2)return;
   const m=new T.InstancedMesh(items[0].geometry,items[0].material,items.length);
   items.forEach((o,i)=>{m.setMatrixAt(i,new T.Matrix4().multiplyMatrices(inverse,o.matrixWorld));o.removeFromParent()});root.add(m);
  });
 }
 batch(outer);desks.forEach(batch);
 const keys=new Set(),pad={x:0,y:0};
 let yaw=0,pitch=0,w,h,near=-1,day=true,drag=null,step=0,previous=0;
 const limit=(v,min,max)=>Math.min(max,Math.max(min,v));
 // El puerto local cambia en cada arranque: la cookie conserva los ajustes y localStorage cubre file://.
 const prefs={sense:1,invert:false};
 try{
  const saved=(document.cookie.match(/(?:^|; )rafaga=([^;]+)/)?.[1]||localStorage.rafaga||'').match(/^([\d.]+)_([01])$/);
  if(saved){prefs.sense=limit(+saved[1]||1,.2,3);prefs.invert=saved[2]==='1'}
 }catch{}
 function savePrefs(){
  const value=prefs.sense+'_'+Number(prefs.invert);
  try{document.cookie='rafaga='+value+'; max-age=31536000; path=/; SameSite=Strict';localStorage.rafaga=value}catch{}
 }
 function resize(){
  w=canvas.clientWidth;h=canvas.clientHeight;if(!w||!h)return;
  camera.aspect=w/h;camera.fov=limit(2*Math.atan(1.03/camera.aspect)*180/Math.PI,58,98);
  camera.updateProjectionMatrix();renderer.setSize(w,h,false);
 }
 function home(){
  camera.position.set(0,1.68,4.18);yaw=0;pitch=-.13;
  if(w/h<.85){camera.position.z=6.51;pitch=-.08}
 }
 function go(i){
  const [x,z,a]=sites[i];yaw=a;pitch=-.09;
  camera.position.set(x+Math.sin(a)*3.05,1.68,z+Math.cos(a)*3.05);
 }
 function update(){
  desks.forEach((d,i)=>{
   d.visible=!!team[i];labels[i].hidden=true;
   if(team[i])labels[i].innerHTML=symbol(i)+'<span><b>'+esc(team[i].name)+'</b><small>'+team[i].caption+'</small></span>'+icon('right');
  });
  activity();
 }
 function activity(){
  team.forEach((person,i)=>{
   const busy=running.includes(agentId(person.name));
   labels[i].classList.toggle('working',busy);
   labels[i].querySelector('small').textContent=busy?'Pizarra en curso':person.caption;
  });
 }
 function walk(dx,dz){
  const can=(x,z)=>{
   if(Math.abs(x)>5.39||z< -4.46||z>12.54||Math.abs(z-4.6)<.43&&Math.abs(x)>1.65)return false;
   if(z< -3.4&&Math.abs(Math.abs(x)-3.78)<.7||Math.abs(x)>4.39&&Math.abs(z-3.7)<.73)return false;
   return !sites.some(([sx,sz,a],i)=>{
    if(!team[i])return false;
    const u=(x-sx)*Math.cos(a)-(z-sz)*Math.sin(a),v=(z-sz)*Math.cos(a)+(x-sx)*Math.sin(a);
    return Math.abs(u)<1.55&&Math.abs(v)<.74||Math.abs(u)<.66&&v>0&&v<1.78;
   });
  };
  const pos=camera.position;
  if(can(pos.x+dx,pos.z))pos.x+=dx;
  if(can(pos.x,pos.z+dz))pos.z+=dz;
 }
 const ray=new T.Raycaster();
 function hit(x,y){
  ray.setFromCamera({x:x/w*2-1,y:1-y/h*2},camera);
  const hits=ray.intersectObjects([outer,...desks.filter(d=>d.visible)],true);
  if(!hits.length)return -1;
  let o=hits[0].object;
  while(o){
   if(o===board3d)return -2;
   if(o===screen)return -3;
   if(o===news3d)return -4;
   if(desks.includes(o))return desks.indexOf(o);
   o=o.parent;
  }
  return -1;
 }
 function target3d(){const i=hit(w/2,h/2);return i===-1?near:i}
 function interact(i){
  if(i===-2)change('notes');
  if(i===-3)change('work');
  if(i===-4)change('updates');
  if(i>=0)desk(i);
 }
 function frame(now){
  requestAnimationFrame(frame);
  if(tab!=='office'||document.hidden||$('card').open){keys.clear();previous=0;return}
  if(now-previous<(locked()||keys.size||drag||pad.x||pad.y?14:40))return;
  const dt=Math.min(.06,(now-previous)/1000);previous=now;
  const key=k=>Number(keys.has(k));
  yaw+=dt*1.65*(key('ArrowLeft')-key('ArrowRight'));
  pitch=limit(pitch+dt*(key('ArrowUp')-key('ArrowDown')),-1.23,1.23);
  const dx=key('KeyD')-key('KeyA')+pad.x,dz=key('KeyS')-key('KeyW')+pad.y;
  const speed=(key('ShiftLeft')||key('ShiftRight')?5.4:2.95)*dt/Math.max(1,Math.hypot(dx,dz));
  walk((dx*Math.cos(yaw)+dz*Math.sin(yaw))*speed,(dz*Math.cos(yaw)-dx*Math.sin(yaw))*speed);
  const motion=!matchMedia('(prefers-reduced-motion: reduce)').matches;
  if(dx||dz)step+=speed*3.1;
  camera.position.y=1.68+(motion&&(dx||dz) ? .024*Math.sin(step):0);
  camera.rotation.set(pitch,yaw,0,'YXZ');camera.updateMatrixWorld();
  $('room').textContent=camera.position.z>4.6&&!(camera.position.z<7&&Math.cos(yaw)>.6)?'02 · Archivo':'01 · Estudio';
  near=-1;let best=Infinity;
  const used=[];
  labels.forEach((el,i)=>{
   el.hidden=true;if(!team[i])return;
   const anchor=desks[i].localToWorld(V(0,2.23,.56)),dist=anchor.distanceTo(camera.position);
   if(dist>10||dist<1||anchor.clone().applyMatrix4(camera.matrixWorldInverse).z>0)return;
   if((anchor.z-4.6)*(camera.position.z-4.6)<0){
    const t=(4.6-camera.position.z)/(anchor.z-camera.position.z);
    if(Math.abs(camera.position.x*(1-t)+anchor.x*t)>1.95)return;
   }
   anchor.project(camera);
   const x=(anchor.x+1)*w/2,y=(1-anchor.y)*h/2-(w<800?12:0);
   const threshold=w<=810?55:109;
   if(x<threshold||x>w-threshold||y<85||y>h-50||used.some(([u,v])=>Math.abs(u-x)<2*threshold&&Math.abs(v-y)<72))return;
   used.push([x,y]);el.hidden=false;el.style.left=x+'px';el.style.top=y+'px';
   const score=Math.abs(x-w/2)+dist*6;
   if(score<best&&Math.abs(x-w/2)<w*.19){near=i;best=score}
  });
  labels.forEach((el,i)=>el.classList.toggle('focus',near===i));
  if(motion)heads.forEach((o,i)=>{o.rotation.y=Math.sin(now*.00083+i*3)*.255;o.rotation.x=-.1+.055*Math.sin(now*.002+i)});
  renderer.render(scene,camera);
 }
 window.addEventListener('keydown',e=>{
  if(tab!=='office'||$('card').open||e.altKey||e.ctrlKey||e.metaKey||e.target.tagName==='SELECT')return;
  if(e.code==='Escape'){
   // Con el ratón capturado, el navegador lo libera y pointerlockchange abre el menú.
   if(!locked()&&!e.repeat){e.preventDefault();menu()}
   return;
  }
  keys.add(e.code);
  if(e.repeat)return;
  if(e.code==='KeyE'){const i=target3d();if(i===-1)$('directory').click();else interact(i)}
  if(e.code==='KeyH')home();
  if(e.code==='KeyG')$('light').click();
  if(e.code==='KeyM')$('directory').click();
 });
 window.addEventListener('keyup',e=>keys.delete(e.code));
 window.addEventListener('blur',()=>{keys.clear();drag=null;resetPad()});
 $('home').onclick=home;
 $('version').addEventListener('change',()=>{$('version').blur();home()});
 $('light').onclick=()=>{
  day=!day;ambient.intensity=day?1.9:.42;sun.intensity=day?2.1:.28;
  lamps.color.set(day?0xffffff:0x48576c);sky.color.set(day?0xffffff:0x293960);
  $('light').setAttribute('aria-pressed',String(!day));
 };
 // Ratón capturado como en un juego. Si el navegador lo rechaza se mantiene el arrastre.
 const locked=()=>document.pointerLockElement===canvas;
 const playing=()=>tab==='office'&&!$('card').open;
 let wanted=false,blocked=false,lastTry=false,timer=0,opened=0;
 function lock(last=false){
  clearTimeout(timer);
  if(!playing()||locked())return;
  if(!canvas.requestPointerLock){blocked=true;return}
  blocked=false;lastTry=last;
  canvas.requestPointerLock()?.catch?.(()=>{});
 }
 function look(){$('look').textContent=locked()?'Ratón para mirar':'Clic para mirar'}
 function resume(){if(wanted)lock()}
 function menu(){
  opened=performance.now();
  modal('<h2>Opciones</h2><button class="primary" data-act="play">Continuar</button>'+
  '<label class="option">Sensibilidad del ratón<input id="sense" type="range" min="0.2" max="3" step="0.1" value="'+prefs.sense+'"></label>'+
  '<label class="option">Invertir eje vertical<input id="invert" type="checkbox" '+(prefs.invert?'checked':'')+'></label>'+
  '<div class="row"><button data-act="light">Luces</button><button data-act="home">Volver a la entrada</button><button data-act="full">Pantalla completa</button></div>'+
  '<div class="row"><button data-act="directory">Directorio</button><button data-tab="work">Tareas</button><button data-tab="notes">Pizarra</button><button data-act="quota">Cuotas</button></div>');
  $('sense').oninput=e=>{prefs.sense=+e.target.value;savePrefs()};
  $('invert').onchange=e=>{prefs.invert=e.target.checked;savePrefs()};
  $('info').querySelector('[data-act=play]').focus();
 }
 $('info').addEventListener('click',e=>{
  const act=e.target.closest('[data-act]')?.dataset.act;
  if(act==='play'||act==='home'){if(act==='home')home();wanted=true;$('card').close()}
  else if(act)$(act).click();
 });
 // El mismo Esc que libera el ratón no debe cerrar el menú recién abierto.
 $('card').addEventListener('cancel',e=>{if(performance.now()-opened<300)e.preventDefault()});
 $('options').onclick=menu;
 document.addEventListener('pointerlockchange',()=>{
  keys.clear();drag=null;look();
  if(locked()){
   wanted=true;blocked=false;document.activeElement?.blur();
   if(!playing())document.exitPointerLock();
  }else if(playing())menu();
 });
 document.addEventListener('pointerlockerror',()=>{
  blocked=true;
  // Chrome rechaza la captura durante algo más de un segundo después de pulsar Esc.
  if(!lastTry)timer=setTimeout(()=>lock(true),1300);
 });
 document.addEventListener('mousemove',e=>{
  if(!locked()||!playing())return;
  const turn=v=>limit(v,-250,250)*.0022*prefs.sense;
  yaw-=turn(e.movementX);pitch=limit(pitch-turn(e.movementY)*(prefs.invert?-1:1),-1.23,1.23);
 });
 canvas.onpointerdown=e=>{
  if(e.button)return;
  if(locked()){interact(target3d());return}
  canvas.setPointerCapture(e.pointerId);drag={x:e.clientX,y:e.clientY,yaw,pitch,moved:false,mouse:e.pointerType==='mouse'};
  if(drag.mouse)lock();
 };
 canvas.onpointermove=e=>{
  if(!drag)return;
  const x=e.clientX-drag.x,y=e.clientY-drag.y;
  if(Math.abs(x)+Math.abs(y)>4)drag.moved=true;
  if(drag.moved){yaw=drag.yaw-x*.005;pitch=limit(drag.pitch-y*.005,-1.23,1.23)}
 };
 canvas.onpointerup=e=>{
  if(drag&&!drag.moved&&(!drag.mouse||blocked))interact(hit(e.offsetX,e.offsetY));drag=null;
 };
 canvas.onpointercancel=()=>drag=null;
 const stick=$('pad');
 function resetPad(){pad.x=pad.y=0;stick.firstElementChild.style.transform=''}
 stick.onpointerdown=e=>{stick.setPointerCapture(e.pointerId);stick.onpointermove(e)};
 stick.onpointermove=e=>{
  if(!stick.hasPointerCapture(e.pointerId))return;
  const r=stick.getBoundingClientRect();
  pad.x=limit((e.clientX-r.left-49)/32,-1,1);pad.y=limit((e.clientY-r.top-49)/32,-1,1);
  stick.firstElementChild.style.transform='translate('+pad.x*30+'px,'+pad.y*30+'px)';
 };
 stick.onlostpointercapture=resetPad;
 window.addEventListener('resize',resize);
 resize();home();requestAnimationFrame(frame);
 return {update,go,resize,activity,resume,news:redraw};
}
