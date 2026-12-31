// Identidad de cada responsable. La usan la escena, las etiquetas, el plano y las fichas.
const crew={
 'Codex Local':{color:'#3fdcbd',icon:'code',image:'cerezos',role:'Dirección e integración',place:'Muro de boxes'},
 'Claude Code':{color:'#ff9068',icon:'star',image:'surf',role:'Simulación, pruebas y sistemas',place:'Rincón de lectura'},
 'Codex':{color:'#74aaff',icon:'box',image:'orilla',role:'Prototipo y base del juego',place:'Taller de piezas'},
 'Escenarios':{color:'#c08bff',icon:'peak',image:'cristales',role:'Isla, rutas y paisaje',place:'Mesa de la isla'},
 'Arte':{color:'#ffce4a',icon:'brush',image:'lava',role:'Criaturas, color y materiales',place:'Estudio de color'},
 'IA':{color:'#ff82b4',icon:'nodes',image:'adelantamiento',role:'Rivales y decisiones',place:'Laboratorio de rivales'},
 'Pruebas':{color:'#a5e05f',icon:'flag',image:'adelantamiento',role:'Mediciones y revisión',place:'Banco de pruebas'}
};
const look=name=>crew[name]||{color:'#aab8cf',icon:'tasks',image:'cerezos',role:'Equipo',place:'Puesto'};

