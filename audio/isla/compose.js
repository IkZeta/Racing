// Compone la música y los efectos de la isla. Todo es original y se sintetiza aquí,
// sin muestras. Uso: node audio/isla/compose.js audio/isla
const fs = require('fs'), path = require('path');
const out = process.argv[2] || '.', RATE = 22050, TAU = Math.PI * 2;
let seed = 7;
const rnd = () => { seed = (seed * 16807) % 2147483647; return seed / 1073741824 - 1; };
const hz = m => 440 * 2 ** ((m - 69) / 12);

function save(name, wave, peak) {
  let top = 0;
  for (const v of wave) top = Math.max(top, Math.abs(v));
  const b = Buffer.alloc(44 + wave.length * 2);
  b.write('RIFF', 0); b.writeUInt32LE(36 + wave.length * 2, 4); b.write('WAVEfmt ', 8);
  b.writeUInt32LE(16, 16); b.writeUInt16LE(1, 20); b.writeUInt16LE(1, 22); b.writeUInt32LE(RATE, 24);
  b.writeUInt32LE(RATE * 2, 28); b.writeUInt16LE(2, 32); b.writeUInt16LE(16, 34); b.write('data', 36); b.writeUInt32LE(wave.length * 2, 40);
  wave.forEach((v, i) => b.writeInt16LE(Math.round(32767 * Math.max(-1, Math.min(1, v * peak / (top || 1)))), 44 + i * 2));
  fs.writeFileSync(path.join(out, name + '.wav'), b);
}

// --- Música: 24 compases a 150 pulsos. Lo que sobra del final cae al principio,
// así el bucle no corta colas ni ecos.
const BEAT = 0.4, BARS = 24, LEN = Math.round(BARS * 4 * BEAT * RATE);
const stem = () => new Float32Array(LEN);
function voice(buf, beat, beats, f, o) {
  const n = Math.round((beats * BEAT + (o.tail || 0.08)) * RATE), at = Math.round(beat * BEAT * RATE);
  const hold = beats * BEAT, tail = o.tail || 0.08, decay = o.decay || 0, spread = o.detune || [0];
  const ph = spread.map(() => (rnd() + 1) / 2);
  let low = 0, low2 = 0;
  for (let i = 0; i < n; i++) {
    const t = i / RATE;
    const env = Math.min(1, t / (o.attack || 0.004)) * (t < hold ? Math.exp(-t * decay) : Math.exp(-hold * decay) * Math.max(0, 1 - (t - hold) / tail));
    const vib = 1 + (o.vibrato || 0) * Math.sin(TAU * 5.6 * t) * Math.min(1, t * 3);
    let v = 0;
    for (let k = 0; k < spread.length; k++) {
      ph[k] = (ph[k] + f * vib * (1 + spread[k]) / RATE) % 1;
      const p = ph[k];
      if (o.shape === 'square') v += p < (o.width || 0.5) ? 1 : -1;
      else if (o.shape === 'tri') v += 4 * Math.abs(p - 0.5) - 1;
      else v += 2 * p - 1;
    }
    const cut = (o.cut || 4000) + (o.sweep || 0) * Math.exp(-t * (o.fall || 8));
    const mix = 1 - Math.exp(-TAU * Math.min(cut, RATE * 0.45) / RATE);
    low += (v - low) * mix; low2 += (low - low2) * mix;
    buf[(at + i) % LEN] += low2 * env * (o.gain || 0.2) / spread.length;
  }
}
function noise(buf, beat, secs, o) {
  const n = Math.round(secs * RATE), at = Math.round(beat * BEAT * RATE);
  let a = 0, b = 0;
  const hi = 1 - Math.exp(-TAU * o.high / RATE), lo = 1 - Math.exp(-TAU * o.low / RATE);
  for (let i = 0; i < n; i++) {
    a += (rnd() - a) * hi; b += (a - b) * lo;
    buf[(at + i) % LEN] += (a - b) * o.gain * Math.exp(-i / RATE * o.decay);
  }
}
function kick(buf, beat, gain) {
  const at = Math.round(beat * BEAT * RATE);
  let p = 0;
  for (let i = 0; i < RATE * 0.22; i++) {
    const t = i / RATE;
    p += (46 + 130 * Math.exp(-t * 34)) / RATE;
    buf[(at + i) % LEN] += Math.sin(TAU * p) * Math.exp(-t * 15) * gain;
  }
}
function snare(buf, beat, gain) {
  noise(buf, beat, 0.2, { low: 900, high: 9000, decay: 20, gain: gain * 1.5 });
  voice(buf, beat, 0.12, 190, { shape: 'tri', decay: 22, gain: gain * 0.6 });
}
function echo(buf, beats, gain) {
  const d = Math.round(beats * BEAT * RATE), dry = Float32Array.from(buf);
  for (let k = 1; k < 5; k++) for (let i = 0; i < LEN; i++) buf[(i + d * k) % LEN] += dry[i] * gain ** k;
}

