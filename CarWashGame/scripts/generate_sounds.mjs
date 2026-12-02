// 効果音をオフラインで合成して WAV に書き出す（外部素材なし・ライセンスフリー）
// 使い方: node scripts/generate_sounds.mjs
import fs from "node:fs";
import path from "node:path";
import { fileURLToPath } from "node:url";

const OUT = path.join(path.dirname(fileURLToPath(import.meta.url)), "../CarWashGame/Resources/Sounds");
fs.mkdirSync(OUT, { recursive: true });
const SR = 44100;
const TAU = Math.PI * 2;

let seed = 20240611;
const rnd = () => {
  seed |= 0; seed = (seed + 0x6d2b79f5) | 0;
  let t = Math.imul(seed ^ (seed >>> 15), 1 | seed);
  t = (t + Math.imul(t ^ (t >>> 7), 61 | t)) ^ t;
  return ((t ^ (t >>> 14)) >>> 0) / 4294967296;
};
const range = (a, b) => a + (b - a) * rnd();
const buf = (sec) => new Float64Array(Math.round(sec * SR));
const white = (n) => Float64Array.from({ length: n }, () => rnd() * 2 - 1);

// --- RBJ biquad ------------------------------------------------------------
function biquad(x, type, f, q = 0.707) {
  const w = (TAU * Math.min(f, SR * 0.45)) / SR, c = Math.cos(w), al = Math.sin(w) / (2 * q);
  let b0, b1, b2;
  if (type === "lp") { b0 = (1 - c) / 2; b1 = 1 - c; b2 = b0; }
  else if (type === "hp") { b0 = (1 + c) / 2; b1 = -(1 + c); b2 = b0; }
  else { b0 = al; b1 = 0; b2 = -al; }
  const a0 = 1 + al, a1 = -2 * c, a2 = 1 - al;
  const y = new Float64Array(x.length);
  let x1 = 0, x2 = 0, y1 = 0, y2 = 0;
  for (let i = 0; i < x.length; i++) {
    const v = (b0 * x[i] + b1 * x1 + b2 * x2 - a1 * y1 - a2 * y2) / a0;
    x2 = x1; x1 = x[i]; y2 = y1; y1 = v; y[i] = v;
  }
  return y;
}
const lp = (x, f, q) => biquad(x, "lp", f, q);
const hp = (x, f, q) => biquad(x, "hp", f, q);
const bp = (x, f, q) => biquad(x, "bp", f, q);
const rms = (x) => Math.sqrt(x.reduce((s, v) => s + v * v, 0) / x.length);
function add(dst, src, gain = 1, at = 0) {
  for (let i = 0; i < src.length && i + at < dst.length; i++) if (i + at >= 0) dst[i + at] += src[i] * gain;
  return dst;
}
const level = (x, r) => { const k = r / (rms(x) || 1); return x.map((v) => v * k); };
/** 0.. のゆっくりした乱数変調（平均1, 深さ depth） */
function wobble(n, hz, depth) {
  const m = level(lp(lp(white(n + SR), hz), hz).slice(SR), 1);
  return m.map((v) => Math.max(0, 1 + v * depth));
}
const mul = (a, b) => a.map((v, i) => v * b[i]);

