function makeOffice(){
 const T=THREE,canvas=$('world'),scene=new T.Scene(),camera=new T.PerspectiveCamera(60,1,.04,70);
 const renderer=new T.WebGLRenderer({canvas,antialias:true,alpha:false,powerPreference:'low-power'});
 renderer.toneMapping=T.ACESFilmicToneMapping;
 // Las sombras se calculan al cargar y cuando alguien gira en su silla, no en cada fotograma.
 renderer.shadowMap.enabled=true;renderer.shadowMap.type=T.PCFSoftShadowMap;renderer.shadowMap.autoUpdate=false;
 const art=officeArt(T,renderer);
 const {V,half,rand,group,live,box,orb,cylinder,panel,flat,torus,block,rod,lathe,bake,texture,kinds,satin,metal,glow,lamp,oak,walnut,shadow,edge,halo,ao,photo,poster,plant,mug,books,trophy}=art;
 const limit=(v,min,max)=>Math.min(max,Math.max(min,v));
 const navy=0x1f2f49,gold=0xffd23f,orange=0xff9d3b,coral=0xff6a3d,wall=0xf1ece2;

 // Luz ------------------------------------------------------------------
 const ambient=new T.HemisphereLight(0xe6efff,0xc7a98a,1),sun=new T.DirectionalLight(0xffd6a3,4);
 const ray0=V(1,-.62,-.3).normalize();
 sun.target.position.set(0,1.5,4);sun.position.copy(sun.target.position).addScaledVector(ray0,-20);
 sun.castShadow=true;sun.shadow.mapSize.set(2048,2048);sun.shadow.bias=-.0004;sun.shadow.normalBias=.025;sun.shadow.radius=2.5;
 Object.assign(sun.shadow.camera,{left:-11,right:11,top:7.5,bottom:-7.5,near:6,far:34});
 const lights=[-1,9].map(z=>{const l=new T.PointLight(0xffe2bd,8,11,1.6);l.position.set(0,3.1,z);scene.add(l);return l});
 scene.add(ambient,sun,sun.target);
 function surroundings(){
  // Entorno sencillo para los reflejos: ventanal, techo claro y suelo.
  const s=new T.Scene(),add=(c,x,y,z,w,h,d)=>{const m=new T.Mesh(new T.BoxGeometry(w,h,d),new T.MeshBasicMaterial({color:c}));m.position.set(x,y,z);s.add(m)};
  const hot=new T.Color(0xffe3bd).multiplyScalar(5),bar=new T.Color(0xffffff).multiplyScalar(4);
  s.background=new T.Color(0x7f8894);add(hot,-6,1.5,0,.1,3,12);add(0xe9e2d6,0,4,0,12,.1,14);add(0x8a8378,0,-1.7,0,12,.1,14);add(0xd8d0c4,6,1,0,.1,6,14);
  for(const x of [-2,2])add(bar,x,3.6,0,.3,.1,10);
  const pm=new T.PMREMGenerator(renderer);scene.environment=pm.fromScene(s,.03).texture;pm.dispose();
 }
 surroundings();

 // Edificio -------------------------------------------------------------
 const front=group(scene),rear=group(scene),both=group(scene);
 const floor=texture(1024,1024,c=>{
  c.fillStyle='#b9b1a4';c.fillRect(0,0,1024,1024);
  for(let i=0;i<70;i++){const x=rand()*1024,y=rand()*1024,r=60+rand()*190,g=c.createRadialGradient(x,y,0,x,y,r);g.addColorStop(0,rand()<.5?'#ffffff12':'#5a504512');g.addColorStop(1,'#ffffff00');c.fillStyle=g;c.fillRect(x-r,y-r,2*r,2*r)}
  for(let i=0;i<9000;i++){c.fillStyle=['#ffffff1c','#6e655a22','#3f3a3522'][i%3];c.fillRect(rand()*1024,rand()*1024,1+rand()*2,1+rand()*2)}
  c.strokeStyle='#6b625640';c.lineWidth=3;c.strokeRect(0,0,1024,1024);
 },{lit:true,roughness:.36});
 floor.map.wrapS=floor.map.wrapT=T.RepeatWrapping;floor.map.repeat.set(4,6.33);
 flat(both,floor,0,0,4,12,19);
 // El pasillo es un tramo del circuito: asfalto, pianos y parrilla de salida.
 const lane=texture(256,2048,c=>{
  c.fillStyle='#353b48';c.fillRect(0,0,256,2048);
  for(let i=0;i<26000;i++){c.fillStyle=rand()<.5?'#ffffff12':'#0000001c';c.fillRect(rand()*256,rand()*2048,2,2)}
  for(const x of [78,170]){const g=c.createLinearGradient(x-20,0,x+20,0);g.addColorStop(0,'#10131a00');g.addColorStop(.5,'#10131a55');g.addColorStop(1,'#10131a00');c.fillStyle=g;c.fillRect(x-20,0,40,2048)}
  c.fillStyle='#f4f2ea';c.fillRect(6,0,7,2048);c.fillRect(243,0,7,2048);
  for(let y=1400;y>860;y-=126)for(const k of [0,1]){const x=k?146:34,yy=y-k*60;c.fillRect(x,yy,76,6);c.fillRect(x,yy,6,34);c.fillRect(x+70,yy,6,34)}
  for(let i=0;i<20;i++)for(let j=0;j<3;j++)if((i+j)%2)c.fillRect(13+i*11.5,560+j*14,11.5,14);
  for(let y=30;y<520;y+=100)c.fillRect(124,y,8,54);for(let y=1500;y<2040;y+=100)c.fillRect(124,y,8,54);
 },{lit:true,roughness:.85});
 flat(both,lane,0,.016,4.5,2.1,16.4);
 for(let i=0;i<41;i++)for(const k of [-1,1])block(i<20?front:rear,i%2?0xf5f2ea:0xe2432f,k*1.14,.008,-3.5+i*.4,.18,.036,.4,.012);

 const plaster=(p,...v)=>box(p,wall,...v);
 plaster(both,6.12,2,4,.24,4,19);box(both,0xece7dd,0,4.06,4,12.4,.12,19.4);
 for(const [p,z,y] of [[front,-5.4,0],[rear,13.4,0]])box(p,navy,0,2,z,12,4,.2);
 for(let i=0;i<13;i++)block(i<7?front:rear,oak,0,3.88,-4.8+i*1.5,11.9,.2,.1,.012);
 for(const [p,z0] of [[front,-.5],[rear,9]])for(const x of [-1.55,1.55]){
  block(p,satin(0x1a2334),x,3.36,z0,.13,.07,7.6,.02);box(p,lamp(0xfff3dd),x,3.318,z0,.08,.012,7.5);
  for(const k of [-3,3])rod(p,satin(0x1a2334),[x,3.38,z0+k],[x,4,z0+k],.008);
 }
 // Listones de roble en los fondos.
 for(let i=0;i<78;i++){const x=-5.86+i*.152;if(Math.abs(x)>2.86)box(front,oak,x,2,-5.26,.085,4,.07);box(rear,oak,x,2,13.27,.085,4,.07)}
 // Ventanal con carpintería y banco verde.
 const glassy=new T.MeshStandardMaterial({color:0xbfe2ff,transparent:true,opacity:.09,roughness:.05,metalness:.2,depthWrite:false});
 const glass=(p,x,y,z,w,h,a)=>{const o=panel(p,glassy,x,y,z,w,h,a);o.userData.solo=true};
 glass(both,-5.96,2,4,19,3.6,half);
 for(let z=-5.5;z<=13.5;z+=1.9)block(z<4?front:rear,satin(0x1b2538),-5.95,2,z,.14,4,.07,.012);
 for(const [p,z,l] of [[front,-.45,10.1],[rear,9.05,8.9]]){
  block(p,satin(0x1b2538),-5.95,2.96,z,.12,.06,l,.012);plaster(p,-5.95,3.8,z,.26,.42,l);
  block(p,oak,-5.72,.42,z,.5,.05,l,.015);plaster(p,-5.74,.2,z,.42,.4,l);
 }
 for(let i=0;i<9;i++){const z=-4.7+i*2.05;if(Math.abs(z+1.7)<2.1)continue;plant(z<4.6?front:rear,-5.72,z,.52+rand()*.16,.44,[0xf1eee7,0xc8683f,0x2f4a63][i%3],false)}
 for(const x of [5.93])block(both,oak,x,.07,4,.05,.14,18.7,.01);
 // Franja de la escudería en el muro derecho.
 for(let i=0;i<3;i++)box(both,[gold,orange,coral][i],5.995,.52+i*.13,4,.01,.085,18.8);
 for(const [x,w,a] of [[5.98,18.8,-half]]){const e=panel(both,edge,x-.005,.3,4,w,.6,a);e.renderOrder=1}
 const top=panel(both,edge,5.985,3.72,4,18.8,.55,-half);top.rotation.z=Math.PI;

 // Vistas: la bahía, la isla y el volcán, de día y de noche.
 function view(night){
  return texture(2048,1024,c=>{
   const h=655,g=c.createLinearGradient(0,0,0,h);
   (night?[[0,'#070d22'],[.6,'#15285a'],[1,'#3b4b86']]:[[0,'#4aa3e6'],[.5,'#a5d8f5'],[.82,'#ffe5c2'],[1,'#ffcf9c']]).forEach(v=>g.addColorStop(...v));c.fillStyle=g;c.fillRect(0,0,2048,h);
   if(night)for(let i=0;i<420;i++){c.fillStyle='rgba(255,255,255,'+(.25+rand()*.7)+')';const s=rand()<.1?3:1.6;c.fillRect(rand()*2048,rand()*h*.85,s,s)}
   const sx=1330,sy=night?250:h-88,r=c.createRadialGradient(sx,sy,0,sx,sy,night?170:460);
   r.addColorStop(0,night?'#f4f3ffee':'#fffbe8');r.addColorStop(night?.16:.1,night?'#dfe5ff':'#fff0c4');r.addColorStop(night?.18:.13,night?'#a9bbff44':'#ffdc9caa');r.addColorStop(1,'#ffd79c00');c.fillStyle=r;c.fillRect(0,0,2048,h);
   for(let i=0;i<26;i++){const x=rand()*2048,y=150+rand()*330,w=70+rand()*210;c.fillStyle=night?'#5b6ca52a':'#ffffff55';for(let j=0;j<6;j++){c.beginPath();c.ellipse(x+(j-2.5)*w*.17,y-rand()*10,w*.17,8+rand()*13,0,0,7);c.fill()}}
   const sea=c.createLinearGradient(0,h,0,1024);(night?[[0,'#30407a'],[1,'#0a1430']]:[[0,'#8fd6e6'],[.3,'#3fb0d3'],[1,'#1b7cb0']]).forEach(v=>sea.addColorStop(...v));c.fillStyle=sea;c.fillRect(0,h,2048,1024-h);
   for(let i=0;i<700;i++){const y=h+3+Math.pow(rand(),1.7)*365,d=(y-h)/370,n=i<220;c.fillStyle=n?(night?'#cdd6ff66':'#fff3cfaa'):(night?'#8fa4e01c':'#ffffff3a');c.fillRect(n?sx+(rand()-.5)*(60+d*330):rand()*2048,y,8+d*60*rand(),1+d*3)}
   const hill=(x,w,t,col)=>{c.fillStyle=col;c.beginPath();c.moveTo(x-w,h+6);for(let i=0;i<=40;i++){const u=i/40;c.lineTo(x-w+u*2*w,h+5-t*Math.pow(Math.sin(u*Math.PI),1.3)*(1+.13*Math.sin(u*21)))}c.lineTo(x+w,h+6);c.fill()};
   hill(250,330,54,night?'#22335f':'#8fb9cf');hill(1800,310,70,night?'#22335f':'#8fb9cf');
   // Volcán y laderas.
   c.fillStyle=night?'#241f3d':'#8d6a72';c.beginPath();c.moveTo(560,h+6);c.quadraticCurveTo(770,h-90,828,h-262);c.lineTo(850,h-250);c.lineTo(872,h-256);c.lineTo(898,h-264);c.quadraticCurveTo(960,h-90,1180,h+6);c.fill();
   c.fillStyle=night?'#17142b':'#75545f';c.beginPath();c.moveTo(898,h-264);c.quadraticCurveTo(960,h-90,1180,h+6);c.lineTo(930,h+6);c.quadraticCurveTo(900,h-120,872,h-256);c.fill();
   for(const [a,b,w] of [[846,800,9],[866,884,7],[856,846,5]]){c.strokeStyle=night?'#ff7a35':'#ff8a45';c.lineWidth=w;c.beginPath();c.moveTo(a,h-250);c.quadraticCurveTo(a-6,h-160,b,h-70);c.stroke()}
   for(let i=0;i<11;i++){c.fillStyle=night?'#8f7fa02e':'#fff6ee66';c.beginPath();c.arc(866+i*17+rand()*14,h-282-i*15,22+i*6,0,7);c.fill()}
   hill(690,240,72,night?'#1b3a4a':'#5da36d');hill(1050,250,60,night?'#173342':'#4d955f');hill(870,330,34,night?'#122a38':'#7dbb69');
   for(let i=0;i<60;i++){const x=560+rand()*620;c.fillStyle=night?(i%3?'#183341':'#ffd88f'):['#f3a3c2','#3f8656','#f7c0d4'][i%3];const s=night&&i%3===0?2:5+rand()*6;c.beginPath();c.arc(x,h-8-rand()*22,s,0,7);c.fill()}
   c.strokeStyle=night?'#ffd98f':'#454c5e';c.lineWidth=5;c.beginPath();c.moveTo(560,h-8);c.bezierCurveTo(720,h-50,860,h+10,960,h-28);c.bezierCurveTo(1040,h-54,1110,h-14,1175,h-6);c.stroke();
   if(!night)for(const [x,y,s,k] of [[470,330,1,'#ff6a3d'],[1560,260,.75,'#ffd23f']]){c.save();c.translate(x,y);c.scale(s,s);c.fillStyle=k;c.beginPath();c.arc(0,0,30,0,7);c.fill();c.fillStyle='#ffffffaa';c.beginPath();c.ellipse(0,0,11,30,0,0,7);c.fill();c.fillStyle='#7a5134';c.fillRect(-7,42,14,11);c.restore()}
  });
 }
 const dome=new T.CylinderGeometry(34,34,30,40,1,true,Math.PI*1.03,Math.PI*.94);
 const skies=[false,true].map(n=>{
  const m=view(n);m.side=T.BackSide;m.fog=false;const o=new T.Mesh(dome,m);o.position.set(0,1.6+30*(655/1024-.5),4);scene.add(o);return o;
 });
 skies[1].scale.setScalar(.985);skies[1].material.transparent=true;skies[1].material.opacity=0;skies[1].material.depthWrite=false;
 // Terraza.
 block(both,oak,-7,-.08,4,1.9,.1,19,.01);
 for(const y of [.5,.95])rod(both,metal(0xdfe5ec),[-7.85,y,-5.5],[-7.85,y,13.5],.018);
 for(let z=-5.5;z<14;z+=1.9)rod(both,metal(0xdfe5ec),[-7.85,0,z],[-7.85,.95,z],.02);

 // Pantallas ------------------------------------------------------------
 function display(p,x,y,z,w,h,m,a=0,rim=0x141c2b){
  const o=group(p,x,y,z,a);block(o,satin(rim),0,0,0,w+.12,h+.12,.1,.03);
  const face=panel(o,m,0,0,.052,w,h);face.userData.solo=true;return o;
 }
 const wrap=(c,text,x,y,width,lines,step)=>{
  const words=String(text).split(/\s+/).filter(Boolean);let line='';
  while(words.length&&lines>0){
   const next=line?line+' '+words[0]:words[0];
   if(c.measureText(next).width<=width||!line){line=next;words.shift();if(words.length)continue}
   lines--;
   if(!lines&&words.length)line+='…';
   c.fillText(line,x,y,width);y+=step;line='';
  }
  return y;
 };
 const face='Bahnschrift,"Segoe UI",Arial',painters={};
 // Lienzo que solo se redibuja cuando cambian sus datos.
 function board(name,w,h,paint){
  return texture(w,h,(c,done)=>{painters[name]=()=>{c.save();paint(c,w,h);c.restore();done()};painters[name]()});
 }
 let cover=null;
 const main=board('main',1280,640,c=>{
  c.fillStyle='#1f3145';c.fillRect(0,0,1280,640);if(cover)c.drawImage(cover,65,56,590,272,0,0,1280,640);
  const g=c.createLinearGradient(0,0,0,640);g.addColorStop(0,'#18112d30');g.addColorStop(.5,'#14193950');g.addColorStop(1,'#0b1130e6');c.fillStyle=g;c.fillRect(0,0,1280,640);
  c.save();c.translate(640,300);c.transform(1,0,-.22,1,0,0);
  c.font='1000 178px Arial';c.textAlign='center';c.lineWidth=7;c.shadowColor='#182445';c.shadowOffsetY=12;c.shadowBlur=6;
  c.strokeStyle=c.fillStyle='white';c.strokeText('RÁFAGA',0,0);c.fillText('RÁFAGA',0,0);
  c.shadowOffsetY=0;c.shadowBlur=0;c.fillStyle='#ffd23f';c.fillRect(-300,38,600,70);c.fillStyle='#151a38';c.font='900 41px Arial';c.fillText('C O P A   D E L   A L B A',0,88);c.restore();
  // La vuelta en curso: avance de la versión elegida.
  const n=done(list),all=list.length||1,x=150,w=980;
  c.font='600 34px '+face;c.fillStyle='#fff';c.fillText('Versión '+$('version').value,x,520);c.textAlign='right';c.fillText(n+' de '+list.length+' tareas',x+w,520);
  c.fillStyle='#ffffff30';c.fillRect(x,546,w,14);c.fillStyle='#ffd23f';c.fillRect(x,546,w*n/all,14);
  for(let i=0;i<2;i++)for(let j=0;j<4;j++){c.fillStyle=(i+j)%2?'#fff':'#141a30';c.fillRect(x+w+i*9,535+j*9,9,9)}
 });
 photo('cerezos',i=>{cover=i;painters.main()});
 display(front,0,2.04,-5.12,5.45,2.72,main);
 for(const k of [-1,1]){block(front,glow(gold),k*2.83,2.04,-5.1,.035,2.84,.03,.01);const s=panel(front,halo,k*2.83,2.04,-5.2,1.3,4.2);s.material=halo}
 const paper=['#ffd84f','#ff9d7a','#7fe3cd','#a9c8ff'];
 const noteboard=board('notes',1280,729,(c,w,h)=>{
  c.fillStyle='#fbfcfd';c.fillRect(0,0,w,h);
  c.fillStyle='#e8edf2';for(let x=40;x<w;x+=40)for(let y=130;y<h;y+=40)c.fillRect(x,y,3,3);
  c.fillStyle='#17273f';c.font='700 74px '+face;c.fillText('Pizarra',48,92);
  c.font='600 34px '+face;c.textAlign='right';c.fillStyle='#e2432f';c.fillText(connected?'Escribe un encargo':'Sin conexión local',1232,84);c.textAlign='left';
  const notes=jobs.slice(0,6);
  if(!notes.length)[['Elige destinatario','Automático, Codex, Claude o ambos'],['Cuenta qué necesitas','El equipo trabaja en una copia'],['Vuelve por la respuesta','Aparece aquí y en Novedades']].forEach((v,i)=>notes.push({title:v[0],prompt:v[1],i}));
  notes.forEach((j,i)=>{
   const x=54+i%3*402,y=136+Math.floor(i/3)*292;
   c.save();c.translate(x+185,y+130);c.rotate([-.025,.018,-.012,.02,-.02,.014][i]);
   c.shadowColor='#17273f40';c.shadowBlur=18;c.shadowOffsetY=9;c.fillStyle=j.title?paper[i]:active(j)?paper[0]:j.status==='Error'?paper[1]:paper[j.agent==='codex'?2:3];c.fillRect(-180,-126,360,252);c.shadowColor='transparent';
   c.fillStyle='#17273f';c.font='700 34px '+face;c.fillText(j.title||agentNames[j.agent],-156,-78,312);
   if(!j.title){c.font='600 25px '+face;c.fillStyle='#17273fbb';c.fillText(j.status,-156,-44,312)}
   c.fillStyle='#17273f';c.font='28px '+face;wrap(c,j.prompt,-156,j.title?-22:0,312,4,35);
   c.fillStyle='#e2432f';c.beginPath();c.arc(0,-122,11,0,7);c.fill();c.restore();
  });
 });
 display(front,5.93,1.86,-1.7,3.6,2.05,noteboard,-half,0xc9a06c);
 block(front,oak,5.84,.78,-1.7,.16,.035,2.6,.01);for(let i=0;i<4;i++)rod(front,satin([0xe2432f,0x17273f,0x2f67cc,0x2c9a6b][i]),[5.82,.812,-2.5+i*.22],[5.82,.812,-2.34+i*.22],.013);
 const newsboard=board('news',1280,729,c=>{
  const {replies,updates,fresh}=headlines();
  c.fillStyle='#0e1a2e';c.fillRect(0,0,1280,729);
  for(let i=0;i<3;i++){c.fillStyle=['#ffd23f','#ff9d3b','#ff6a3d'][i];c.beginPath();c.moveTo(62+i*24,38);c.lineTo(78+i*24,38);c.lineTo(62+i*24,92);c.lineTo(46+i*24,92);c.fill()}
  c.fillStyle='#fff';c.font='700 68px '+face;c.fillText('Novedades',140,90);
  if(fresh){c.fillStyle='#4fe0c0';c.beginPath();c.roundRect(960,36,274,62,31);c.fill();c.fillStyle='#0e1a2e';c.font='700 36px '+face;c.textAlign='center';c.fillText(fresh+(fresh===1?' nueva':' nuevas'),1097,80);c.textAlign='left'}
  replies.forEach((r,i)=>{
   const x=40+i*610;c.fillStyle='#1b2c47';c.beginPath();c.roundRect(x,122,590,318,18);c.fill();c.fillStyle=r.color;c.fillRect(x,146,8,270);
   c.font='700 46px '+face;c.fillText(r.name,x+34,180);c.fillStyle='#ffd23f';c.font='600 27px '+face;c.fillText(r.state,x+34,220,526);
   c.fillStyle='#f4f7ff';c.font='30px '+face;wrap(c,r.text,x+34,268,524,5,37);
  });
  updates.slice(0,5).forEach((u,i)=>{
   const y=494+i*50;c.fillStyle=u.color;c.beginPath();c.arc(58,y-10,8,0,7);c.fill();if(i<4){c.fillStyle='#ffffff25';c.fillRect(57,y+4,2,28)}
   c.fillStyle=u.color;c.font='600 30px '+face;c.fillText(u.who,84,y,126);c.fillStyle='#f4f7ff';c.font='30px '+face;wrap(c,u.title,216,y,1020,1,0);
  });
 });
 display(front,-5.42,1.86,-1.7,3.6,2.05,newsboard,half);
 for(const z of [-3.2,-.2])rod(front,satin(0x1a2334),[-5.5,.4,z],[-5.5,4,z],.03);
 // Depósitos: la cuota restante de cada cuenta, como el combustible de un coche.
 const fuel=['codex','claude'].map((id,i)=>{
  const m=board('fuel'+i,400,640,(c,w,h)=>{
   const q=[...(quotas[id]||[])].sort((a,b)=>a.remaining-b.remaining)[0],v=q?.remaining,col=v===undefined?'#5d6d86':v<=5?'#ff5a45':v<=20?'#ffd23f':agentColor[id];
   c.fillStyle='#0e1a2e';c.fillRect(0,0,w,h);c.textAlign='center';c.fillStyle='#fff';c.font='700 56px '+face;c.fillText(agentNames[id],200,76);
   for(let k=0;k<12;k++){c.fillStyle=v!==undefined&&k<Math.ceil(v/100*12)?col:'#ffffff16';c.beginPath();c.roundRect(110-k*2+22,470-k*31,136+k*4-44+k*0,22,6);c.fill()}
   c.fillStyle=col;c.font='700 '+(v===undefined?44:88)+'px '+face;c.fillText(v===undefined?'Sin lectura':v+' %',200,574);
   c.fillStyle='#b9c6da';c.font='600 30px '+face;c.fillText(q?q.label:'Cuota',200,616);
  });
  return display(front,i?4.15:-4.15,2.35,-5.14,1.1,1.76,m);
 });
 for(const [z,name] of [[2.1,'lava'],[7,'cristales'],[10.9,'orilla']])display(z<4.6?front:rear,5.94,2.12,z,2.9,1.45,poster(name),-half,0xc9a06c);
 display(rear,0,2.12,13.16,4.2,2.1,poster('surf'),Math.PI);

 // Mobiliario común -----------------------------------------------------
 function sign(p,text,x,y,z,w,a){
  panel(p,texture(768,128,c=>{c.fillStyle='#17273f';c.fillRect(0,0,768,128);for(let i=0;i<3;i++){c.fillStyle=['#ffd23f','#ff9d3b','#ff6a3d'][i];c.beginPath();c.moveTo(52+i*22,30);c.lineTo(66+i*22,30);c.lineTo(48+i*22,98);c.lineTo(34+i*22,98);c.fill()}
   c.fillStyle='#fff';c.font='700 84px '+face;c.fillText(text,136,94)}),x,y,z,w,w/6,a);
 }
 for(const k of [-1,1]){
  // Mampara baja con vidrio entre estudio y archivo.
  block(front,oak,k*3.95,.5,4.6,3.9,1,.16,.015);block(front,oak,k*3.95,1.015,4.6,3.96,.05,.24,.015);
  glass(both,k*3.95,2.1,4.6,3.9,2.1,0);
  for(const x of [2.02,3.98,5.9])block(front,satin(0x1b2538),k*x,2,4.6,.08,4,.12,.012);
  block(front,satin(0x1b2538),k*3.95,3.17,4.6,3.9,.07,.12,.012);
 }
 block(front,navy,0,3.46,4.6,11.9,.52,.2,.015);
 sign(front,'Archivo',0,3.46,4.49,2.7,Math.PI);sign(rear,'Estudio',0,3.46,4.71,2.7,0);
 // Barra de café.
 const bar=group(front,-4.05,0,4.12);
 block(bar,navy,0,.46,0,2.5,.9,.56,.02);for(let i=0;i<16;i++)box(bar,oak,-1.18+i*.157,.47,-.29,.08,.8,.02);
 block(bar,walnut,0,.945,0,2.66,.06,.7,.02,2);ao(bar,0,-.1,3.3,1.5);
 block(bar,satin(0xe2432f),-.62,1.2,.02,.56,.42,.4,.05,2);block(bar,metal(0xc9d0da),-.62,1.02,-.14,.44,.03,.24,.01);rod(bar,metal(0xc9d0da),[-.62,1.24,-.18],[-.62,1.14,-.2],.03);box(bar,glow(0xffd23f),-.42,1.33,-.184,.04,.04,.01);
 mug(bar,0xffffff,-.62,1.035,-.17);for(let i=0;i<5;i++)mug(bar,[0xffd23f,0xff6a3d,0x3fdcbd,0x74aaff,0xc08bff][i],-.1+i*.17,.975,.12*(i%2),i);
 lathe(bar,satin(0xf4efe4),[[0,0],[.12,0],[.2,.09],[.19,.09],[.1,.02]],.95,.975,0);for(let i=0;i<5;i++)orb(bar,[0xff8f33,0xe2432f,0x8fc04a][i%3],.95+Math.cos(i*1.4)*.075,1.055,Math.sin(i*1.4)*.075,.09,.09,.09);
 for(const x of [-.7,.7]){rod(bar,satin(0x1a2334),[x,2.45,0],[x,4,0],.006);lathe(bar,satin(gold),[[.03,.2],[.06,.19],[.19,0],[.175,0],[.05,.17]],x,2.26,0);orb(bar,lamp(0xffe7bd),x,2.3,0,.11,.11,.11)}
 // Sofá y mesa auxiliar.
 const sofa=group(front,4.05,0,4.02);ao(sofa,0,-.15,3.1,1.8);
 block(sofa,0xd9603b,0,.25,-.06,2.3,.26,.82,.07,2);for(const k of [-1,1]){block(sofa,0xe27149,k*.52,.43,-.1,1.0,.17,.72,.07,2);block(sofa,0xd9603b,k*1.13,.42,-.06,.2,.44,.82,.08,2);block(sofa,0xe27149,k*.52,.72,.2,1.0,.46,.2,.08,2).rotation.x=.12;for(const z of [-.38,.26])rod(sofa,oak,[k*1.05,0,z],[k*1.02,.14,z],.022,.028)}
 block(sofa,gold,-.78,.66,.02,.4,.38,.13,.06,2).rotation.set(.2,.2,.1);block(sofa,0x2f4a63,.72,.65,.02,.38,.36,.13,.06,2).rotation.set(.2,-.25,-.1);
 plant(front,5.45,2.98,.95,0,0xf1eee7);plant(front,-5.1,3.0,.7,0,0xc8683f);
 for(const x of [-3.05,3.05])plant(front,x,-4.62,.9,0,x<0?0x2f4a63:0xf1eee7);
 // Vitrina del archivo.
 for(const k of [-1,1]){
  const s=group(rear,k*4.1,0,12.98);ao(s,0,-.1,3.4,1);block(s,walnut,0,.35,0,2.7,.7,.4,.02);for(let i=0;i<3;i++){block(s,walnut,0,1.25+i*.62,.02,2.7,.045,.36,.012);box(s,lamp(0xffe7bd),0,1.222+i*.62,-.12,2.5,.008,.02)}
  for(let i=0;i<9;i++){
   const x=-1.1+i%3*1.1,y=.705+(i<3?0:.57+Math.floor((i-3)/3)*.62);
   const w=(i*5+(k>0?2:0))%4;
   if(w===0)trophy(s,x,y,-.02,.82,[0xf2bd42,0xc9d0da,0xc98a4e][i%3]);
   if(w===1)books(s,[0x2f4a63,0xd9603b,0xf2d8b3,0x3fdcbd,0xffd23f],x,y,0,.2+i);
   if(w===2){const c=[0xffd23f,0xff6a3d,0x74aaff][i%3];orb(s,satin(c),x,y+.17,0,.32,.32,.36);orb(s,satin(0x10182a),x,y+.17,-.055,.27,.13,.28);block(s,satin(c),x,y+.03,0,.24,.06,.24,.02)}
   if(w===3){plant(s,x,0,.3,y,0xf1eee7,false)}
  }
 }
 plant(rear,5.35,5.3,.95,0,0xc8683f);plant(rear,-5.0,12.3,1,0,0xf1eee7);
 bake(front);bake(rear);bake(both);
 for(const g of [front,rear,both])g.traverse(o=>{if([floor,lane].includes(o.material))o.castShadow=false;if(o.material===glassy)o.castShadow=false});

 // Aire: haces de sol y polvo en suspensión.
 const air=group(scene),fade=texture(64,4,c=>{const g=c.createLinearGradient(0,0,64,0);g.addColorStop(0,'#fff0d0');g.addColorStop(1,'#fff0d000');c.fillStyle=g;c.fillRect(0,0,64,4)},{alpha:true,additive:true,opacity:.045,side:T.DoubleSide});
 for(let i=0;i<10;i++)for(let k=0;k<2;k++){
  const z=-4.55+i*1.9+(k-.5)*.7,g=new T.BufferGeometry(),a=V(-5.85,.6,z),b=V(-5.85,2.9,z),d=ray0.clone().multiplyScalar(4.4);
  g.setAttribute('position',new T.Float32BufferAttribute([a,b,a.clone().add(d),b.clone().add(d)].flatMap(v=>v.toArray()),3));
  g.setAttribute('normal',new T.Float32BufferAttribute([0,0,1,0,0,1,0,0,1,0,0,1],3));g.setAttribute('uv',new T.Float32BufferAttribute([0,0,0,1,1,0,1,1],2));g.setIndex([0,2,1,1,2,3]);
  air.add(new T.Mesh(g,fade));
 }
 bake(air);
 const motes=new T.BufferGeometry(),spots=new Float32Array(150*3);
 for(let i=0;i<150;i++)spots.set([-5.6+rand()*6.5,.3+rand()*2.9,-5+rand()*18],i*3);
 motes.setAttribute('position',new T.BufferAttribute(spots,3));
 const dust=new T.Points(motes,new T.PointsMaterial({size:.02,color:0xfff0cf,map:halo.map,transparent:true,opacity:.7,depthWrite:false,blending:T.AdditiveBlending,toneMapped:false}));
 dust.frustumCulled=false;air.add(dust);

 // Puestos --------------------------------------------------------------
 const sites=[[-2.65,-.48,.44],[2.65,-.48,-.44],[-3.05,7.36,2.1],[3.05,7.36,-2.1],[-3.05,10.65,.83],[3.05,10.65,-.83]];
 const slots=sites.map(()=>null),built=new Map();
 const labels=sites.map((_,i)=>{const b=document.createElement('button');b.className='tag';b.dataset.person=i;$('labels').append(b);return b});
 function seat(i){
  const name=team[i]?.name,key=name+i;
  if(slots[i])slots[i].p.visible=false;
  if(!name){slots[i]=null;return}
  if(!built.has(key)){const s=art.station(name,i,sites[i]);s.name=name;scene.add(s.p);s.p.updateWorldMatrix(true,true);s.inverse=s.p.matrixWorld.clone().invert();built.set(key,s)}
  slots[i]=built.get(key);slots[i].p.visible=true;
 }

 const keys=new Set(),pad={x:0,y:0};
 let yaw=0,pitch=0,w,h,near=-1,aimed=-1,day=true,night=0,drag=null,step=0,previous=0,trip=null,dirty=2,checked=0,clock=0;
 // El puerto local cambia en cada arranque: la cookie conserva los ajustes y localStorage cubre file://.
 const levels=['auto','alta','ligera'],prefs={sense:1,invert:false,quality:'auto',night:false};
 try{
  const saved=(document.cookie.match(/(?:^|; )rafaga=([^;]+)/)?.[1]||localStorage.rafaga||'').match(/^([\d.]+)_([01])(?:_([012])_([01]))?$/);
  if(saved){prefs.sense=limit(+saved[1]||1,.2,3);prefs.invert=saved[2]==='1';prefs.quality=levels[saved[3]||0];prefs.night=saved[4]==='1'}
 }catch{}
 function savePrefs(){
  const value=[prefs.sense,Number(prefs.invert),levels.indexOf(prefs.quality),Number(prefs.night)].join('_');
  try{document.cookie='rafaga='+value+'; max-age=31536000; path=/; SameSite=Strict';localStorage.rafaga=value}catch{}
 }
 const still=matchMedia('(prefers-reduced-motion: reduce)');
 // Resolución adaptable: en automático baja si el equipo no llega y vuelve a subir cuando sobra margen.
 let ratio=1,slow=0,quick=0,average=16;
 const roof=()=>prefs.quality==='ligera'?1:Math.min(1.6,devicePixelRatio);
 function quality(){ratio=roof();slow=quick=0;average=16;air.visible=prefs.quality!=='ligera';resize()}
 function adapt(gap){
  if(prefs.quality!=='auto')return;
  average+=(gap-average)*.08;
  slow=average>25?slow+1:0;quick=average<17.5?quick+1:0;
  if(slow>40&&ratio>.62){ratio=Math.max(.62,ratio*.84);slow=0;average=16;resize()}
  if(quick>500&&ratio<roof()){ratio=Math.min(roof(),ratio*1.12);quick=0;resize()}
 }
 function resize(){
  w=canvas.clientWidth;h=canvas.clientHeight;if(!w||!h)return;
  camera.aspect=w/h;camera.fov=limit(2*Math.atan(1.03/camera.aspect)*180/Math.PI,58,98);
  camera.updateProjectionMatrix();renderer.setPixelRatio(ratio);renderer.setSize(w,h,false);dirty=2;
 }
 function illuminate(){
  const mix=(a,b)=>a+(b-a)*night;
  ambient.intensity=mix(.95,.34);ambient.color.set(0xe6efff).lerp(new T.Color(0x7f96e6),night);
  sun.intensity=mix(4.6,.55);sun.color.set(0xffcf96).lerp(new T.Color(0x8fa9ff),night);
  lights.forEach(l=>{l.intensity=mix(5,13);l.color.set(0xfff0dc).lerp(new T.Color(0xffb877),night)});
  for(const m of new Set([...Object.values(kinds),floor,oak,walnut,art.birch,lane]))if(m.envMapIntensity!==undefined)m.envMapIntensity=mix(.62,.16);
  kinds.lamp.color.setScalar(1).lerp(new T.Color(0xffd6a0),night);
  skies[1].material.opacity=night;skies[1].visible=night>0;skies[0].visible=night<1;fade.opacity=.045*(1-night);dust.material.opacity=mix(.7,.25);
  renderer.toneMappingExposure=mix(.98,1.12);dirty=2;
 }
 function travel(x,z,a,p,instant){
  trip=null;dirty=2;
  if(instant||still.matches){camera.position.set(x,1.68,z);yaw=a;pitch=p;return}
  const from=camera.position,turn=Math.atan2(Math.sin(a-yaw),Math.cos(a-yaw)),cross=(from.z-4.6)*(z-4.6)<0;
  trip={t:0,time:cross?1.25:.8,a:[from.x,from.z],b:cross?[0,4.6]:[(from.x+x)/2,(from.z+z)/2],c:[x,z],yaw,turn,pitch,end:p};
 }
 function fly(dt){
  trip.t=Math.min(1,trip.t+dt/trip.time);
  const t=trip.t,k=t*t*(3-2*t),q=[0,1].map(i=>(1-k)*(1-k)*trip.a[i]+2*k*(1-k)*trip.b[i]+k*k*trip.c[i]);
  // Con un cruce de sala la curva se abre para pasar por el hueco de la mampara.
  camera.position.x=q[0];camera.position.z=q[1];yaw=trip.yaw+trip.turn*k;pitch=trip.pitch+(trip.end-trip.pitch)*k;
  if(t===1)trip=null;
 }
 function home(instant){
  const tall=w/h<.85;travel(0,tall?6.51:4.18,0,tall?-.08:-.13,instant===true);
 }
 function go(i){
  const [x,z,a]=sites[i];travel(x+Math.sin(a)*3.05,z+Math.cos(a)*3.05,a,-.12);
 }
 function update(){
  sites.forEach((_,i)=>{
   seat(i);labels[i].hidden=true;
   if(team[i]){labels[i].style.setProperty('--accent',look(team[i].name).color);labels[i].innerHTML=symbol(team[i].name)+'<span><b>'+esc(team[i].name)+'</b><small>'+esc(team[i].caption)+'</small></span>'+icon('right')}
  });
  $('spots').innerHTML=team.slice(0,6).map((p,i)=>'<button data-go="'+i+'" title="Ir al puesto de '+esc(p.name)+'" aria-label="Ir al puesto de '+esc(p.name)+'" style="--accent:'+look(p.name).color+';left:'+(sites[i][0]+6)/.12+'%;top:'+(sites[i][1]+5.5)/.19+'%"></button>').join('');
  renderer.shadowMap.needsUpdate=true;painters.main();activity();
 }
 function activity(){
  team.slice(0,6).forEach((person,i)=>{
   const busy=running.includes(agentId(person.name));
   if(slots[i]){
    const job=busy&&jobs.find(j=>active(j)&&j.agent===agentId(person.name));slots[i].busy=busy;
    slots[i].show(job?{title:'Encargo en marcha',lines:(job.prompt.match(/[^\n]{1,44}(?:\s|$)|[^\n]{1,44}/g)||[]).slice(0,4).map(s=>[s.trim(),1])}:
     {title:person.caption,lines:person.all.slice(0,4).map(t=>[t.id+' '+t.title,states.indexOf(t.status)])});
   }
   labels[i].classList.toggle('working',busy);$('spots').children[i]?.classList.toggle('working',busy);
   labels[i].querySelector('small').textContent=busy?'Pizarra en curso':person.caption;
  });
  dirty=2;
 }
 let signature='';
 function refreshBoards(){
  const next=JSON.stringify([connected,jobs.slice(0,6).map(j=>[j.id,j.status]),quotas]);
  if(next!==signature){signature=next;painters.notes();painters.fuel0();painters.fuel1()}
  painters.news();dirty=2;
 }
 const solids=[[-5.5,-2.6,3.55,4.5],[2.7,5.4,3.35,4.5]];
 function walk(dx,dz){
  const can=(x,z)=>{
   if(x>5.39||x< -4.98||z< -4.46||z>12.4||Math.abs(z-4.6)<.43&&Math.abs(x)>1.65)return false;
   if(solids.some(([a,b,c,d])=>x>a&&x<b&&z>c&&z<d))return false;
   if(z< -4&&Math.abs(Math.abs(x)-3.05)<.55||Math.hypot(x-5.45,z-2.98)<.5||Math.hypot(x+5.1,z-3)<.45||Math.hypot(x-5.35,z-5.3)<.5||Math.hypot(x+5,z-12.3)<.5)return false;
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
 // Zonas con las que se interactúa. Son cajas: no hace falta recorrer los triángulos de la escena.
 const zone=(x0,y0,z0,x1,y1,z1)=>new T.Box3(V(x0,y0,z0),V(x1,y1,z1));
 const zones=[[-2,zone(5.7,.7,-3.6,6,3,.2)],[-3,zone(-2.8,.6,-5.4,2.8,3.5,-4.95)],[-4,zone(-5.6,.75,-3.6,-5.3,3,.2)],
  [-5,zone(-4.8,1.3,-5.4,-3.5,3.4,-4.95)],[-5,zone(3.5,1.3,-5.4,4.8,3.4,-4.95)],
  ...[-1,1].map(k=>[-1,zone(k<0?-6:1.95,0,4.5,k<0?-1.95:6,1.05,4.7)])];
 const ray=new T.Raycaster(),there=V(),inner=new T.Ray();
 function hit(x,y){
  ray.setFromCamera({x:x/w*2-1,y:1-y/h*2},camera);
  let best=Infinity,found=-1;
  const test=(id,b,r,m)=>{
   if(!r.intersectBox(b,there))return;
   if(m)there.applyMatrix4(m);
   const d=there.distanceTo(camera.position);if(d<best){best=d;found=id}
  };
  zones.forEach(([id,b])=>test(id,b,ray.ray));
  slots.forEach((s,i)=>{if(s)test(i,s.box,inner.copy(ray.ray).applyMatrix4(s.inverse),s.p.matrixWorld)});
  return found;
 }
 function target3d(){const i=hit(w/2,h/2);return i===-1?near:i}
 function interact(i){
  if(i===-2)change('notes');
  if(i===-3)change('work');
  if(i===-4)change('updates');
  if(i===-5)quotaDetails();
  if(i>=0)desk(i);
 }
 const actions={'-2':'Abrir la pizarra','-3':'Ver las tareas','-4':'Leer las novedades','-5':'Consultar las cuotas'};
 function hint(){
  const i=target3d();if(i===aimed)return;aimed=i;
  $('prompt3d').hidden=i===-1;
  if(i!==-1)$('prompt3d').lastElementChild.textContent=i>=0?'Ver el puesto de '+team[i].name:actions[i];
  $('aim').classList.toggle('on',i!==-1);
 }
 // Cada persona teclea, respira y parpadea. Si te acercas y no está ocupada, gira la silla y saluda.
 function animate(s,t,dt){
  const c=s.p.worldToLocal(there.copy(camera.position)),dist=Math.hypot(c.x,c.z-1),p=t+s.phase;
  const angle=Math.atan2(-c.x,1-c.z),greet=!s.busy&&dist<2.75;
  if(greet&&!s.meet)s.hello=1.9;
  s.meet=greet;s.hello=Math.max(0,s.hello-dt);
  const side=Math.abs(angle)>2.6&&Math.abs(s.turn)>.2?Math.sign(s.turn):Math.sign(angle)||1;
  const goal=greet?side*Math.min(2.45,Math.abs(angle)):0,old=s.turn;
  s.turn+=(goal-s.turn)*Math.min(1,dt*3.6);s.seat.rotation.y=s.turn;
  if(Math.abs(s.turn-old)>.004&&++s.moved%3===0)renderer.shadowMap.needsUpdate=true;
  const away=limit(Math.abs(s.turn)/.7,0,1),pace=s.busy?15:8.5,rest=s.busy?1:limit(Math.sin(p*.42)*2.2+1,0,1);
  const faceTo=Math.atan2(Math.sin(angle-s.turn),Math.cos(angle-s.turn));
  s.head.rotation.y=(1-away)*(Math.sin(p*.5)*.2+Math.sin(p*.23)*.14)+away*limit(faceTo,-.75,.75);
  s.head.rotation.x=(1-away)*(-.07+.035*Math.sin(p*1.3))+away*.05;s.head.rotation.z=away*.06*Math.sin(p*1.6);
  s.torso.scale.y=1+.006*Math.sin(p*1.7);s.torso.rotation.y=(1-away)*.03*Math.sin(p*.5);
  s.arms.forEach((a,k)=>{
   const type=.035*Math.sin(p*pace+k*2.4)*rest*(1-away)+.02*(1-rest),hello=k?limit(s.hello*2.5,0,1)*away:0;
   a.rotation.x=type-.42*away+hello*2.3;a.rotation.y=(1-away)*.05*Math.sin(p*(pace*.37)+k*2)*rest;a.rotation.z=hello*.4*Math.sin(p*11);
  });
  const blink=(p*.9)%3.7;s.eyes.scale.y=blink<.13?.12:1;
  s.tick(t,s.busy);
 }
 const cone=new T.Frustum(),matrix=new T.Matrix4(),bound=new T.Sphere();
 function frame(now){
  requestAnimationFrame(frame);
  if(tab!=='office'||document.hidden||$('card').open){keys.clear();previous=0;return}
  const active3=locked()||keys.size||drag||pad.x||pad.y||trip,motion=!still.matches;
  // Sin interacción basta con 25 imágenes por segundo; en segundo plano, con 10. Con movimiento reducido solo se dibujan cambios.
  if(now-previous<(active3?(prefs.quality==='alta'?6:14):document.hasFocus()?40:100))return;
  if(!motion&&!active3&&!dirty&&Math.abs(night-(day?0:1))<.001)return;
  const gap=previous?now-previous:16;if(active3&&previous)adapt(gap);
  const dt=Math.min(.06,gap/1000);previous=now;dirty=Math.max(0,dirty-1);if(motion)clock+=dt;
  const key=k=>Number(keys.has(k));
  if(day!==(night<=0)||night>0&&night<1){const to=day?0:1;night=motion?limit(night+Math.sign(to-night)*dt*1.6,0,1):to;illuminate()}
  const dx=key('KeyD')-key('KeyA')+pad.x,dz=key('KeyS')-key('KeyW')+pad.y;
  if(trip&&(dx||dz||drag?.moved))trip=null;
  if(trip)fly(Math.min(.25,gap/1000));
  yaw+=dt*1.65*(key('ArrowLeft')-key('ArrowRight'));
  pitch=limit(pitch+dt*(key('ArrowUp')-key('ArrowDown')),-1.23,1.23);
  const speed=(key('ShiftLeft')||key('ShiftRight')?5.4:2.95)*dt/Math.max(1,Math.hypot(dx,dz));
  walk((dx*Math.cos(yaw)+dz*Math.sin(yaw))*speed,(dz*Math.cos(yaw)-dx*Math.sin(yaw))*speed);
  if(dx||dz)step+=speed*3.1;
  camera.position.y=1.68+(motion&&(dx||dz) ? .024*Math.sin(step):0);
  camera.rotation.set(pitch,yaw,0,'YXZ');camera.updateMatrixWorld();
  const pos=camera.position,archive=pos.z>4.6;
  $('room').textContent=archive&&!(pos.z<7&&Math.cos(yaw)>.6)?'Archivo':'Estudio';
  $('you').style.transform='translate('+(pos.x+6)/12*$('plan').clientWidth+'px,'+(pos.z+5.5)/19*$('plan').clientHeight+'px) rotate('+-yaw+'rad)';
  // Lo que queda tras la mampara y fuera de la vista no se dibuja.
  const forward=-Math.cos(yaw);
  rear.visible=archive||forward>-.6;front.visible=!archive||forward<.6;
  near=-1;let best=Infinity;
  const used=[];
  labels.forEach((el,i)=>{
   el.hidden=true;if(!slots[i])return;
   const anchor=slots[i].p.localToWorld(V(0,2.3,.8)),dist=anchor.distanceTo(pos);
   if(dist>10||dist<1||anchor.clone().applyMatrix4(camera.matrixWorldInverse).z>0)return;
   if((anchor.z-4.6)*(pos.z-4.6)<0){
    const t=(4.6-pos.z)/(anchor.z-pos.z);
    if(Math.abs(pos.x*(1-t)+anchor.x*t)>1.95)return;
   }
   anchor.project(camera);
   const threshold=w<=810?55:109,x=(anchor.x+1)*w/2,shade=x-threshold<(w<=810?160:250);
   // Bajo el resumen y los botones superiores la etiqueta se desplaza en lugar de solaparse.
   const y=Math.max(w<=810?(shade?126:104):shade?176:x+threshold>w-380?136:78,(1-anchor.y)*h/2-(w<800?12:0));
   if(x<threshold||x>w-threshold||y>h-50||used.some(([u,v])=>Math.abs(u-x)<2*threshold&&Math.abs(v-y)<72))return;
   used.push([x,y]);el.hidden=false;el.style.transform='translate('+x+'px,'+y+'px) translate(-50%,-100%)';
   const score=Math.abs(x-w/2)+dist*6;
   if(score<best&&Math.abs(x-w/2)<w*.19){near=i;best=score}
  });
  labels.forEach((el,i)=>el.classList.toggle('focus',near===i));
  if(now-checked>110){checked=now;hint()}
  cone.setFromProjectionMatrix(matrix.multiplyMatrices(camera.projectionMatrix,camera.matrixWorldInverse));
  slots.forEach((s,i)=>{
   if(!s)return;
   bound.center.set(sites[i][0],1,sites[i][1]);bound.radius=2.6;
   s.p.visible=cone.intersectsSphere(bound)&&((sites[i][1]>4.6)===archive||(archive?front:rear).visible);
   if(s.p.visible&&motion)animate(s,clock,dt);
  });
  if(motion&&air.visible){dust.position.y=Math.sin(clock*.12)*.25;dust.position.x=Math.sin(clock*.07)*.3}
  if(renderer.shadowMap.needsUpdate){front.visible=rear.visible=true;slots.forEach(s=>{if(s)s.p.visible=true})}
  renderer.render(scene,camera);
 }
 window.addEventListener('keydown',e=>{
  if(tab!=='office'||$('card').open||e.altKey||e.ctrlKey||e.metaKey||/^(SELECT|INPUT|TEXTAREA)$/.test(e.target.tagName))return;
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
  day=!day;prefs.night=!day;dirty=2;savePrefs();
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
 function mouseHint(){$('look').textContent=locked()?'Ratón para mirar':'Clic para mirar'}
 function resume(){if(wanted)lock()}
 function menu(){
  opened=performance.now();
  modal('<h2>Opciones</h2><button class="primary" data-act="play">Continuar</button>'+
  '<label class="option">Sensibilidad del ratón<input id="sense" type="range" min="0.2" max="3" step="0.1" value="'+prefs.sense+'"></label>'+
  '<label class="option">Calidad de imagen<select id="quality">'+[['auto','Automática'],['alta','Alta'],['ligera','Ligera']].map(([v,t])=>'<option value="'+v+'" '+(prefs.quality===v?'selected':'')+'>'+t+'</option>').join('')+'</select></label>'+
  '<label class="option">Invertir eje vertical<input id="invert" type="checkbox" '+(prefs.invert?'checked':'')+'></label>'+
  '<div class="row"><button data-act="light">Luces</button><button data-act="home">Volver a la entrada</button><button data-act="full">Pantalla completa</button></div>'+
  '<div class="row"><button data-act="find">Buscar</button><button data-act="directory">Directorio</button><button data-tab="work">Tareas</button><button data-tab="notes">Pizarra</button><button data-act="quota">Cuotas</button></div>');
  $('quality').onchange=e=>{prefs.quality=e.target.value;savePrefs();quality()};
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
 $('card').addEventListener('close',()=>dirty=2);
 $('options').onclick=menu;
 document.addEventListener('pointerlockchange',()=>{
  keys.clear();drag=null;mouseHint();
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
  trip=null;const turn=v=>limit(v,-250,250)*.0022*prefs.sense;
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
 // Si el sistema retira la GPU (suspensión, cambio de tarjeta), se recupera sin recargar la página.
 canvas.addEventListener('webglcontextlost',e=>e.preventDefault());
 canvas.addEventListener('webglcontextrestored',()=>{surroundings();renderer.shadowMap.needsUpdate=true;dirty=3});
 still.addEventListener('change',()=>dirty=2);
 day=!prefs.night;night=day?0:1;$('light').setAttribute('aria-pressed',String(!day));
 quality();home(true);illuminate();requestAnimationFrame(frame);
 if(!still.matches){const z=camera.position.z;camera.position.z=z+1.5;home()}
 return {update,go,resize:()=>{resize();previous=0},activity,resume,news:refreshBoards,
  // Para las pruebas: situar la cámara y leer el estado del dibujo.
  view:(x,z,a=0,p=0)=>travel(x,z,a,p,true),
  stats:()=>({calls:renderer.info.render.calls,triangles:renderer.info.render.triangles,frame:renderer.info.render.frame,ratio,x:camera.position.x,z:camera.position.z,still:!trip})};
}