// Tres partes de ocho compases: salida, ascenso y estribillo.
const G = [43, [59, 62, 67]], A = [45, [57, 61, 64]], Fs = [42, [57, 61, 66]], Bm = [47, [59, 62, 66]], D = [38, [57, 62, 66]];
const Em = [40, [59, 64, 67]], Bb = [46, [58, 62, 65]], C = [48, [60, 64, 67]], As = [45, [57, 62, 64]];
const CHORDS = [G, A, Fs, Bm, G, A, D, D, Em, Fs, G, A, Em, Fs, As, A, G, A, Fs, Bm, Bb, C, D, D];
// Melodía: [pulso del compás, duración, nota MIDI].
const TUNE = [
  [[0, 1, 74], [1, .5, 76], [1.5, 1, 78], [2.5, .5, 76], [3, 1, 74]], [[0, 1.5, 73], [1.5, 1, 76], [2.5, 1.5, 69]],
  [[0, 1, 73], [1, .5, 74], [1.5, 1, 76], [2.5, .5, 73], [3, 1, 69]], [[0, 2.5, 71], [3, .5, 73], [3.5, .5, 74]],
  [[0, 1, 74], [1, .5, 76], [1.5, 1, 78], [2.5, .5, 79], [3, 1, 81]], [[0, 1.5, 79], [1.5, 1, 78], [2.5, 1.5, 76]],
  [[0, 3, 78], [3, 1, 76]], [[0, 2, 74]],
  [[0, .5, 71], [.5, .5, 74], [1, .5, 76], [2, .5, 71], [2.5, .5, 74], [3, .5, 76]], [[0, .5, 73], [.5, .5, 76], [1, .5, 78], [2, .5, 73], [2.5, .5, 76], [3, .5, 78]],
  [[0, .5, 74], [.5, .5, 78], [1, .5, 79], [2, 1, 81], [3, 1, 79]], [[0, 2, 76], [2, 2, 73]],
  [[0, .5, 71], [.5, .5, 74], [1, .5, 76], [2, .5, 78], [2.5, .5, 76], [3, .5, 74]], [[0, .5, 73], [.5, .5, 76], [1, .5, 78], [2, .5, 81], [2.5, .5, 78], [3, .5, 76]],
  [[0, 2, 76], [2, 2, 79]], [[0, 1, 81], [1, 1, 83], [2, 2, 85]],
  [[0, 1.5, 86], [1.5, .5, 85], [2, 1, 83], [3, 1, 81]], [[0, 1.5, 81], [1.5, .5, 79], [2, 1, 78], [3, 1, 76]],
  [[0, 1.5, 78], [1.5, .5, 76], [2, 1, 73], [3, 1, 76]], [[0, 2, 74], [2, .5, 78], [2.5, .5, 81], [3, 1, 83]],
  [[0, 1.5, 82], [1.5, 1.5, 77], [3, 1, 82]], [[0, 1.5, 84], [1.5, 1.5, 79], [3, 1, 84]],
  [[0, 3, 86], [3, .5, 81], [3.5, .5, 83]], [[0, 2, 86], [3, .5, 73], [3.5, .5, 74]],
];
function music() {
  const base = stem(), beat = stem(), lead = stem(), spark = stem();
  CHORDS.forEach(([root, notes], bar) => {
    const at = bar * 4, part = Math.floor(bar / 8);
    for (const m of notes) voice(base, at, 4, hz(m), { detune: [-0.004, 0.003, 0.0065], cut: 900 + part * 350, attack: 0.05, tail: 0.3, gain: 0.17 });
    // Bajo en corcheas con saltos de octava.
    for (let k = 0; k < 8; k++) {
      const up = [0, 0, 12, 0, 0, 12, 0, 12][k];
      voice(base, at + k / 2, 0.42, hz(root - 12 + up + (root < 41 ? 12 : 0)), { detune: [0, 0.004], cut: 260, sweep: 1500, fall: 14, decay: 3, gain: 0.52 });
    }
    // Arpegio de campanas.
    for (let k = 0; k < 16; k++) {
      const m = notes[[0, 1, 2, 1][k % 4]] + (k % 8 > 3 ? 24 : 12);
      if (part || k % 2 === 0) voice(spark, at + k / 4, 0.22, hz(m), { shape: 'tri', decay: 9, cut: 5200, gain: 0.13, tail: 0.12 });
    }
    for (let k = 0; k < 4; k++) {
      kick(beat, at + k, k % 2 ? 0.75 : 0.95);
      if (k % 2) snare(beat, at + k, 0.55);
      noise(beat, at + k + 0.5, 0.09, { low: 6500, high: 10500, decay: 34, gain: 0.75 });
      for (const q of [0, 0.25, 0.75]) noise(beat, at + k + q, 0.03, { low: 7500, high: 10800, decay: 90, gain: q ? 0.28 : 0.42 });
      // Acordes a contratiempo en el estribillo.
      if (part === 2) for (const m of notes) voice(beat, at + k + 0.5, 0.2, hz(m + 12), { detune: [-0.005, 0.005], cut: 900, sweep: 3200, fall: 12, decay: 6, gain: 0.1 });
    }
    if (bar % 8 === 0) noise(beat, at, 1.4, { low: 3500, high: 10500, decay: 3, gain: 0.6 });
    if (bar % 8 === 7) for (const q of [2, 2.5, 3, 3.25, 3.5, 3.75]) snare(beat, at + q, 0.32 + q * 0.06);
    if (bar === 11) kick(beat, at + 3.5, 0.7);
    for (const [q, long, m] of TUNE[bar]) {
      voice(lead, at + q, long * 0.92, hz(m), { shape: 'square', width: 0.34, detune: [-0.0025, 0.0025], cut: 2300, sweep: 2200, fall: 6, vibrato: 0.006, attack: 0.008, tail: 0.1, gain: 0.3 });
      if (part === 2) voice(lead, at + q, long * 0.92, hz(m - 12), { detune: [-0.004, 0.004], cut: 1800, attack: 0.012, tail: 0.1, gain: 0.17 });
    }
  });
  echo(spark, 0.75, 0.42);
  echo(lead, 0.75, 0.3);
  for (let i = 0; i < LEN; i++) {
    base[i] = Math.tanh(base[i] + 0.8 * spark[i]);
    beat[i] = Math.tanh(beat[i] * 1.1);
  }
  save('musica_base', base, 0.62);
  save('musica_ritmo', beat, 0.8);
  save('musica_melodia', lead, 0.5);
}

