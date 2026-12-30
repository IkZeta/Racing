// Dibuja en la CPU el volcado de dump.gd. Sirve para revisar forma, escala y
// composición sin abrir ventanas. No reproduce los shaders ni las hojas del juego.
// Uso: node tests/world/preview.js build/isla.bin build/ [vista ...]
const fs = require('fs'), zlib = require('zlib'), path = require('path');
const [file, out, ...only] = process.argv.slice(2);
const buf = fs.readFileSync(file);
const views = JSON.parse(fs.readFileSync(file.replace('.bin', '.json')));
const W = 1120, H = 630;
const look = (o, t, fov) => {
  const n = v => { const l = Math.hypot(...v); return v.map(k => k / l); };
  const cross = (a, b) => [a[1]*b[2]-a[2]*b[1], a[2]*b[0]-a[0]*b[2], a[0]*b[1]-a[1]*b[0]];
  const z = n(o.map((v, i) => v - t[i])), x = n(cross([0, 1, 0], z));
  return { o, x, y: cross(z, x), z, fov };
};
views.cabo = look([-420, 300, -820], [0, 0, -1240], 55);
views.isla_sur = look([-120, 330, 420], [10, 0, -380], 58);
views.isla_oeste = look([-820, 300, -300], [0, 0, -480], 50);
views.isla_este = look([800, 260, -40], [80, 10, -420], 50);

const groups = [];
for (let p = 0; p < buf.length;) {
  const tris = buf.readUInt32LE(p), count = buf.readUInt32LE(p + 4), near = buf.readFloatLE(p + 8), far = buf.readFloatLE(p + 12);
  p += 16;
  const take = n => { const a = new Float32Array(buf.buffer.slice(buf.byteOffset + p, buf.byteOffset + p + n * 4)); p += n * 4; return a; };
  groups.push({ tris, count, near, far, data: take(tris * 13), at: take(count * 12) });
}
const hash = (x, y) => { const s = Math.sin(x * 127.1 + y * 311.7) * 43758.5453; return s - Math.floor(s); };
const noise = (x, y) => {
  const i = Math.floor(x), j = Math.floor(y), u = x - i, v = y - j;
  return (hash(i, j)*(1-u) + hash(i+1, j)*u)*(1-v) + (hash(i, j+1)*(1-u) + hash(i+1, j+1)*u)*v;
};
const step = (a, b, x) => { const t = Math.min(1, Math.max(0, (x - a) / (b - a))); return t*t*(3-2*t); };
const mix = (a, b, t) => [a[0]+(b[0]-a[0])*t, a[1]+(b[1]-a[1])*t, a[2]+(b[2]-a[2])*t];

function shade(kind, c, n, w) {
  const rock = kind % 1 > 0.2; kind = Math.floor(kind);
  const lit = 0.62 + 0.5 * Math.max(0, n[0]*-0.38 + n[1]*0.75 + n[2]*0.54);
  if (kind === 1) return mix(mix([.45,.95,.85], [.06,.5,.85], step(.03,.7,c[0])), [1,1,1], c[0] < .05 ? .8 : 0.25*noise(w[0]*.2, w[2]*.5)**4);
  if (kind === 2) return mix([.05,.55,.82], [.6,.95,1], noise(w[0]*.3, w[2]*.3)**3);
  if (kind === 3) return mix([.95,.25,.05], [1,.85,.3], noise(w[0]*.2, w[2]*.2)**2);
  if (kind === 5) return mix([.5,.85,.95], [1,1,1], noise((w[0]+w[2])*1.2, w[1]*.25));
  if (kind === 6) c = [.27,.32,.40];
  if (kind === 7) c = [.80,.64,.40];
  if (kind === 9) c = [.62,.58,.66];
  if (kind === 4) {
    const slope = 1 - n[1], g = noise(w[0]*.05, w[2]*.05)*.5 + noise(w[0]*.4, w[2]*.4)*.25 + .5;
    const snow = c[2] > .85, sand = c[0]-c[2] > .2 && c[1]-c[0] < .06;
    let r = c[0]-c[1] > .06 ? [.27,.17,.17] : [.50,.48,.47];
    r = mix(r, [.36,.50,.24], (n[1] > .6 && w[1] < 50 && c[0]-c[1] < .05) ? .45 : 0);
    const cliff = rock ? 1 : step(.13,.30,slope)*(sand ? .3 : 1);
    c = snow ? c : mix(c.map(v => v*g), r.map(v => v*(.7+.5*noise((w[0]+w[2])*.15, w[1]*.5))), cliff);
  }
  return c.map(v => v * lit);
}