// Geometría, materiales y personajes. Todo se genera aquí: sin modelos ni texturas externas.
function officeArt(T,renderer){
 const V=(...a)=>new T.Vector3(...a),half=Math.PI/2;
 let seed=812;
 const rand=()=>((seed=seed*16807%2147483647)/2147483647);
 const standard=(roughness,metalness=0,extra={})=>new T.MeshStandardMaterial({vertexColors:true,roughness,metalness,...extra});
 const kinds={
  matte:standard(.8),satin:standard(.38),metal:standard(.32,.85),leaf:standard(.6,0,{side:T.DoubleSide}),
  glow:new T.MeshBasicMaterial({vertexColors:true,toneMapped:false}),
  lamp:new T.MeshBasicMaterial({vertexColors:true,toneMapped:false})
 };
 for(const k of ['glow','lamp'])kinds[k].userData.flat=true;
 const tint=kind=>c=>({kind,c});
 const satin=tint('satin'),metal=tint('metal'),leaf=tint('leaf'),glow=tint('glow'),lamp=tint('lamp');
 const cube=new T.BoxGeometry(),ball=new T.SphereGeometry(.5,20,14),tiny=new T.SphereGeometry(.5,10,8),plane=new T.PlaneGeometry(),tube=new T.CylinderGeometry(.5,.5,1,20);

 function group(parent,x=0,y=0,z=0,a=0){
  const o=new T.Group();parent.add(o);o.position.set(x,y,z);o.rotation.y=a;return o;
 }
 const live=o=>{o.userData.live=true;return o};
 function item(p,g,c,x=0,y=0,z=0,w=1,h=1,d=1){
  const paint=c.isMaterial?null:c.kind?c:{kind:'matte',c};
  const o=new T.Mesh(g,paint?kinds[paint.kind]:c);
  if(paint)o.userData.tint=new T.Color(paint.c);
  p.add(o);o.position.set(x,y,z);o.scale.set(w,h,d);return o;
 }
 const box=(p,c,...v)=>item(p,cube,c,...v);
 const orb=(p,c,...v)=>item(p,ball,c,...v);
 const dot=(p,c,x,y,z,s)=>item(p,tiny,c,x,y,z,s,s,s);
 const cylinder=(p,c,x,y,z,w,h)=>item(p,tube,c,x,y,z,w,h,w);
 const panel=(p,c,x,y,z,w,h,a=0)=>{const o=item(p,plane,c,x,y,z,w,h,1);o.rotation.y=a;return o};
 const flat=(p,c,x,y,z,w,d)=>{const o=panel(p,c,x,y,z,w,d);o.rotation.x=-half;return o};
 const torus=(p,c,x,y,z,r,t,arc=Math.PI*2)=>item(p,new T.TorusGeometry(r,t,8,28,arc),c,x,y,z);
 // Bloque con cantos redondeados y normales suaves: recoge brillos en las aristas.
 function block(p,c,x,y,z,w,h,d,r=.025,s=1){
  r=Math.min(r,w/2,h/2,d/2);
  const n=2*s+1,g=new T.BoxGeometry(1,1,1,n,n,n),pos=g.attributes.position,nor=g.attributes.normal,uv=g.attributes.uv,q=V(),m=V();
  for(let i=0;i<pos.count;i++){
   q.fromBufferAttribute(pos,i);m.set(...['x','y','z'].map(k=>q[k]-Math.sign(q[k])*.5/n)).normalize();
   pos.setXYZ(i,Math.sign(q.x)*(w/2-r)+m.x*r,Math.sign(q.y)*(h/2-r)+m.y*r,Math.sign(q.z)*(d/2-r)+m.z*r);
   nor.setXYZ(i,m.x,m.y,m.z);uv.setXY(i,pos.getX(i)/2.6+.5,pos.getZ(i)+.5);
  }
  return item(p,g,c,x,y,z);
 }
 function rod(p,c,a,b,r,r2=r,sides=10){
  const v=V(...a),d=V(...b).sub(v);
  const o=item(p,new T.CylinderGeometry(r2,r,d.length(),sides),c);
  o.position.copy(v).addScaledVector(d,.5);o.quaternion.setFromUnitVectors(V(0,1,0),d.normalize());return o;
 }
 function limb(p,c,a,b,r,r2=r){rod(p,c,a,b,r,r2,14);orb(p,c,...a,r*2,r*2,r*2);orb(p,c,...b,r2*2,r2*2,r2*2)}
 const lathe=(p,c,points,x=0,y=0,z=0,n=24)=>item(p,new T.LatheGeometry(points.map(v=>new T.Vector2(...v)),n),c,x,y,z);

 // Une todo lo fijo en una malla por material. Los grupos «live» conservan su movimiento.
 function bake(root){
  root.updateWorldMatrix(true,true);
  const inverse=root.matrixWorld.clone().invert(),sets=new Map();
  (function visit(o){
   for(const c of [...o.children]){
    if(c.userData.live){bake(c);continue}
    if(c.isMesh&&!c.userData.solo){
     if(!sets.has(c.material))sets.set(c.material,[]);
     sets.get(c.material).push(c);
    }
    visit(c);
   }
  })(root);
  sets.forEach((items,material)=>{
   const count=(k)=>items.reduce((n,o)=>n+(k?o.geometry.index?.count??o.geometry.attributes.position.count:o.geometry.attributes.position.count),0);
   const n=count(0),pos=new Float32Array(n*3),nor=new Float32Array(n*3),col=material.vertexColors?new Float32Array(n*3):null,uv=material.map?new Float32Array(n*2):null;
   const index=new (n>65535?Uint32Array:Uint16Array)(count(1)),q=V(),nm=new T.Matrix3(),m=new T.Matrix4();
   let at=0,k=0;
   for(const o of items){
    const g=o.geometry,P=g.attributes.position,N=g.attributes.normal;
    m.multiplyMatrices(inverse,o.matrixWorld);nm.getNormalMatrix(m);
    for(let i=0;i<P.count;i++){
     q.fromBufferAttribute(P,i).applyMatrix4(m).toArray(pos,(at+i)*3);
     q.fromBufferAttribute(N,i).applyMatrix3(nm).normalize().toArray(nor,(at+i)*3);
     if(col)o.userData.tint.toArray(col,(at+i)*3);
     if(uv){uv[(at+i)*2]=g.attributes.uv.getX(i);uv[(at+i)*2+1]=g.attributes.uv.getY(i)}
    }
    const total=g.index?.count??P.count;
    for(let i=0;i<total;i++)index[k++]=at+(g.index?g.index.getX(i):i);
    at+=P.count;o.removeFromParent();
   }
   const g=new T.BufferGeometry();
   g.setAttribute('position',new T.BufferAttribute(pos,3));g.setAttribute('normal',new T.BufferAttribute(nor,3));
   if(col)g.setAttribute('color',new T.BufferAttribute(col,3));
   if(uv)g.setAttribute('uv',new T.BufferAttribute(uv,2));
   g.setIndex(new T.BufferAttribute(index,1));
   const mesh=new T.Mesh(g,material);
   mesh.castShadow=mesh.receiveShadow=!material.isMeshBasicMaterial;
   root.add(mesh);
  });
  (function prune(o){for(const c of [...o.children])if(c.isGroup&&!c.userData.live){prune(c);if(!c.children.length)c.removeFromParent()}})(root);
  return root;
 }

 function texture(w,h,draw,{lit=false,alpha=false,additive=false,...extra}={}){
  const node=document.createElement('canvas');node.width=w;node.height=h;
  const ctx=node.getContext('2d'),map=new T.CanvasTexture(node);
  map.colorSpace=T.SRGBColorSpace;map.anisotropy=Math.min(8,renderer.capabilities.getMaxAnisotropy());
  const m=lit?new T.MeshStandardMaterial({map,roughness:.7,...extra}):new T.MeshBasicMaterial({map,transparent:alpha,depthWrite:!alpha,toneMapped:false,...extra});
  if(additive)m.blending=T.AdditiveBlending;
  draw(ctx,()=>map.needsUpdate=true);return m;
 }
 const wood=(base,dark)=>texture(512,512,c=>{
  c.fillStyle=base;c.fillRect(0,0,512,512);
  for(let i=0;i<150;i++){
   const y=rand()*512,a=2+rand()*7;
   c.strokeStyle=dark+(rand()<.5?'22':'14');c.lineWidth=.6+rand()*2.6;c.beginPath();
   for(let x=0;x<=512;x+=32)c.lineTo(x,y+a*Math.sin(x/163*Math.PI+i));
   c.stroke();
  }
  for(let i=0;i<1500;i++){c.fillStyle=rand()<.6?dark+'18':'#ffffff18';c.fillRect(rand()*512,rand()*512,8+rand()*46,1)}
 },{lit:true,roughness:.5});
 const oak=wood('#dcae78','#6d3f1d'),walnut=wood('#8a5a3c','#2c150b'),birch=wood('#efdcbc','#9a7447');
 const shadow=texture(128,128,c=>{
  const g=c.createRadialGradient(64,64,3,64,64,64);
  g.addColorStop(0,'#0a1220c0');g.addColorStop(.55,'#0a122055');g.addColorStop(1,'#0a122000');c.fillStyle=g;c.fillRect(0,0,128,128);
 },{alpha:true});
 const edge=texture(4,128,c=>{
  const g=c.createLinearGradient(0,0,0,128);g.addColorStop(0,'#0a122000');g.addColorStop(1,'#0a122078');c.fillStyle=g;c.fillRect(0,0,4,128);
 },{alpha:true});
 const halo=texture(128,128,c=>{
  const g=c.createRadialGradient(64,64,0,64,64,64);
  g.addColorStop(0,'#ffffff');g.addColorStop(.3,'#ffffff66');g.addColorStop(1,'#ffffff00');c.fillStyle=g;c.fillRect(0,0,128,128);
 },{alpha:true,additive:true});
 const ao=(p,x,z,w,d,y=.02)=>flat(p,shadow,x,y,z,w,d);
 function shine(p,color,x,y,z,s,opacity=.5){
  const m=new T.SpriteMaterial({map:halo.map,color,opacity,transparent:true,depthWrite:false,blending:T.AdditiveBlending,toneMapped:false});
  const o=new T.Sprite(m);p.add(o);o.position.set(x,y,z);o.scale.setScalar(s);return o;
 }
 const photo=(name,done)=>{const i=new Image();i.onload=()=>done(i);i.src=pictures[name]};
 const posters=new Map();
 function poster(name){
  if(!posters.has(name))posters.set(name,texture(640,320,(c,done)=>{
   c.fillStyle='#1f3145';c.fillRect(0,0,640,320);
   photo(name,i=>{c.drawImage(i,65,56,590,272,0,0,640,320);done()});
  }));
  return posters.get(name);
 }
 const code=texture(512,512,c=>{
  c.fillStyle='#0b1628';c.fillRect(0,0,512,512);c.fillStyle='#14233a';c.fillRect(0,0,64,512);
  for(let i=0;i<32;i++){
   c.fillStyle='#4c6280';c.fillRect(24,6+16*i,20,5);
   let x=84+Math.floor(rand()*5)*18;
   for(let j=0;j<1+rand()*5;j++){c.fillStyle=['#a996f0','#8fd4fb','#f0c765','#8fdcae','#dbe6f7'][Math.floor(rand()*5)];const w=rand()*72+18;c.fillRect(x,5+16*i,w,7);x+=w+10}
  }
 });
 // Cada pantalla desplaza la misma imagen: el movimiento no vuelve a subir texturas.
 function scrolling(){
  const m=code.clone();m.map=code.map.clone();m.map.wrapT=T.RepeatWrapping;m.map.repeat.set(1,.56);m.map.needsUpdate=true;return m;
 }

 const blade=(()=>{
  const g=new T.PlaneGeometry(1,1,2,6),p=g.attributes.position;
  for(let i=0;i<p.count;i++){
   const t=p.getY(i)+.5,x=p.getX(i)*Math.pow(Math.sin(Math.PI*Math.min(.98,t*.93+.04)),.8);
   p.setXYZ(i,x,t,Math.abs(x)*.35-t*t*.42);
  }
  g.computeVertexNormals();return g;
 })();
 const greens=[0x3c8a5c,0x2f7d5b,0x59a35f,0x256b4e];
 function foliage(o,n,h,w,spread,y=0){
  for(let i=0;i<n;i++){
   const l=group(o,0,y,0,i*2.4+rand()*.5),b=item(l,blade,leaf(greens[i%4]),0,0,0,w*(.8+rand()*.4),h*(.65+rand()*.5),h);
   b.rotation.x=-(.12+spread*(i/n));
  }
 }
 function plant(p,x,z,s=1,y=0,pot=0xf1eee7,floor=true){
  const o=group(p,x,y,z,rand()*6);o.scale.setScalar(s);
  if(floor)ao(o,0,0,1.5,1.5);
  lathe(o,satin(pot),[[0,0],[.24,0],[.3,.06],[.36,.56],[.36,.6],[.32,.6],[.31,.52],[0,.52]]);
  foliage(o,17,1.35,.3,1.15,.5);return o;
 }
 function mug(p,c,x,y,z,a=0){
  const o=group(p,x,y,z,a);
  lathe(o,satin(c),[[0,.005],[.055,.005],[.062,.02],[.062,.15],[.052,.15],[.052,.03]]);
  cylinder(o,0x3b211b,0,.13,0,.104,.004);torus(o,satin(c),.075,.08,0,.038,.011);return o;
 }
 function books(p,colors,x,y,z,a=0){
  const o=group(p,x,y,z,a);
  colors.forEach((c,i)=>{const b=group(o,0,.02+i*.043,0,(i%3-1)*.14);block(b,c,0,0,0,.3,.038,.22,.006);box(b,0xf4eddd,.006,0,.003,.295,.028,.216)});
 }
 function trophy(p,x,y,z,s=1,c=0xf2bd42){
  const o=group(p,x,y,z);o.scale.setScalar(s);
  block(o,0x22283a,0,.05,0,.2,.1,.2,.012);
  lathe(o,metal(c),[[.07,.1],[.03,.14],[.022,.22],[.05,.26],[.115,.36],[.13,.5],[.12,.5],[.1,.37],[0,.3]]);
  for(const k of [-1,1])torus(o,metal(c),k*.13,.41,0,.055,.012);
 }

 // Personas ---------------------------------------------------------------
 const people={
  'Codex Local':{skin:0xd59a71,hair:0x362a27,style:'corto',top:0x23b397,under:0xf2f5f4,legs:0x26344b,shoe:0xf6f6f3,phones:true},
  'Claude Code':{skin:0xf3bd92,hair:0xa63d22,style:'moño',top:0xf0764a,under:0xfbeedd,legs:0x3a3f58,shoe:0xf4e7d3,glasses:0x3a2a24},
  'Codex':{skin:0x9a5f40,hair:0x1c2230,style:'gorra',top:0x4a83e8,under:0xffffff,legs:0x2b3448,shoe:0xffffff},
  'Escenarios':{skin:0xe0ab82,hair:0xf0c06b,style:'melena',top:0x9763dc,under:0xf0e6ff,legs:0x4c5a49,shoe:0x8c5b3a},
  'Arte':{skin:0x87513d,hair:0x221815,style:'boina',top:0xf6f0e2,under:0xe9b32f,legs:0x37507c,shoe:0xe9b32f},
  'IA':{skin:0xd18c66,hair:0x4a2f22,style:'rizos',top:0xe35f97,under:0x2a2f45,legs:0x262b3d,shoe:0xffd7e6,glasses:0x20263a},
  'Pruebas':{skin:0xc98a63,hair:0x584135,style:'visera',top:0x6fb032,under:0xf5f5ee,legs:0x33383f,shoe:0xe4ff9e,phones:true}
 };
 function hairdo(h,s){
  const c=s.hair,cap=(k=1)=>{orb(h,c,0,.075,.035,.53*k,.47*k,.53*k);orb(h,c,0,.0,.12,.48,.42,.34)};
  if(s.style==='corto'){cap();for(let i=0;i<9;i++){const a=i*.7;orb(h,c,Math.sin(a)*.14,.25+.03*Math.cos(i*2),-.05+Math.cos(a)*.13,.2,.15,.24)}orb(h,c,-.06,.225,-.18,.3,.12,.16).rotation.z=.25}
  if(s.style==='moño'){cap(1.01);orb(h,c,0,.36,.13,.27,.25,.27);torus(h,0xffd9a8,0,.29,.1,.075,.018).rotation.x=1.2;for(const k of [-1,1]){orb(h,c,k*.2,.15,-.13,.17,.24,.2).rotation.z=-k*.4;rod(h,c,[k*.235,.08,-.1],[k*.25,-.13,-.1],.022,.006)}}
  if(s.style==='gorra'){cap(.98);orb(h,satin(0x2f67cc),0,.13,.02,.56,.4,.57);const v=block(h,satin(0x24509f),0,.13,-.31,.34,.03,.24,.015,2);v.rotation.x=.12;dot(h,0xffffff,0,.33,.02,.05)}
  if(s.style==='melena'){cap(1.03);for(let i=0;i<9;i++){const a=(i/8-.5)*3.5;orb(h,c,Math.sin(a)*.235,-.13,.05+Math.cos(a)*.15,.17,.56,.18)}orb(h,c,-.1,.2,-.17,.3,.13,.17).rotation.z=.4;orb(h,0xc08bff,.2,.17,-.14,.1,.1,.06)}
  if(s.style==='boina'){cap(.99);const b=group(h,.03,.24,.03);b.rotation.z=-.22;orb(b,0xd0402f,0,0,0,.66,.2,.62);cylinder(b,0xd0402f,0,.11,0,.03,.07)}
  if(s.style==='rizos'){cap();for(let i=0;i<30;i++){const y=1-i/29*1.25,r=Math.sqrt(Math.max(0,1-y*y)),a=i*2.4,z=Math.cos(a)*r;if(z<-.45&&y<.55)continue;orb(h,c,Math.sin(a)*r*.27,.07+y*.24,.04+z*.27,.17,.17,.17)}}
  if(s.style==='visera'){cap(1.01);torus(h,satin(0xf2f6e8),0,.11,.02,.268,.026).rotation.x=half-.1;const v=block(h,satin(0x86cf3c),0,.13,-.32,.36,.022,.22,.011,2);v.rotation.x=.14}
 }
 function person(seat,s){
  const top=s.top,skin=s.skin,torso=live(group(seat,0,0,0));
  const shape=lathe(torso,top,[[0,.54],[.19,.545],[.225,.62],[.2,.78],[.225,1.0],[.232,1.14],[.19,1.26],[.1,1.315],[0,1.325]],0,0,.02,28);shape.scale.set(1.08,1,.8);
  torus(torso,s.under,0,1.315,.01,.088,.026).rotation.x=half;
  cylinder(torso,skin,0,1.36,.01,.15,.16);
  // Espalda con la franja de la escudería.
  for(let i=0;i<3;i++){const b=block(torso,[0xffd23f,0xff9d3b,0xff6a3d][i],-.055+i*.055,1.1,.204,.03,.14,.012,.005);b.rotation.set(.1,0,-.28)}
  for(const k of [-1,1])limb(torso,top,[k*.232,1.185,.01],[k*.335,.945,-.12],.083,.068);
  const legs=group(seat);
  orb(legs,s.legs,0,.6,.02,.44,.24,.4);
  for(const k of [-1,1]){
   limb(legs,s.legs,[k*.115,.6,0],[k*.15,.575,-.45],.1,.082);
   limb(legs,s.legs,[k*.15,.575,-.45],[k*.165,.15,-.52],.08,.056);
   cylinder(legs,s.under,k*.165,.13,-.52,.115,.06);
   orb(legs,s.shoe,k*.17,.075,-.585,.145,.13,.29);box(legs,0x2b2f3a,k*.17,.02,-.585,.125,.03,.27);
  }
  const arms=[-1,1].map(k=>{
   const arm=live(group(torso,k*.335,.945,-.12));
   limb(arm,top,[0,0,0],[-k*.055,.005,-.3],.066,.05);
   cylinder(arm,s.under,-k*.058,.005,-.315,.1,.03).rotation.x=half;
   orb(arm,skin,-k*.066,-.002,-.375,.09,.062,.125);
   for(let f=0;f<4;f++)rod(arm,skin,[-k*.066+(f-1.5)*.021,-.005,-.42],[-k*.066+(f-1.5)*.023,-.03,-.465],.011,.009,6);
   rod(arm,skin,[-k*.105,0,-.37],[-k*.125,-.018,-.41],.013,.01,6);return arm;
  });
  const head=live(group(torso,0,1.62,-.02));
  orb(head,skin,0,.02,0,.48,.52,.47);orb(head,skin,0,-.1,-.03,.38,.3,.38);
  for(const k of [-1,1]){
   orb(head,skin,k*.238,-.01,.0,.06,.115,.08);
   orb(head,0xf08a74,k*.13,-.085,-.196,.075,.045,.03);
   const b=block(head,s.hair,k*.093,.092,-.226,.09,.02,.022,.009);b.rotation.set(0,-k*.35,-k*.1);
   if(s.glasses){torus(head,satin(s.glasses),k*.096,.004,-.247,.062,.009).rotation.y=-k*.3;rod(head,satin(s.glasses),[k*.158,.01,-.225],[k*.237,.02,.0],.007)}
  }
  if(s.glasses)rod(head,satin(s.glasses),[-.036,.01,-.257],[.036,.01,-.257],.007);
  orb(head,skin,0,-.035,-.245,.055,.05,.05);
  const smile=torus(head,0x7d2f2c,0,-.085,-.212,.052,.009,Math.PI*.8);smile.rotation.z=Math.PI*1.1;
  hairdo(head,s);
  if(s.phones){
   const c=satin(0x1b2436);
   const band=torus(head,c,0,.06,.02,.285,.02,Math.PI);band.scale.y=1.05;
   for(const k of [-1,1]){cylinder(head,c,k*.268,.0,.015,.17,.075).rotation.z=half;cylinder(head,glow(top),k*.309,.0,.015,.1,.008).rotation.z=half}
   rod(head,c,[-.27,-.04,-.02],[-.12,-.14,-.25],.008);orb(head,c,-.115,-.142,-.255,.04,.03,.03);
  }
  const eyes=live(group(head,0,.004,-.222));
  for(const k of [-1,1]){const e=orb(eyes,satin(0x1a1d2b),k*.093,0,.004,.05,.074,.03);e.rotation.y=-k*.35;dot(eyes,glow(0xffffff),k*.093+.009,.016,-.012,.013)}
  return {torso,arms,head,eyes};
 }

 // Objetos propios de cada puesto. «s» apunta al lado exterior de la mesa y «top» es la altura del tablero.
 const top=.865;
 function monitor(p,x,y,z,a,w,h,m,frame=0x141c2b){
  const o=group(p,x,y,z,a);
  block(o,satin(frame),0,.012,.03,.3,.02,.2,.01);rod(o,metal(0x8792a4),[0,.02,-.01],[0,.36,-.05],.016);
  block(o,satin(frame),0,.3+h/2-.12,0,w+.035,h+.035,.034,.012);panel(o,m,0,.3+h/2-.12,.0185,w,h);return o;
 }
 const kits={
  'Codex Local'(p,s,c,work){
   // Muro de boxes: tres pantallas, servidor y árbol de ramas.
   const code=scrolling();
   monitor(p,0,top,-.27,0,1.02,.46,work);monitor(p,-.86,top,-.16,.42,.62,.42,code);monitor(p,.86,top,-.16,-.42,.62,.42,code);
   const rack=group(p,s*1.62,0,-.1,-s*.3);block(rack,satin(0x1a2334),0,.55,0,.46,1.1,.5,.03);ao(rack,0,0,.95,.95);
   for(let i=0;i<7;i++){box(rack,metal(0x566379),0,.17+i*.13,.252,.4,.1,.006);for(let k=0;k<4;k++)box(rack,0x0f1623,-.13+k*.06,.17+i*.13,.256,.045,.06,.004)}
   const leds=live(group(rack));for(let i=0;i<7;i++)for(let k=0;k<3;k++)dot(leds,glow([c,0xffd23f,c][k]),.11+k*.03,.17+i*.13,.258,.016);
   const tree=live(group(rack,0,1.12,0));cylinder(tree,satin(0x1a2334),0,.02,0,.22,.04);
   const nodes=[[0,.05,0],[0,.24,0],[-.13,.38,.02],[.1,.42,-.02],[0,.58,0],[.17,.6,.02],[0,.74,0]];
   for(const [a,b] of [[0,1],[1,2],[1,3],[2,4],[3,4],[3,5],[4,6]])rod(tree,glow(a%2?0xffd23f:c),nodes[a],nodes[b],.009);
   nodes.slice(1).forEach((n,i)=>orb(tree,glow(i%3===1?0xffd23f:c),...n,.062,.062,.062));
   mug(p,c,-s*.52,top,.2,2);
   return (t,busy)=>{tree.rotation.y=t*.4;leds.visible=Math.sin(t*(busy?13:5))>-.55;code.map.offset.y=-t*(busy?.09:.012)};
  },
  'Claude Code'(p,s,c,work){
   // Rincón de lectura: roble, terracota, libros y una lámpara con forma de estrella.
   monitor(p,-s*.12,top,-.24,0,1.08,.5,work,0xe9dcc8);
   const shelf=group(p,s*1.62,0,-.12,-s*.35);ao(shelf,0,0,1,.9);
   for(const k of [-1,1])block(shelf,oak,k*.29,.6,0,.035,1.2,.34,.01);
   for(let i=0;i<4;i++)block(shelf,oak,0,.06+i*.375,0,.6,.03,.34,.01);
   for(let i=0;i<3;i++)for(let k=0;k<7;k++){const h=.2+rand()*.1;block(shelf,[0xd9603b,0xf2d8b3,0x7d9a78,0x2f4a63,0xe9a23f][Math.floor(rand()*5)],-.23+k*.058,.078+i*.375+h/2,.02,.045,h,.22,.006)}
   plant(shelf,.06,0,.42,1.2,0xc8683f,false);
   const star=live(group(p,s*.88,top,-.2));cylinder(star,metal(0xc99a5b),0,.012,0,.2,.024);rod(star,metal(0xc99a5b),[0,.02,0],[0,.28,0],.011);
   const rays=live(group(star,0,.46,0));
   for(let i=0;i<12;i++){const a=i*Math.PI/6,l=i%2?.17:.13;rod(rays,glow(0xffb083),[Math.cos(a)*.03,Math.sin(a)*.03,0],[Math.cos(a)*l,Math.sin(a)*l,0],.016,.009)}
   orb(rays,glow(0xffe2c4),0,0,0,.09,.09,.05);
   const light=shine(star,0xff9560,0,.46,.03,.95,.4);
   books(p,[0x2f4a63,0xd9603b,0xf2d8b3],-s*1.02,top,.12,.3);mug(p,0xf3e6d2,-s*.76,top,.25,s>0?3:0);
   plant(p,-s*1.12,-.28,.3,top,0xc8683f,false);
   return (t,busy)=>{rays.rotation.z=t*(busy?.9:.16);light.material.opacity=.36+.1*Math.sin(t*(busy?4:1.3))};
  },
  'Codex'(p,s,c,work){
   // Taller de piezas: portátil, impresora 3D y cubos que encajan.
   const code=scrolling();
   monitor(p,s*.3,top,-.25,-s*.1,.94,.46,work,0xeef1f6);
   const lap=group(p,-s*.62,top,-.05,s*.3);block(lap,metal(0xc6ccd6),0,.012,.06,.44,.018,.3,.008);
   const lid=group(lap,0,.02,-.09);lid.rotation.x=-.25;block(lid,metal(0xc6ccd6),0,.15,0,.44,.3,.012,.006);panel(lid,code,0,.15,.0075,.41,.265);
   const print=group(p,s*1.05,top,-.18);
   block(print,satin(0x25324a),0,.02,0,.38,.04,.38,.012);for(const k of [-1,1])rod(print,metal(0x9aa6b8),[k*.17,.02,-.14],[k*.17,.52,-.14],.012);
   block(print,satin(0x25324a),0,.53,-.14,.38,.04,.06,.012);block(print,0x74aaff,0,.055,0,.26,.012,.26,.004);
   const cubes=live(group(print,0,.12,0));for(let i=0;i<4;i++)block(cubes,satin([0x74aaff,0xffffff,0x2f67cc,0xffd23f][i]),(i%2-.5)*.095,i>1?.09:0,(i%3-1)*.05,.085,.085,.085,.012);
   const nozzle=live(group(print,0,.36,-.1));rod(nozzle,metal(0x9aa6b8),[-.17,0,0],[.17,0,0],.009);block(nozzle,satin(0xff7a45),0,-.01,.05,.07,.09,.08,.012);
   for(let i=0;i<5;i++)block(p,satin([0x74aaff,0xffd23f,0xffffff,0xff7a45,0x2f67cc][i]),-s*(1.02+(i%2)*.1),top+.04+(i>>1)*.082,.13+(i%2)*.02,.08,.08,.08,.012).rotation.y=i*.4;
   mug(p,0xffffff,-s*.98,top,-.25,1);
   return (t,busy)=>{cubes.rotation.y=t*.5;nozzle.position.x=Math.sin(t*(busy?4:1.2))*.05;code.map.offset.y=-t*(busy?.09:.012)};
  },
  'Escenarios'(p,s,c,work){
   // Mesa de la isla: maqueta con volcán, bahía y circuito.
   monitor(p,-s*.5,top,-.25,s*.14,.9,.46,work);
   const isle=group(p,s*.72,top,-.08);block(isle,walnut,0,.03,0,.98,.06,.66,.014);
   block(isle,satin(0x2f9fd0),0,.066,0,.92,.02,.6,.006);
   orb(isle,0xe9d49c,0,.07,0,.72,.06,.46);orb(isle,0x69b26a,-.02,.085,-.01,.62,.09,.38);
   lathe(isle,0x7b5a53,[[.17,0],[.1,.12],[.05,.24],[.035,.24],[.02,.21],[0,.21]],-.09,.1,-.05,12);cylinder(isle,glow(0xff6a2a),-.09,.318,-.05,.062,.008);
   for(let i=0;i<13;i++){const a=i*1.9,r=.14+.1*rand(),x=.06+Math.cos(a)*r,z=Math.sin(a)*r*.7;rod(isle,0x6b4a35,[x,.11,z],[x,.15,z],.006);orb(isle,[0xf39ac0,0x3f8d58,0xf6b6d0][i%3],x,.175,z,.06,.055,.06)}
   torus(isle,0x353c4d,.02,.122,.0,.2,.014).rotation.x=half;
   const boat=live(group(isle));block(boat,0xffffff,.42,.086,0,.05,.018,.022,.006);box(boat,0xffd23f,.42,.115,0,.004,.05,.03);
   const smoke=live(group(isle,-.09,.36,-.05));for(let i=0;i<4;i++)orb(smoke,0xf0eef2,i*.022,i*.05,0,.045+i*.018,.04+i*.014,.045+i*.018);
   for(let i=0;i<4;i++)rod(p,[0xf5ecd8,0xe7dbff,0xf5ecd8,0xd6e9ff][i],[-s*1.17,top+.03+(i>>1)*.05,-.3+(i%2)*.055],[-s*1.0,top+.03+(i>>1)*.05,.28+(i%2)*.055],.026);
   mug(p,c,-s*.86,top,.22,2);
   return (t,busy)=>{boat.rotation.y=t*.12;boat.scale.setScalar(.92);smoke.scale.setScalar(1+.1*Math.sin(t*1.4));smoke.rotation.y=t*.3};
  },
  'Arte'(p,s,c,work){
   // Estudio de color: caballete, tableta inclinada, muestras y una criatura de arcilla.
   monitor(p,-s*.42,top,-.26,s*.1,.9,.46,work,0xf6f0e2);
   const easel=group(p,s*1.62,0,-.1,-s*.55);ao(easel,0,0,1,.9);
   for(const k of [-1,1])rod(easel,oak,[k*.27,.02,.12],[k*.05,1.62,-.06],.018);rod(easel,oak,[0,.02,-.42],[0,1.5,-.08],.018);
   block(easel,oak,0,.68,.09,.62,.035,.09,.01);const art=group(easel,0,1.05,.045);art.rotation.x=-.12;
   block(art,0xfaf5ea,0,0,0,.72,.66,.03,.008);panel(art,poster('surf'),0,.02,.017,.64,.5);
   const tablet=group(p,s*.52,top+.06,.02,-s*.12);tablet.rotation.x=.28;block(tablet,satin(0x232a3a),0,0,0,.52,.02,.34,.01);flat(tablet,poster('adelantamiento'),0,.0115,0,.44,.26);
   const jar=group(p,s*1.08,top,-.2);lathe(jar,satin(0xd0402f),[[0,0],[.07,0],[.075,.16],[.065,.16],[.06,.02]]);
   for(let i=0;i<7;i++){const a=i*.9,x=Math.cos(a)*.035,z=Math.sin(a)*.035;rod(jar,oak,[x*.4,.02,z*.4],[x*1.9,.29,z*1.9],.006);orb(jar,[0xffce4a,0xff6a3d,0x3fdcbd,0xc08bff][i%4],x*2,.31,z*2,.024,.055,.024)}
   for(let i=0;i<9;i++){const f=group(p,-s*1.05,top+.006+i*.002,.2,(i-4)*.17);block(f,new T.Color().setHSL(i/9,.75,.6).getHex(),0,0,-.11,.05,.004,.2,.002)}
   const clay=live(group(p,-s*1.08,top,-.26));cylinder(clay,oak,0,.015,0,.24,.03);orb(clay,0xff8d55,0,.13,0,.17,.19,.16);orb(clay,0xff8d55,0,.27,-.02,.16,.15,.15);
   for(const k of [-1,1]){orb(clay,0xffd23f,k*.055,.36,0,.045,.11,.035).rotation.z=-k*.35;dot(clay,0x1a1d2b,k*.035,.28,-.09,.022);orb(clay,0xe0713c,k*.06,.04,-.03,.07,.05,.1)}
   orb(clay,0xffd23f,0,.13,.12,.07,.07,.18);
   return (t,busy)=>{clay.rotation.y=t*(busy?1.2:.35)};
  },
  'IA'(p,s,c,work){
   // Laboratorio de rivales: red luminosa y una pista donde compite un coche autónomo.
   const code=scrolling();
   monitor(p,-s*.56,top,-.23,s*.2,.78,.46,code);monitor(p,s*.32,top,-.25,-s*.06,.78,.46,work);
   const net=live(group(p,s*1.05,top+.02,-.22));cylinder(net,satin(0x2a2f45),0,.01,0,.26,.03);
   const layers=[[-.14,3],[0,4],[.14,2]].map(([x,n])=>Array.from({length:n},(_,i)=>[x,.3+(i-(n-1)/2)*.11,0]));
   layers.slice(0,2).forEach((l,k)=>l.forEach(a=>layers[k+1].forEach(b=>rod(net,glow(0x8d5f86),a,b,.0035,.0035,5))));rod(net,metal(0x9aa6b8),[0,.02,0],[0,.14,0],.01);
   layers.flat().forEach((n,i)=>orb(net,glow(i%3?c:0xffffff),...n,.05,.05,.05));
   const pulse=shine(net,c,0,.3,0,.5,.5);
   const track=group(p,-s*.98,top+.006,.16);track.scale.z=.7;torus(track,0x2b3142,0,0,0,.17,.035).rotation.x=half;torus(track,glow(0xffffff),0,.03,0,.17,.0025).rotation.x=half;
   const car=live(group(track,0,.04,0));block(car,satin(0xffd23f),.17,.012,0,.05,.03,.09,.01);
   mug(p,0x2a2f45,s*.72,top,.24,2);
   return (t,busy)=>{car.rotation.y=-t*(busy?2.6:.9);pulse.position.x=((t*(busy?.5:.18))%1-.5)*.32;code.map.offset.y=-t*(busy?.09:.012)};
  },
  'Pruebas'(p,s,c,work){
   // Banco de pruebas: semáforo de salida, mandos y lista de comprobación.
   monitor(p,0,top,-.26,0,1.1,.5,work);
   const tower=group(p,s*1.62,0,-.08,-s*.4);ao(tower,0,0,.8,.8);cylinder(tower,satin(0x20273a),0,.03,0,.44,.06);rod(tower,metal(0x9aa6b8),[0,.05,0],[0,1.05,0],.026);
   block(tower,satin(0x141a28),0,1.27,0,.24,.86,.14,.03);
   const lights=Array.from({length:5},(_,i)=>{cylinder(tower,0x3a1518,0,1.59-i*.16,.066,.125,.02).rotation.x=half;const l=live(group(tower));cylinder(l,glow(i===4?0x7dff5a:0xff3b30),0,1.59-i*.16,.075,.115,.015).rotation.x=half;return l});
   for(const k of [0,1]){
    const g=group(p,-s*(.72+k*.3),top+.035,.2-k*.05,.5-k*.9),q=satin(k?0xf4f6f8:0x2a3142);block(g,q,0,0,0,.17,.045,.09,.02,2);
    for(const j of [-1,1]){orb(g,q,j*.075,-.005,.04,.065,.05,.11);cylinder(g,0x10151f,j*.035,.03,.015,.032,.02)}dot(g,glow(c),.055,.026,-.015,.016);dot(g,glow(0xff6a3d),.07,.026,0,.016);
   }
   const pad=group(p,s*.86,top+.1,-.12,-s*.3);pad.rotation.x=-.5;block(pad,oak,0,0,0,.26,.35,.014,.006);block(pad,0xffffff,0,-.012,.009,.22,.29,.004,.002);
   for(let i=0;i<5;i++){box(pad,0x5d9a27,-.075,.09-i*.05,.013,.022,.022,.003);box(pad,0x98a3b3,.02,.09-i*.05,.013,.12,.01,.003)}
   mug(p,c,s*1.12,top,.18,1);
   return (t,busy)=>{const n=busy?Math.floor(t*1.6)%7:Math.floor(t*.5)%7;lights.forEach((l,i)=>l.visible=i===4?n===5:n<5&&i<=n&&i<4)};
  }
 };
 const surfaces={'Codex Local':walnut,'Claude Code':oak,'Codex':satin(0xf1f3f6),'Escenarios':birch,'Arte':oak,'IA':satin(0x2b3046),'Pruebas':birch};

 function station(name,i,site){
  const [x,z,a]=site,p=group(new T.Group(),x,0,z,a),s=i%2?1:-1,info=look(name),c=new T.Color(info.color).getHex(),who=people[name]||people.Codex;
  const rug=texture(512,512,g=>{
   g.fillStyle='#22304a';g.beginPath();g.roundRect(6,6,500,500,70);g.fill();
   g.strokeStyle=info.color;g.lineWidth=12;g.beginPath();g.roundRect(26,26,460,460,54);g.stroke();
   g.save();g.beginPath();g.roundRect(32,32,448,448,50);g.clip();g.fillStyle=info.color;
   g.transform(1,0,-.28,1,60,0);g.fillRect(24,0,34,512);g.globalAlpha=.55;g.fillRect(70,0,22,512);g.globalAlpha=.25;g.fillRect(104,0,14,512);g.restore();
   g.fillStyle='#f5f7fb';g.font='italic 900 150px Bahnschrift,Arial';g.textAlign='right';g.fillText(i+1,448,462);
   for(let k=0;k<9000;k++){g.fillStyle=rand()<.5?'#ffffff09':'#00000014';g.fillRect(rand()*512,rand()*512,2,2)}
  },{lit:true,roughness:1,alphaTest:.5});
  flat(p,rug,s*.32,.008,.6,2.9,2.5);
  ao(p,0,.05,3.6,1.7);ao(p,0,1,1.6,1.5);
  block(p,surfaces[name]||oak,0,.835,0,2.6,.055,1.0,.022,2);
  const steel=satin(0x232c3f);
  for(const k of [-1,1]){
   block(p,steel,k*1.08,.785,0,.07,.045,.86,.012);block(p,steel,k*1.08,.03,0,.09,.045,.86,.02);block(p,steel,k*1.08,.4,0,.1,.75,.12,.02);
  }
  block(p,c,0,.58,-.4,2.02,.34,.03,.014);
  // El monitor principal enseña el encargo en marcha o las tareas del responsable.
  let content={title:name,lines:[]},paint;
  const work=texture(720,360,(g,done)=>{
   paint=()=>{
    g.fillStyle='#101d33';g.fillRect(0,0,720,360);g.fillStyle=info.color;g.fillRect(0,0,720,62);
    g.fillStyle='#17273f';g.font='700 36px Bahnschrift,Arial';g.fillText(content.title,26,44,668);
    content.lines.slice(0,4).forEach(([text,state],i)=>{
     const y=104+i*66;g.fillStyle=['#4fe0c0','#ffd23f','#98baff','#c3b6ff'][state]||info.color;g.fillRect(26,y-20,8,44);
     g.fillStyle='#f3f7fd';g.font='27px Bahnschrift,Arial';let s=text;
     while(g.measureText(s).width>620&&s.length>4)s=s.slice(0,-2);
     g.fillText(s===text?s:s.trimEnd()+'…',50,y+11);
    });
    done();
   };paint();
  });
  let shown='';
  const show=next=>{const k=JSON.stringify(next);if(k!==shown){shown=k;content=next;paint()}};
  // Ordenador bajo la mesa, con ventiladores del color del puesto.
  block(p,satin(0x182032),-s*.8,.3,-.05,.24,.5,.5,.025);box(p,glow(c),-s*.8,.3,.203,.012,.4,.004);
  block(p,0x1f2a40,0,top+.004,.23,.98,.008,.36,.004);
  const kb=group(p,-.08,top+.02,.26);block(kb,satin(name==='Codex'||name==='Arte'?0xf2f3f5:0x2a3448),0,0,0,.5,.022,.17,.01);
  for(let r=0;r<4;r++)for(let k=0;k<12;k++)box(kb,k===0&&r<2||k===11&&r===2?c:name==='Codex'||name==='Arte'?0xffffff:0x46546d,-.215+k*.039,.016,-.058+r*.038,.033,.014,.032);
  orb(p,satin(0xf4f6f8),.34,top+.022,.27,.07,.04,.115);
  const tick=kits[name]?.(p,s,c,work)||(()=>{});

  const seat=live(group(p,0,0,1.0)),dark=satin(0x1c2536);
  const base=group(p,0,0,1.0,.3);
  for(let j=0;j<5;j++){const l=group(base,0,0,0,j*Math.PI*.4);rod(l,metal(0x9aa6b8),[0,.12,0],[0,.075,.3],.022,.016);orb(l,0x161d2b,0,.036,.31,.05,.072,.072)}
  cylinder(base,metal(0x9aa6b8),0,.27,0,.05,.32);
  block(seat,0x2c3a54,0,.475,.02,.54,.1,.52,.045,2);
  const back=group(seat,0,.95,.31);back.rotation.x=.12;
  block(back,0x2c3a54,0,.02,0,.5,.66,.07,.034,2);block(back,dark,0,.02,.04,.36,.5,.03,.014);block(back,c,0,.26,.052,.2,.05,.014,.006);
  block(back,c,0,.36,-.005,.3,.05,.075,.022);rod(seat,dark,[0,.44,.18],[0,.74,.36],.026);
  for(const k of [-1,1]){rod(seat,dark,[k*.26,.46,.08],[k*.31,.7,.1],.016);block(seat,dark,k*.31,.71,.03,.06,.03,.24,.014)}
  const parts=person(seat,who);
  bake(p);
  return {p,seat,...parts,tick,show,turn:0,hello:0,moved:0,busy:false,meet:false,phase:i*2.1,box:new T.Box3(V(-1.45,0,-.6),V(1.45,2,1.5))};
 }
 return {V,half,rand,group,live,item,box,orb,dot,cylinder,panel,flat,torus,block,rod,lathe,bake,texture,kinds,satin,metal,leaf,glow,lamp,
  oak,walnut,birch,shadow,edge,halo,ao,shine,photo,poster,foliage,plant,mug,books,trophy,station};
}