// --- 水滴（気泡共鳴: 周波数がわずかに上昇しながら減衰） ---------------------
function droplets(n, perSec, fLo, fHi, decLo, decHi, rise = 0.12) {
  const out = new Float64Array(n);
  const count = Math.round((n / SR) * perSec);
  for (let k = 0; k < count; k++) {
    const f = fLo * Math.pow(fHi / fLo, rnd()), dec = range(decLo, decHi), amp = Math.pow(rnd(), 2.2);
    const start = Math.floor(rnd() * n), len = Math.floor(dec * 6 * SR);
    let ph = rnd() * TAU;
    for (let i = 0; i < len && start + i < n; i++) {
      const t = i / SR;
      ph += (TAU * f * (1 + rise * (t / dec))) / SR;
      out[start + i] += Math.sin(ph) * amp * Math.exp(-t / dec) * Math.min(1, i / 24);
    }
  }
  return out;
}
/** 細かな粒（泡のはじけ・しぶき） */
function crackle(n, perSec, lo, hi) {
  const x = new Float64Array(n);
  const count = Math.round((n / SR) * perSec);
  for (let k = 0; k < count; k++) x[Math.floor(rnd() * n)] += (rnd() < 0.5 ? -1 : 1) * Math.pow(rnd(), 2.5);
  return lp(hp(x, lo), hi);
}
/** 末尾を先頭へ等パワークロスフェードして継ぎ目を消す */
function seamless(x, fadeSec = 0.6) {
  const f = Math.round(fadeSec * SR), n = x.length - f, y = x.slice(0, n);
  for (let i = 0; i < f; i++) {
    const a = (i / f) * Math.PI / 2;
    y[i] = x[i] * Math.sin(a) + x[n + i] * Math.cos(a);
  }
  return y;
}
// --- 残響（小さな屋外〜ガレージ） -------------------------------------------
function reverb(x, sec, wet, tail = 0.8) {
  const n = x.length + Math.round(tail * SR), dry = new Float64Array(n); dry.set(x);
  const acc = new Float64Array(n);
  for (const d of [1557, 1617, 1491, 1422, 1277, 1356]) {
    const b = new Float64Array(d); const g = Math.pow(10, (-3 * d) / (sec * SR)); let p = 0, st = 0;
    for (let i = 0; i < n; i++) { const o = b[p]; st = o * 0.72 + st * 0.28; b[p] = dry[i] + st * g; p = (p + 1) % d; acc[i] += o / 6; }
  }
  let y = acc;
  for (const d of [225, 556, 441]) {
    const b = new Float64Array(d); let p = 0; const z = new Float64Array(n);
    for (let i = 0; i < n; i++) { const o = b[p]; const v = y[i] + o * 0.5; b[p] = v; z[i] = o - v * 0.5; p = (p + 1) % d; }
    y = z;
  }
  y = hp(y, 250);
  return dry.map((v, i) => v + y[i] * wet);
}
/** 倍音ごとに減衰の違う打音（鐘・木琴・金属） */
function struck(sec, f, partials) {
  const x = buf(sec);
  for (const [r, a, dec] of partials) {
    const ph = rnd() * 0.4;
    for (let i = 0; i < x.length; i++) { const t = i / SR; x[i] += Math.sin(ph + TAU * f * r * t) * a * Math.exp(-t / dec) * Math.min(1, i / 60); }
  }
  return x;
}
const BELL = [[1, 1, 0.55], [2.0, 0.35, 0.4], [2.99, 0.22, 0.25], [4.2, 0.12, 0.15], [5.43, 0.07, 0.09]];
const MARIMBA = [[1, 1, 0.22], [3.93, 0.22, 0.07], [9.2, 0.08, 0.025]];

/** エンジン: 点火パルス列を排気管の共鳴で鳴らす。rpmFn(t) は点火周波数(Hz) */
function engine(sec, rpmFn, body = [95, 190, 340]) {
  const n = Math.round(sec * SR), p = new Float64Array(n);
  let ph = 0, cyl = 0; const amp = [1, 0.82, 0.93, 0.78];
  for (let i = 0; i < n; i++) {
    ph += rpmFn(i / SR) / SR;
    if (ph >= 1) { ph -= 1; cyl = (cyl + 1) % 4; const a = amp[cyl] * range(0.88, 1.08); for (let k = 0; k < 90 && i + k < n; k++) p[i + k] += a * Math.exp(-k / 26) * (1 + 0.3 * (rnd() - 0.5)); }
  }
  let y = new Float64Array(n);
  for (const f of body) add(y, bp(p, f, 1.6), 1);
  add(y, lp(p, 700), 0.25);
  return lp(hp(y, 45), 1500);
}