function render(name, cam) {
  const color = new Float32Array(W*H*3), depth = new Float32Array(W*H).fill(1e9);
  let drawn = 0, calls = 0;
  const f = H / 2 / Math.tan(cam.fov * Math.PI / 360), NEAR = 0.15;
  for (const g of groups) { let seen = false; for (let k = 0; k < g.count; k++) {
    const m = g.at.subarray(k*12, k*12+12);
    if (g.near || g.far) {
      const d = Math.hypot(m[3]-cam.o[0], m[7]-cam.o[1], m[11]-cam.o[2]);
      if (d < g.near || (g.far && d >= g.far)) continue;
    }
    for (let t = 0; t < g.tris; t++) {
      const d = g.data, b = t*13, w = [], v = [];
      for (let j = 0; j < 3; j++) {
        const x = d[b+j*3], y = d[b+j*3+1], z = d[b+j*3+2];
        const q = [m[0]*x+m[1]*y+m[2]*z+m[3], m[4]*x+m[5]*y+m[6]*z+m[7], m[8]*x+m[9]*y+m[10]*z+m[11]];
        const r = [q[0]-cam.o[0], q[1]-cam.o[1], q[2]-cam.o[2]];
        w.push(q);
        v.push([r[0]*cam.x[0]+r[1]*cam.x[1]+r[2]*cam.x[2], r[0]*cam.y[0]+r[1]*cam.y[1]+r[2]*cam.y[2], -(r[0]*cam.z[0]+r[1]*cam.z[1]+r[2]*cam.z[2])]);
      }
      if (v.every(q => q[2] < NEAR)) continue;
      const e = w[1].map((q, i) => q-w[0][i]), h = w[2].map((q, i) => q-w[0][i]);
      let n = [h[1]*e[2]-h[2]*e[1], h[2]*e[0]-h[0]*e[2], h[0]*e[1]-h[1]*e[0]];
      const l = Math.hypot(...n) || 1; n = n.map(q => q/l);
      if (n[1] < 0 && d[b+12] >= 1) n = n.map(q => -q);
      if (v.some(q => q[2] >= NEAR && Math.abs(q[0]*f/q[2]) < W/2 && Math.abs(q[1]*f/q[2]) < H/2)) { drawn++; seen = true; }
      let c = null, poly = [];
      for (let j = 0; j < 3; j++) {
        const p = v[j], q = v[(j+1)%3];
        if (p[2] >= NEAR) poly.push(p);
        if ((p[2] < NEAR) !== (q[2] < NEAR)) { const s = (NEAR-p[2])/(q[2]-p[2]); poly.push([p[0]+(q[0]-p[0])*s, p[1]+(q[1]-p[1])*s, NEAR]); }
      }
      const s = poly.map(p => [W/2 + p[0]*f/p[2], H/2 - p[1]*f/p[2], 1/p[2]]);
      for (let j = 1; j + 1 < s.length; j++) {
        const [A, B, C] = [s[0], s[j], s[j+1]];
        const area = (B[0]-A[0])*(C[1]-A[1]) - (B[1]-A[1])*(C[0]-A[0]);
        if (Math.abs(area) < 1e-6) continue;
        const x0 = Math.max(0, Math.ceil(Math.min(A[0],B[0],C[0])-.5)), x1 = Math.min(W-1, Math.floor(Math.max(A[0],B[0],C[0])-.5));
        const y0 = Math.max(0, Math.ceil(Math.min(A[1],B[1],C[1])-.5)), y1 = Math.min(H-1, Math.floor(Math.max(A[1],B[1],C[1])-.5));
        for (let y = y0; y <= y1; y++) for (let x = x0; x <= x1; x++) {
          const px = x+.5, py = y+.5;
          const u = ((px-A[0])*(C[1]-A[1])-(py-A[1])*(C[0]-A[0]))/area, z = ((B[0]-A[0])*(py-A[1])-(B[1]-A[1])*(px-A[0]))/area;
          if (u < 0 || z < 0 || u+z > 1) continue;
          const far = 1/(A[2]+u*(B[2]-A[2])+z*(C[2]-A[2])), i = y*W+x;
          if (far >= depth[i]) continue;
          depth[i] = far;
          const X = (px-W/2)/f*far, Y = (H/2-py)/f*far;
          const at = [0,1,2].map(a => cam.o[a] + cam.x[a]*X + cam.y[a]*Y - cam.z[a]*far);
          c = shade(d[b+12], [d[b+9], d[b+10], d[b+11]], n, at);
          c = mix(c, [.66,.87,1], 1-Math.exp(-far*.00125));
          color[i*3] = c[0]; color[i*3+1] = c[1]; color[i*3+2] = c[2];
        }
      }
    }
  }
  if (seen) calls++; }
  // Marca de color a la altura del corredor.
  if (cam.hero) {
    const r = cam.hero.map((v, i) => v + (i === 1 ? .8 : 0) - cam.o[i]);
    const z = -(r[0]*cam.z[0]+r[1]*cam.z[1]+r[2]*cam.z[2]);
    const cx = W/2 + (r[0]*cam.x[0]+r[1]*cam.x[1]+r[2]*cam.x[2])*f/z, cy = H/2 - (r[0]*cam.y[0]+r[1]*cam.y[1]+r[2]*cam.y[2])*f/z;
    for (let y = 0; y < H; y++) for (let x = 0; x < W; x++) if (Math.hypot(x-cx, y-cy) < .7*f/z) { depth[y*W+x] = 1; color.set([1,.45,.2], (y*W+x)*3); }
  }
  const raw = Buffer.alloc((W*3+1)*H);
  for (let y = 0; y < H; y++) for (let x = 0; x < W; x++) {
    const i = y*W+x, sky = mix([.75,.93,1], [.1,.45,.9], Math.min(1, Math.max(0, (H*.6-y)/H*1.3)));
    for (let k = 0; k < 3; k++) raw[y*(W*3+1)+1+x*3+k] = 255*Math.min(1, Math.max(0, depth[i] > 1e8 ? sky[k] : color[i*3+k]));
  }
  const crc = b => { let c = ~0; for (const v of b) { c ^= v; for (let k = 0; k < 8; k++) c = c >>> 1 ^ (c & 1 ? 0xedb88320 : 0); } return ~c >>> 0; };
  const chunk = (t, d) => { const b = Buffer.concat([Buffer.from(t), d]), o = Buffer.alloc(b.length+8); o.writeUInt32BE(d.length); b.copy(o, 4); o.writeUInt32BE(crc(b), b.length+4); return o; };
  const head = Buffer.alloc(13); head.writeUInt32BE(W); head.writeUInt32BE(H, 4); head[8] = 8; head[9] = 2;
  fs.writeFileSync(path.join(out, `vista_${name}.png`), Buffer.concat([Buffer.from([137,80,78,71,13,10,26,10]), chunk('IHDR', head), chunk('IDAT', zlib.deflateSync(raw)), chunk('IEND', Buffer.alloc(0))]));
  console.log(name, `${drawn} triángulos y ${calls} grupos a la vista, sin contar las hojas`);
}
for (const [name, cam] of Object.entries(views)) if (!only.length || only.includes(name)) render(name, cam);