// --- Efectos ------------------------------------------------------------------
function fx(secs, fn) {
  const n = Math.round(secs * RATE), w = new Float32Array(n);
  for (let i = 0; i < n; i++) w[i] = fn(i / RATE, i / n) * Math.min(1, i / 30) * Math.min(1, (n - i) / 160);
  return w;
}
// Oscilador y ruido filtrado con parámetros fijos o variables en el tiempo.
function tone(f, shape) {
  let p = 0;
  return t => {
    p = (p + (typeof f === 'function' ? f(t) : f) / RATE) % 1;
    return shape === 'saw' ? 2 * p - 1 : shape === 'tri' ? 4 * Math.abs(p - 0.5) - 1 : Math.sin(TAU * p);
  };
}
function air(low, high) {
  let a = 0, b = 0;
  const at = (v, t) => 1 - Math.exp(-TAU * Math.max(20, typeof v === 'function' ? v(t) : v) / RATE);
  return t => { a += (rnd() - a) * at(high, t); b += (a - b) * at(low, t); return (a - b) * 2; };
}
function bells(notes, gap, decay, secs) {
  const v = notes.map(m => [tone(hz(m), 'tri'), tone(hz(m) * 2.76)]);
  return fx(secs, t => v.reduce((s, [a, b], k) => {
    const u = t - k * gap;
    return u < 0 ? s : s + (a(t) + 0.35 * b(t) * Math.exp(-u * 18)) * Math.exp(-u * decay);
  }, 0));
}
function effects() {
  save('orbe', bells([86, 93], 0.055, 13, 0.36), 0.15);
  let a = air(t => 250 + 1600 * Math.min(1, t * 5), t => 900 + 7000 * Math.min(1, t * 5));
  let s = tone(t => 70 + 210 * Math.exp(-t * 9)), r = tone(t => 180 + 900 * t, 'saw');
  save('impulso', fx(0.6, (t, u) => a(t) * 1.3 * (1 - u) ** 1.6 + s(t) * Math.exp(-t * 9) + 0.12 * r(t) * (1 - u) ** 2), 0.19);
  a = air(500, t => 1200 + 6500 * Math.min(1, t / 0.62));
  s = tone(t => 40 + 120 * Math.exp(-Math.max(0, t - 0.62) * 12));
  const rise = [62, 66, 69, 74, 78, 81].map(m => tone(t => hz(m) * (t < 0.62 ? 0.5 + 0.5 * (t / 0.62) ** 2 : 1), 'saw'));
  save('evolucion', fx(1.7, t => {
    const late = Math.max(0, t - 0.62), swell = t < 0.62 ? (t / 0.62) ** 2 : Math.exp(-late * 2.6);
    return 0.2 * swell * rise.reduce((sum, f) => sum + f(t), 0) + a(t) * 0.5 * swell + (t > 0.62 ? 1.5 * s(t) * Math.exp(-late * 7) : 0);
  }), 0.22);
  a = air(120, 2600); s = tone(t => 45 + 130 * Math.exp(-t * 26));
  save('golpe', fx(0.38, t => a(t) * 1.4 * Math.exp(-t * 20) + 1.3 * s(t) * Math.exp(-t * 11)), 0.2);
  a = air(180, 1700); s = tone(t => 50 + 70 * Math.exp(-t * 30));
  save('caida', fx(0.24, t => a(t) * Math.exp(-t * 24) + s(t) * Math.exp(-t * 17)), 0.13);
  a = air(700, 4200); s = tone(t => 240 + 900 * t, 'tri');
  save('salto', fx(0.2, (t, u) => (0.7 * s(t) + 0.8 * a(t)) * (1 - u) ** 2), 0.1);
  a = air(t => 500 + 900 * Math.sin(t * 20) ** 2, t => 1800 + 4500 * Math.sin(t * 20) ** 2);
  save('pirueta', fx(0.42, (t, u) => a(t) * Math.sin(Math.PI * u) * (0.4 + 0.6 * Math.sin(t * 20) ** 2)), 0.13);
  save('clavada', bells([74, 81, 86], 0.045, 9, 0.5), 0.15);
  a = air(600, 6500); s = tone(t => 320 + 1500 * t, 'saw');
  save('turbo1', fx(0.36, (t, u) => (a(t) + 0.35 * s(t)) * (1 - u) ** 1.8), 0.15);
  a = air(500, 8000); s = tone(t => 400 + 2400 * t, 'saw'); r = tone(t => 60 + 110 * Math.exp(-t * 14));
  save('turbo2', fx(0.55, (t, u) => (a(t) + 0.4 * s(t)) * (1 - u) ** 1.6 + r(t) * Math.exp(-t * 9)), 0.19);
  a = air(t => 300 + 1800 * t, t => 900 + 6000 * t);
  save('rebufo', fx(0.5, (t, u) => a(t) * Math.sin(Math.PI * u) ** 1.5), 0.12);
  save('puesto', bells([79, 83, 86], 0.06, 10, 0.4), 0.11);
  save('sector', bells([74, 78, 81, 86], 0.07, 7, 0.75), 0.13);
  save('cuenta', bells([69], 0, 12, 0.3), 0.16);
  save('ya', bells([81, 85, 88], 0, 4.5, 0.8), 0.19);
  save('meta', bells([74, 78, 81, 86, 90, 93, 98], 0.095, 3.2, 1.9), 0.21);
  a = air(900, 7000); s = tone(t => 1500 * Math.exp(-t * 9) + 130, 'saw');
  save('ataque', fx(0.32, (t, u) => (0.6 * s(t) + a(t)) * (1 - u) ** 2), 0.16);
  const metal = [620, 1370, 2110].map(f => tone(f));
  save('bloqueo', fx(0.4, t => metal.reduce((sum, f, k) => sum + f(t) * Math.exp(-t * (9 + k * 7)), 0)), 0.16);
  a = air(t => 2600 - 5000 * t, t => 7000 - 14000 * t);
  save('esquiva', fx(0.26, (t, u) => a(t) * Math.sin(Math.PI * u)), 0.13);
  s = tone(t => t % 0.12 < 0.06 ? 1046 : 784, 'tri');
  save('aviso', fx(0.24, t => s(t)), 0.14);
  // Roce del derrape: el sobrante se funde con el principio para cerrar el bucle.
  const n = RATE, over = 1200, w = new Float32Array(n + over);
  a = air(700, 3600);
  for (let i = -3000; i < n + over; i++) { const v = a(0) * (0.8 + 0.2 * Math.sin(TAU * 23 * i / n)); if (i >= 0) w[i] = v; }
  for (let i = 0; i < over; i++) w[i] = w[i] * Math.sqrt(i / over) + w[n + i] * Math.sqrt(1 - i / over);
  save('derrape', w.slice(0, n), 0.1);
}
music();
effects();