function write(name, channels, peak = 0.89) {
  const n = channels[0].length;
  let m = 0; for (const c of channels) for (const v of c) m = Math.max(m, Math.abs(v));
  const k = peak / (m || 1), nc = channels.length, data = Buffer.alloc(44 + n * nc * 2);
  data.write("RIFF", 0); data.writeUInt32LE(36 + n * nc * 2, 4); data.write("WAVEfmt ", 8);
  data.writeUInt32LE(16, 16); data.writeUInt16LE(1, 20); data.writeUInt16LE(nc, 22); data.writeUInt32LE(SR, 24);
  data.writeUInt32LE(SR * nc * 2, 28); data.writeUInt16LE(nc * 2, 32); data.writeUInt16LE(16, 34);
  data.write("data", 36); data.writeUInt32LE(n * nc * 2, 40);
  for (let i = 0; i < n; i++) for (let c = 0; c < nc; c++)
    data.writeInt16LE(Math.round(Math.max(-1, Math.min(1, channels[c][i] * k)) * 32767), 44 + (i * nc + c) * 2);
  fs.writeFileSync(path.join(OUT, name + ".wav"), data);
  const all = channels[0].map((v) => v * k);
  console.log(name.padEnd(16), (n / SR).toFixed(2) + "s", "rms", (20 * Math.log10(rms(all))).toFixed(1) + "dB", "seam", Math.abs(all[0] - all[n - 1]).toFixed(3));
}
const softclip = (x, d = 1) => x.map((v) => Math.tanh(v * d) / d);
const env = (x, fn) => x.map((v, i) => v * fn(i / SR, x.length / SR));

// ===== ループ ================================================================
const L = 5.6, N = Math.round(L * SR);

{ // ノズルから噴き出す高圧水（空中）: 広帯域の噴流 + ポンプの低いうなり
  const x = new Float64Array(N);
  add(x, mul(level(hp(lp(white(N), 7800), 1700), 0.20), wobble(N, 9, 0.16)));
  add(x, mul(level(bp(white(N), 620, 0.6), 0.10), wobble(N, 6, 0.3)));
  const pump = new Float64Array(N);
  for (let i = 0; i < N; i++) { const t = i / SR; for (let h = 1; h <= 7; h++) pump[i] += Math.sin(TAU * 98 * h * t + h) / (h * h * 0.8); }
  add(x, level(lp(pump, 420), 0.028));
  write("loop_jet", [seamless(x)], 0.8);
}
{ // 水が車体パネルに当たる音: 鉄板の共鳴 + しぶき
  const x = new Float64Array(N);
  const hits = new Float64Array(N);
  for (let k = 0; k < L * 1500; k++) hits[Math.floor(rnd() * N)] += (rnd() * 2 - 1) * Math.pow(rnd(), 1.5);
  for (const [f, q, g] of [[170, 5, 0.07], [295, 6, 0.06], [470, 7, 0.05], [760, 7, 0.04], [1240, 6, 0.03]]) add(x, level(bp(hits, f, q), g));
  add(x, mul(level(hp(lp(white(N), 5200), 480), 0.15), wobble(N, 14, 0.25)));
  add(x, level(crackle(N, 2600, 2200, 9000), 0.06));
  add(x, level(droplets(N, 70, 700, 2600, 0.004, 0.012), 0.025));
  write("loop_hit", [seamless(x)], 0.8);
}
{ // 予洗いのシャワー: 柔らかい散水
  const x = new Float64Array(N);
  add(x, mul(level(hp(lp(white(N), 6200), 900), 0.12), wobble(N, 5, 0.18)));
  add(x, level(droplets(N, 420, 900, 4200, 0.002, 0.008), 0.05));
  add(x, level(crackle(N, 1800, 1800, 7000), 0.05));
  write("loop_shower", [seamless(x)], 0.8);
}
{ // フォームガン: 泡が脈打って出る「シュワワ」+ 泡のはじけ
  const x = new Float64Array(N);
  const flutter = wobble(N, 26, 0.42);
  add(x, mul(level(bp(white(N), 1500, 0.5), 0.12), flutter));
  add(x, mul(level(hp(white(N), 4200), 0.035), wobble(N, 12, 0.3)));
  add(x, level(crackle(N, 900, 3500, 11000), 0.035));
  add(x, level(droplets(N, 90, 260, 900, 0.006, 0.018, 0.4), 0.04));
  write("loop_foam", [seamless(x)], 0.8);
}
{ // 泡だらけのミトンでこする音
  const x = new Float64Array(N);
  add(x, mul(level(lp(hp(white(N), 260), 1900), 0.12), wobble(N, 16, 0.5)));
  add(x, level(droplets(N, 130, 320, 1300, 0.005, 0.016, 0.5), 0.05));
  add(x, level(crackle(N, 1300, 2800, 9500), 0.04));
  write("loop_scrub", [seamless(x)], 0.8);
}
{ // 吸水クロスで拭く布ずれ
  const x = new Float64Array(N);
  add(x, mul(level(lp(hp(white(N), 420), 2600), 0.10), wobble(N, 22, 0.45)));
  add(x, mul(level(bp(white(N), 4800, 0.7), 0.025), wobble(N, 18, 0.5)));
  add(x, level(crackle(N, 500, 1500, 5000), 0.02));
  write("loop_towel", [seamless(x)], 0.75);
}
{ // 電動ポリッシャー: モーター倍音 + ギア鳴り + バフの擦れ
  const x = new Float64Array(N), drift = wobble(N, 2.5, 0.012);
  let ph = 0, gp = 0;
  for (let i = 0; i < N; i++) {
    ph += (TAU * 76 * drift[i]) / SR; gp += (TAU * 912 * drift[i]) / SR;
    let s = 0; for (let h = 1; h <= 10; h++) s += Math.sin(ph * h + h * 0.7) / Math.pow(h, 1.25);
    x[i] = s * 0.09 + Math.sin(gp) * 0.008;
  }
  const y = lp(x, 900);
  add(y, mul(level(lp(hp(white(N), 500), 3200), 0.045), wobble(N, 11, 0.4)));
  write("loop_polish", [seamless(y, 1.0)], 0.7);
}
{ // 街の環境音（ステレオ）: 遠い車の流れ・風・スズメ
  const n = Math.round(18 * SR);
  const make = () => {
    const x = new Float64Array(n);
    add(x, mul(level(lp(lp(white(n), 210), 320), 0.07), wobble(n, 0.4, 0.3)));
    add(x, mul(level(bp(white(n), 520, 0.5), 0.030), wobble(n, 0.3, 0.6)));
    add(x, mul(level(bp(white(n), 1600, 0.4), 0.010), wobble(n, 0.25, 0.7)));
    return x;
  };
  const l = make(), r = make();
  for (let k = 0; k < 9; k++) {
    const pan = rnd(), at = Math.floor(range(0.5, 15.5) * SR), notes = 2 + Math.floor(rnd() * 4);
    for (let j = 0; j < notes; j++) {
      const c = buf(range(0.05, 0.10)); const f0 = range(3600, 4700), f1 = f0 * range(0.78, 1.22); let ph = 0;
      for (let i = 0; i < c.length; i++) { const u = i / c.length; ph += (TAU * (f0 + (f1 - f0) * u + 180 * Math.sin(u * 22))) / SR; c[i] = Math.sin(ph) * Math.sin(Math.PI * u) ** 2; }
      const s = reverb(c, 0.9, 0.5, 0.3), g = range(0.006, 0.014), a = at + Math.floor(j * range(0.09, 0.15) * SR);
      add(l, s, g * Math.cos(pan * Math.PI / 2), a); add(r, s, g * Math.sin(pan * Math.PI / 2), a);
    }
  }
  write("loop_street", [seamless(l, 1.5), seamless(r, 1.5)], 0.6);
}

// ===== ワンショット ===========================================================
function passby(name, sec, tyreF, engF, engGain) {
  const n = Math.round(sec * SR), x = new Float64Array(n), c = sec / 2;
  const bell = (t, w) => 1 / (1 + ((t - c) / w) ** 2);
  add(x, env(level(bp(white(n), tyreF, 0.6), 0.14), (t) => bell(t, 0.28)));
  add(x, env(level(hp(lp(white(n), 5200), 1800), 0.05), (t) => bell(t, 0.17)));
  add(x, env(level(engine(sec, (t) => engF * (1 - 0.07 * Math.tanh((t - c) * 3.2))), 0.12), (t) => bell(t, 0.38)), engGain);
  write(name, [env(x, (t, T) => Math.min(1, t / 0.3) * Math.min(1, (T - t) / 0.4))], 0.8);
}
passby("passby_a", 2.6, 950, 62, 0.7);
passby("passby_b", 2.8, 760, 74, 0.9);
passby("passby_truck", 3.2, 560, 38, 1.5);

{ // 入庫: 減速 → 停車 → アイドリング余韻
  const sec = 2.3, n = Math.round(sec * SR), x = new Float64Array(n);
  add(x, env(level(engine(sec, (t) => 60 - 32 * Math.min(1, t / 1.25)), 0.13), (t, T) => Math.min(1, t / 0.12) * (t < 1.4 ? 1 : 0.6) * Math.min(1, (T - t) / 0.7)));
  add(x, env(level(bp(white(n), 700, 0.5), 0.09), (t) => Math.min(1, t / 0.15) * Math.max(0, 1 - t / 1.2) ** 1.4));
  add(x, env(level(bp(white(n), 2300, 6), 0.012), (t) => Math.exp(-(((t - 1.05) / 0.16) ** 2))));
  write("car_arrive", [x], 0.75);
}
{ // 出庫: 軽くふかして走り去る
  const sec = 2.4, n = Math.round(sec * SR), x = new Float64Array(n);
  add(x, env(level(engine(sec, (t) => 30 + 62 * Math.min(1, t / 1.3) ** 1.2), 0.15), (t, T) => Math.min(1, t / 0.1) * Math.min(1, (T - t) / 1.2)));
  add(x, env(level(bp(white(n), 850, 0.5), 0.07), (t, T) => Math.min(1, t / 0.9) * Math.min(1, (T - t) / 0.9)));
  write("car_leave", [x], 0.75);
}
{ // クラクション「プップッ」
  const x = buf(0.62);
  for (const at of [0, 0.22]) {
    const h = buf(0.15);
    for (let i = 0; i < h.length; i++) { const t = i / SR; for (const f of [415, 523]) for (let k = 1; k <= 9; k++) h[i] += (Math.sin(TAU * f * k * t + k) / k) * (k % 2 ? 1 : 0.6); }
    add(x, env(bp(softclip(h, 0.6), 1150, 0.5), (t, T) => Math.min(1, t / 0.012) * Math.min(1, (T - t) / 0.03)), 1, Math.round(at * SR));
  }
  write("horn", [reverb(x, 0.8, 0.5, 0.5)], 0.6);
}
{ // 入店チャイム「ピンポーン」
  const x = buf(1.7);
  add(x, struck(1.4, 1318.5, [[1, 1, 0.38], [2, 0.18, 0.2], [3, 0.08, 0.1]]));
  add(x, struck(1.2, 1046.5, [[1, 1, 0.5], [2, 0.18, 0.25], [3, 0.08, 0.1]]), 1, Math.round(0.36 * SR));
  write("door_chime", [reverb(x, 0.9, 0.35, 0.5)], 0.6);
}
{ // レジ「チャリーン」+ 引き出し
  const x = buf(1.2);
  const metal = [[1, 1, 0.34], [1.51, 0.7, 0.28], [2.36, 0.5, 0.2], [3.17, 0.35, 0.14], [4.6, 0.2, 0.08]];
  const clunk = env(level(bp(white(Math.round(0.12 * SR)), 420, 1.2), 0.3), (t) => Math.exp(-t / 0.02));
  add(x, clunk, 0.9);
  add(x, struck(0.9, 2150, metal), 0.32, Math.round(0.06 * SR));
  add(x, struck(0.9, 2480, metal), 0.26, Math.round(0.15 * SR));
  for (let k = 0; k < 7; k++) add(x, struck(0.25, range(3200, 5600), [[1, 1, 0.05], [1.63, 0.6, 0.03]]), range(0.06, 0.14), Math.round(range(0.22, 0.6) * SR));
  write("register", [reverb(x, 0.5, 0.25, 0.4)], 0.65);
}
{ // 工程クリア: 木琴3音
  const x = buf(1.0);
  [784, 988, 1175].forEach((f, i) => add(x, struck(0.8, f, MARIMBA), 0.8, Math.round(i * 0.085 * SR)));
  write("stage_done", [reverb(x, 0.8, 0.3, 0.5)], 0.55);
}
{ // 洗車完了: 木琴の上昇 + 鈴
  const x = buf(2.0);
  [523, 659, 784, 1047, 1319].forEach((f, i) => add(x, struck(1.0, f, MARIMBA), 0.75, Math.round(i * 0.1 * SR)));
  add(x, struck(1.3, 2093, BELL), 0.2, Math.round(0.52 * SR));
  write("finish", [reverb(x, 1.2, 0.4, 0.9)], 0.6);
}
{ // レア発見: 鈴のきらめき
  const x = buf(1.8);
  [1568, 1976, 2349, 3136, 2637, 3951].forEach((f, i) => add(x, struck(1.0, f, BELL), 0.28, Math.round(i * 0.075 * SR)));
  write("rare", [reverb(x, 1.4, 0.5, 0.9)], 0.5);
}
{ // 購入・強化: ラチェット + ベル
  const x = buf(1.2);
  for (let k = 0; k < 6; k++) add(x, env(level(bp(white(Math.round(0.03 * SR)), range(1900, 2500), 2), 0.3), (t) => Math.exp(-t / 0.005)), 0.8, Math.round(k * 0.052 * SR));
  add(x, struck(0.8, 1319, BELL), 0.35, Math.round(0.36 * SR));
  write("upgrade", [reverb(x, 0.6, 0.3, 0.4)], 0.55);
}
{ // UIタップ
  const x = struck(0.12, 620, [[1, 1, 0.018], [2.7, 0.35, 0.008]]);
  add(x, env(level(hp(white(x.length), 2500), 0.08), (t) => Math.exp(-t / 0.003)));
  write("tap", [x], 0.4);
}
{ // ガンのトリガー
  const x = buf(0.16);
  for (const [at, f, g] of [[0, 1700, 1], [0.035, 900, 0.7]]) add(x, env(level(bp(white(Math.round(0.06 * SR)), f, 1.5), 0.3), (t) => Math.exp(-t / 0.007)), g, Math.round(at * SR));
  write("trigger", [x], 0.45);
}
{ // ガラスを拭くキュッ
  const x = buf(0.34); let ph = 0;
  for (let i = 0; i < x.length; i++) { const u = i / x.length; ph += (TAU * (900 + 520 * u + 30 * Math.sin(u * 60))) / SR; x[i] = (Math.sin(ph) + 0.4 * Math.sin(ph * 2) + 0.2 * Math.sin(ph * 3)) * Math.sin(Math.PI * u) ** 1.5; }
  add(x, env(level(bp(white(x.length), 2000, 0.6), 0.15), (t, T) => Math.sin(Math.PI * t / T)));
  write("squeak", [reverb(x, 0.4, 0.3, 0.3)], 0.35);
}
{ // お客が諦めて帰る
  const x = buf(0.8);
  [392, 330].forEach((f, i) => add(x, struck(0.5, f, MARIMBA), 0.8, Math.round(i * 0.16 * SR)));
  write("leave", [reverb(x, 0.6, 0.25, 0.4)], 0.5);
}
