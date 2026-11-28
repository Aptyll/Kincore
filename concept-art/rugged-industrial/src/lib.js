// KINCORE / SCRAPWELD style renderer
// Hand-authored procedural canvas painter. Every image in this folder is drawn by
// these helpers so the style rules in STYLE_GUIDE.md are enforced in code:
//  - one key light from screen top-left, shading computed in SCREEN space
//    (ships can rotate, the light never does)
//  - no outlines, form by value; 1px bevels, grooves, rivets, welds
//  - paint only chips at edges, rust streaks always run aft (toward the stern)
'use strict';

const PAL = {
  void: '#0A0C0E', dustDeep: '#131716', dustMid: '#1E2422', dustHaze: '#363B33',
  oil: '#101112', gunmetal: '#2A2D2F', plate: '#474B4C', worn: '#6E716D', bare: '#A9A79C',
  rustDeep: '#4A2414', rust: '#7E3F20', rustBright: '#B0602E', oxide: '#C98A4B',
  grime: '#1B1A15', hazard: '#E3A920', hazardBlack: '#141414',
  redPaint: '#B5332A', redWorn: '#7A2620', redLight: '#FF5233',
  bluePaint: '#2C64A8', blueWorn: '#1F4170', blueLight: '#3FB4FF',
  sodium: '#FFB04A', weld: '#FFF4D6',
  uiPanel: '#1A1C1D', uiEdge: '#3A3D3E', bone: '#D8D2C2', boneDim: '#8A867A',
  keyLight: '#FFE6BF', fill: '#6F8A99',
};
const TEAM = {
  red:  { paint: PAL.redPaint,  worn: PAL.redWorn,  light: PAL.redLight,  name: 'RED' },
  blue: { paint: PAL.bluePaint, worn: PAL.blueWorn, light: PAL.blueLight, name: 'BLUE' },
};
const LIGHT = norm([-0.62, -0.78]); // direction TOWARD the light, screen space (top-left)

function norm(v) { const l = Math.hypot(v[0], v[1]) || 1; return [v[0] / l, v[1] / l]; }
function clamp(x, a, b) { return Math.max(a, Math.min(b, x)); }
function lerp(a, b, t) { return a + (b - a) * t; }
function hexA(hex, a) {
  const n = parseInt(hex.slice(1), 16);
  return `rgba(${(n >> 16) & 255},${(n >> 8) & 255},${n & 255},${a})`;
}
function mix(h1, h2, t) {
  const a = parseInt(h1.slice(1), 16), b = parseInt(h2.slice(1), 16);
  const r = Math.round(lerp((a >> 16) & 255, (b >> 16) & 255, t));
  const g = Math.round(lerp((a >> 8) & 255, (b >> 8) & 255, t));
  const bl = Math.round(lerp(a & 255, b & 255, t));
  return '#' + ((1 << 24) | (r << 16) | (g << 8) | bl).toString(16).slice(1);
}
function mulberry32(a) {
  return function () {
    a |= 0; a = (a + 0x6D2B79F5) | 0;
    let t = Math.imul(a ^ (a >>> 15), 1 | a);
    t = (t + Math.imul(t ^ (t >>> 7), 61 | t)) ^ t;
    return ((t ^ (t >>> 14)) >>> 0) / 4294967296;
  };
}

// ---------- noise textures (tileable fBm value noise) ----------
function makeNoiseData(size, cell, octaves, seed, persistence = 0.5) {
  const R = mulberry32(seed);
  const acc = new Float32Array(size * size);
  let amp = 1, total = 0, cs = cell;
  for (let o = 0; o < octaves; o++) {
    const n = Math.max(2, Math.round(size / cs));
    const lat = new Float32Array(n * n);
    for (let i = 0; i < lat.length; i++) lat[i] = R();
    const step = size / n;
    for (let y = 0; y < size; y++) {
      const fy = y / step, iy = Math.floor(fy), ty = fy - iy, sy = ty * ty * (3 - 2 * ty);
      const y0 = (iy % n) * n, y1 = ((iy + 1) % n) * n;
      for (let x = 0; x < size; x++) {
        const fx = x / step, ix = Math.floor(fx), tx = fx - ix, sx = tx * tx * (3 - 2 * tx);
        const x0 = ix % n, x1 = (ix + 1) % n;
        const v = lerp(lerp(lat[y0 + x0], lat[y0 + x1], sx), lerp(lat[y1 + x0], lat[y1 + x1], sx), sy);
        acc[y * size + x] += v * amp;
      }
    }
    total += amp; amp *= persistence; cs /= 2;
  }
  let mn = 1e9, mx = -1e9;
  for (let i = 0; i < acc.length; i++) { acc[i] /= total; mn = Math.min(mn, acc[i]); mx = Math.max(mx, acc[i]); }
  for (let i = 0; i < acc.length; i++) acc[i] = (acc[i] - mn) / (mx - mn);
  return acc;
}
function dataToCanvas(size, data, fn) {
  const c = document.createElement('canvas'); c.width = c.height = size;
  const x = c.getContext('2d'); const img = x.createImageData(size, size);
  for (let i = 0; i < data.length; i++) {
    const [r, g, b, a] = fn(data[i], i);
    img.data[i * 4] = r; img.data[i * 4 + 1] = g; img.data[i * 4 + 2] = b; img.data[i * 4 + 3] = a;
  }
  x.putImageData(img, 0, 0); return c;
}
const TEX = {};
function initTextures() {
  if (TEX.ready) return;
  const S = 512;
  const fine = makeNoiseData(S, 8, 4, 11, 0.55);
  const mid = makeNoiseData(S, 64, 5, 23, 0.55);
  const big = makeNoiseData(S, 256, 5, 37, 0.5);
  const flake = makeNoiseData(S, 24, 4, 51, 0.6);
  TEX.fine = dataToCanvas(S, fine, v => { const g = v * 255; return [g, g, g, 255]; });
  TEX.mid = dataToCanvas(S, mid, v => { const g = v * 255; return [g, g, g, 255]; });
  TEX.big = dataToCanvas(S, big, v => { const g = v * 255; return [g, g, g, 255]; });
  // chip masks: opaque where paint should be REMOVED
  const chip = (t) => dataToCanvas(S, flake, (v, i) => {
    const m = mid[i] * 0.55 + v * 0.45;
    const a = clamp((m - t) / 0.025, 0, 1) * 255; return [0, 0, 0, a];
  });
  TEX.chipLight = chip(0.74); TEX.chipMed = chip(0.68); TEX.chipHeavy = chip(0.61);
  // grime mask (alpha from mid noise)
  TEX.grime = dataToCanvas(S, mid, (v, i) => [27, 26, 21, clamp((v * 0.7 + big[i] * 0.3 - 0.45) * 2.2, 0, 1) * 255]);
  TEX.rustMask = dataToCanvas(S, flake, (v, i) => {
    const m = v * 0.6 + mid[i] * 0.4; return [126, 63, 32, clamp((m - 0.62) / 0.12, 0, 1) * 255];
  });
  TEX.ready = true;
}
function pattern(ctx, tex, scale, ox = 0, oy = 0, rot = 0) {
  const p = ctx.createPattern(tex, 'repeat');
  const m = new DOMMatrix().translateSelf(ox, oy).rotateSelf(rot).scaleSelf(scale, scale);
  p.setTransform(m); return p;
}

// ---------- geometry helpers (local ship units) ----------
// chamfered rectangle; c = number or [tl,tr,br,bl]
function rectC(x, y, w, h, c = 0) {
  const [a, b, d, e] = Array.isArray(c) ? c : [c, c, c, c];
  const p = [];
  if (a) p.push([x, y + a], [x + a, y]); else p.push([x, y]);
  if (b) p.push([x + w - b, y], [x + w, y + b]); else p.push([x + w, y]);
  if (d) p.push([x + w, y + h - d], [x + w - d, y + h]); else p.push([x + w, y + h]);
  if (e) p.push([x + e, y + h], [x, y + h - e]); else p.push([x, y + h]);
  return p;
}
function mirrorX(poly) { return poly.map(([x, y]) => [-x, y]).reverse(); }
function polyArea(p) { let a = 0; for (let i = 0; i < p.length; i++) { const q = p[(i + 1) % p.length]; a += p[i][0] * q[1] - q[0] * p[i][1]; } return a / 2; }
function bbox(p) {
  let x0 = 1e9, y0 = 1e9, x1 = -1e9, y1 = -1e9;
  for (const [x, y] of p) { x0 = Math.min(x0, x); y0 = Math.min(y0, y); x1 = Math.max(x1, x); y1 = Math.max(y1, y); }
  return { x0, y0, x1, y1, w: x1 - x0, h: y1 - y0 };
}
function tracePoly(ctx, p) { ctx.beginPath(); ctx.moveTo(p[0][0], p[0][1]); for (let i = 1; i < p.length; i++) ctx.lineTo(p[i][0], p[i][1]); ctx.closePath(); }

// ---------- Painter: draws parts with a local->screen transform ----------
class Painter {
  constructor(ctx, { x = 0, y = 0, rot = 0, scale = 1, team = 'blue', seed = 1, wear = 0.5 } = {}) {
    initTextures();
    this.ctx = ctx; this.x = x; this.y = y; this.rot = rot; this.s = scale; this.team = TEAM[team]; this.teamKey = team;
    this.R = mulberry32(seed); this.wear = wear;
    this.cos = Math.cos(rot); this.sin = Math.sin(rot);
    this.aft = [-this.sin * -1 * 0 + -this.sin, this.cos]; // local +y in screen space
    this.aft = [-this.sin, this.cos];
    this.lw = clamp(this.s * 0.42, 0.7, 2.6);   // bevel line width in px
  }
  T([lx, ly]) { const sx = lx * this.s, sy = ly * this.s; return [this.x + sx * this.cos - sy * this.sin, this.y + sx * this.sin + sy * this.cos]; }
  TP(poly) { return poly.map(p => this.T(p)); }
  dirT([dx, dy]) { return [dx * this.cos - dy * this.sin, dx * this.sin + dy * this.cos]; }
  r() { return this.R(); }

  // soft cast shadow of a screen-space polygon
  shadow(pts, h, alpha = 0.55) {
    const c = this.ctx, d = h * this.s;
    c.save();
    c.filter = `blur(${Math.max(0.6, d * 0.45).toFixed(2)}px)`;
    c.fillStyle = `rgba(4,5,5,${alpha})`;
    tracePoly(c, pts.map(([x, y]) => [x - LIGHT[0] * d, y - LIGHT[1] * d]));
    c.fill(); c.restore();
  }

  // the core: a hull plate
  plate(poly, o = {}) {
    const c = this.ctx, s = this.s;
    let P = this.TP(poly);
    if (polyArea(P) < 0) P = P.slice().reverse(); // clockwise in screen (y-down)
    const bb = bbox(P);
    const base = o.color || ({ steel: PAL.plate, gun: PAL.gunmetal, dark: PAL.oil, worn: PAL.worn, rust: PAL.rust }[o.mat || 'steel']);
    if (o.h !== 0) this.shadow(P, o.h ?? 1.6, o.shadowA ?? 0.5);
    c.save(); tracePoly(c, P); c.clip();
    // base + key light gradient
    c.fillStyle = base; c.fillRect(bb.x0 - 2, bb.y0 - 2, bb.w + 4, bb.h + 4);
    const g = c.createLinearGradient(bb.x0, bb.y0, bb.x1, bb.y1);
    g.addColorStop(0, 'rgba(255,230,191,0.16)'); g.addColorStop(0.45, 'rgba(255,230,191,0.02)'); g.addColorStop(1, 'rgba(0,0,0,0.30)');
    c.fillStyle = g; c.fillRect(bb.x0 - 2, bb.y0 - 2, bb.w + 4, bb.h + 4);
    // mottling
    c.globalCompositeOperation = 'multiply'; c.globalAlpha = 0.45;
    c.fillStyle = pattern(c, TEX.mid, s / 3.2, this.r() * 500, this.r() * 500); c.fillRect(bb.x0, bb.y0, bb.w, bb.h);
    c.globalCompositeOperation = 'overlay'; c.globalAlpha = 0.35;
    c.fillStyle = pattern(c, TEX.fine, s / 4, this.r() * 500, this.r() * 500); c.fillRect(bb.x0, bb.y0, bb.w, bb.h);
    c.globalCompositeOperation = 'source-over'; c.globalAlpha = 1;
    // paint / hazard layer
    if (o.paint) this._paintLayer(P, bb, o);
    // scratches (directional, mostly along the ship axis)
    const nS = Math.round((bb.w * bb.h) / (s * s * 14) * (0.6 + this.wear));
    c.lineCap = 'round';
    for (let i = 0; i < nS; i++) {
      const x = bb.x0 + this.r() * bb.w, y = bb.y0 + this.r() * bb.h;
      const ang = Math.atan2(this.aft[1], this.aft[0]) + (this.r() - 0.5) * 0.9 + (this.r() < 0.3 ? Math.PI / 2 : 0);
      const L = s * (0.8 + this.r() * 3.5);
      c.strokeStyle = `rgba(200,196,182,${0.05 + this.r() * 0.12})`; c.lineWidth = Math.max(0.4, s * 0.12);
      c.beginPath(); c.moveTo(x, y); c.lineTo(x + Math.cos(ang) * L, y + Math.sin(ang) * L); c.stroke();
    }
    // grime + rust patches
    c.globalAlpha = 0.55 * this.wear + 0.15;
    c.fillStyle = pattern(c, TEX.grime, s / 3, this.r() * 500, this.r() * 500); c.fillRect(bb.x0, bb.y0, bb.w, bb.h);
    if ((o.rust ?? 0.4) > 0) {
      c.globalAlpha = clamp((o.rust ?? 0.4) * (0.5 + this.wear), 0, 1);
      c.fillStyle = pattern(c, TEX.rustMask, s / 3, this.r() * 500, this.r() * 500); c.fillRect(bb.x0, bb.y0, bb.w, bb.h);
    }
    c.globalAlpha = 1;
    // ambient occlusion at the plate rim (grime collects in corners)
    c.filter = `blur(${(s * 1.1).toFixed(2)}px)`;
    c.strokeStyle = 'rgba(10,9,7,0.55)'; c.lineWidth = s * 1.6; tracePoly(c, P); c.stroke();
    c.filter = 'none';
    // rust streaks running aft from the forward rim and rivet lines
    this._streaks(P, bb, o.rust ?? 0.4);
    c.restore();
    // bevels
    this._bevel(P, o.bevel ?? 1);
    if (o.rivets) this._rivets(poly, o.rivets);
    if (o.seams) for (const sm of o.seams) this.groove(sm[0], sm[1]);
    if (o.welds) for (const w of o.welds) this.weld(w[0], w[1]);
    return P;
  }
  _paintLayer(P, bb, o) {
    const c = this.ctx;
    const pad = 4, W = Math.ceil(bb.w + pad * 2), H = Math.ceil(bb.h + pad * 2);
    const t = document.createElement('canvas'); t.width = W; t.height = H;
    const x = t.getContext('2d'); x.translate(-bb.x0 + pad, -bb.y0 + pad);
    tracePoly(x, P); x.clip();
    if (o.paint === 'hazard') {
      const bw = (o.stripe || 4) * this.s;
      x.fillStyle = PAL.hazard; x.fillRect(bb.x0 - 4, bb.y0 - 4, bb.w + 8, bb.h + 8);
      x.save(); x.translate(bb.x0, bb.y0); x.rotate(Math.PI / 4 + this.rot);
      x.fillStyle = PAL.hazardBlack;
      const D = Math.hypot(bb.w, bb.h) * 1.5;
      for (let i = -D; i < D; i += bw * 2) x.fillRect(i, -D, bw, D * 2);
      x.restore();
    } else {
      const col = o.paint === 'team' ? this.team.paint : o.paint;
      x.fillStyle = col; x.fillRect(bb.x0 - 4, bb.y0 - 4, bb.w + 8, bb.h + 8);
      // sun-faded paint: uneven
      x.globalCompositeOperation = 'multiply'; x.globalAlpha = 0.35;
      x.fillStyle = pattern(x, TEX.big, this.s / 2, this.r() * 500, this.r() * 500); x.fillRect(bb.x0, bb.y0, bb.w, bb.h);
      x.globalCompositeOperation = 'source-over'; x.globalAlpha = 1;
    }
    if (o.decal) this._decal(x, o.decal);
    // chipping: noise mask + heavy chips along edges
    x.globalCompositeOperation = 'destination-out';
    const chipTex = this.wear > 0.7 ? TEX.chipHeavy : this.wear > 0.35 ? TEX.chipMed : TEX.chipLight;
    x.fillStyle = pattern(x, chipTex, this.s / 3.5, this.r() * 500, this.r() * 500);
    x.fillRect(bb.x0, bb.y0, bb.w, bb.h);
    this._edgeChips(x, P, 1);
    x.globalCompositeOperation = 'source-over';
    // paint lip: a faint dark edge where paint thickness meets bare metal
    const lip = document.createElement('canvas'); lip.width = W; lip.height = H;
    const l = lip.getContext('2d'); l.drawImage(t, 0, 0);
    l.globalCompositeOperation = 'source-in'; l.fillStyle = 'rgba(8,6,5,0.65)'; l.fillRect(0, 0, W, H);
    c.drawImage(lip, bb.x0 - pad + 0.6, bb.y0 - pad + 0.8);
    c.drawImage(t, bb.x0 - pad, bb.y0 - pad);
  }
  _decal(x, d) {
    // stenciled text in local space; chipped with the paint
    const [lx, ly] = d.at; const [sx, sy] = this.T([lx, ly]);
    x.save(); x.translate(sx, sy); x.rotate(this.rot + (d.rot || 0));
    x.font = `900 ${d.size * this.s}px 'Big Shoulders Stencil'`;
    x.textAlign = 'center'; x.textBaseline = 'middle';
    x.fillStyle = d.color || hexA(PAL.bone, 0.85);
    x.fillText(d.text, 0, 0); x.restore();
  }
  _edgeChips(x, P, k) {
    const s = this.s;
    for (let i = 0; i < P.length; i++) {
      const a = P[i], b = P[(i + 1) % P.length];
      const L = Math.hypot(b[0] - a[0], b[1] - a[1]);
      const n = Math.round(L / (s * 2.2) * (0.4 + this.wear) * k);
      for (let j = 0; j < n; j++) {
        const t = this.r();
        const cx = lerp(a[0], b[0], t), cy = lerp(a[1], b[1], t);
        const rr = s * (0.25 + Math.pow(this.r(), 2.2) * 1.6);
        x.beginPath();
        const m = 5 + Math.floor(this.r() * 3);
        for (let q = 0; q < m; q++) {
          const an = (q / m) * Math.PI * 2, rad = rr * (0.5 + this.r() * 0.7);
          const px = cx + Math.cos(an) * rad, py = cy + Math.sin(an) * rad;
          q ? x.lineTo(px, py) : x.moveTo(px, py);
        }
        x.closePath(); x.fill();
      }
    }
  }
  _streaks(P, bb, rust) {
    const c = this.ctx, s = this.s;
    const n = Math.round((bb.w + bb.h) / (s * 4) * rust * (0.5 + this.wear));
    const [ax, ay] = this.aft;
    for (let i = 0; i < n; i++) {
      // start points biased toward the forward edge region
      const e = P[Math.floor(this.r() * P.length)], f = P[(P.indexOf(e) + 1) % P.length];
      const t = this.r();
      let x = lerp(e[0], f[0], t), y = lerp(e[1], f[1], t);
      x -= ax * s * 0.8; y -= ay * s * 0.8;
      const L = s * (3 + this.r() * 12);
      const g = c.createLinearGradient(x, y, x + ax * L, y + ay * L);
      const col = this.r() < 0.6 ? PAL.rust : PAL.rustDeep;
      g.addColorStop(0, hexA(col, 0.55)); g.addColorStop(1, hexA(col, 0));
      c.strokeStyle = g; c.lineWidth = s * (0.25 + this.r() * 0.7); c.lineCap = 'round';
      c.beginPath(); c.moveTo(x, y);
      const wob = (this.r() - 0.5) * s * 0.8;
      c.quadraticCurveTo(x + ax * L * 0.5 + ay * wob, y + ay * L * 0.5 - ax * wob, x + ax * L, y + ay * L); c.stroke();
    }
  }
  _bevel(P, k) {
    const c = this.ctx, w = this.lw;
    c.save(); tracePoly(c, P); c.clip(); c.lineCap = 'butt';
    for (let i = 0; i < P.length; i++) {
      const a = P[i], b = P[(i + 1) % P.length];
      const dx = b[0] - a[0], dy = b[1] - a[1], L = Math.hypot(dx, dy); if (L < 0.5) continue;
      const n = [dy / L, -dx / L]; // outward for clockwise screen polys
      const d = n[0] * LIGHT[0] + n[1] * LIGHT[1];
      if (d > 0.15) c.strokeStyle = `rgba(214,208,190,${(0.25 + 0.5 * d) * k})`;
      else if (d < -0.15) c.strokeStyle = `rgba(6,6,5,${(0.35 + 0.45 * -d) * k})`;
      else continue;
      c.lineWidth = w * 2;
      c.beginPath(); c.moveTo(a[0], a[1]); c.lineTo(b[0], b[1]); c.stroke();
    }
    c.restore();
  }
  _rivets(poly, spec) {
    const sp = spec.spacing || 5, ins = spec.inset || 2.2, edges = spec.edges;
    let p = poly; if (polyArea(p) < 0) p = p.slice().reverse();
    // local polygon is y-down too, so same orientation rule holds before rotation
    for (let i = 0; i < p.length; i++) {
      if (edges && !edges.includes(i)) continue;
      const a = p[i], b = p[(i + 1) % p.length];
      const dx = b[0] - a[0], dy = b[1] - a[1], L = Math.hypot(dx, dy);
      if (L < sp * 1.2) continue;
      const n = [-dy / L, dx / L]; // inward
      const cnt = Math.floor(L / sp);
      const off = (L - (cnt - 1) * sp) / 2;
      for (let j = 0; j < cnt; j++) {
        const t = (off + j * sp) / L;
        if (this.r() < (spec.missing ?? 0.06)) continue; // salvage: missing rivets
        this.rivet([lerp(a[0], b[0], t) + n[0] * ins, lerp(a[1], b[1], t) + n[1] * ins], spec.r || 0.7);
      }
    }
  }
  rivet(lp, r = 0.7) {
    const c = this.ctx, [x, y] = this.T(lp), R = Math.max(0.7, r * this.s);
    c.fillStyle = 'rgba(5,5,4,0.6)'; c.beginPath(); c.arc(x - LIGHT[0] * R * 0.5, y - LIGHT[1] * R * 0.5, R * 1.05, 0, 7); c.fill();
    const g = c.createRadialGradient(x + LIGHT[0] * R * 0.45, y + LIGHT[1] * R * 0.45, R * 0.1, x, y, R);
    g.addColorStop(0, '#B9B4A4'); g.addColorStop(0.5, '#6C6C66'); g.addColorStop(1, '#2C2C2A');
    c.fillStyle = g; c.beginPath(); c.arc(x, y, R, 0, 7); c.fill();
    if (this.r() < 0.35) { // rust bleed from rivet, aft
      const [ax, ay] = this.aft, L = this.s * (1.5 + this.r() * 4);
      const gg = c.createLinearGradient(x, y, x + ax * L, y + ay * L);
      gg.addColorStop(0, hexA(PAL.rust, 0.6)); gg.addColorStop(1, hexA(PAL.rust, 0));
      c.strokeStyle = gg; c.lineWidth = R * 0.9; c.beginPath(); c.moveTo(x + ax * R, y + ay * R); c.lineTo(x + ax * L, y + ay * L); c.stroke();
    }
  }
  bolt(lp, r = 1.2) { // hex bolt head
    const c = this.ctx, [x, y] = this.T(lp), R = r * this.s;
    c.fillStyle = 'rgba(5,5,4,0.6)'; c.beginPath(); c.arc(x - LIGHT[0] * R * 0.6, y - LIGHT[1] * R * 0.6, R * 1.1, 0, 7); c.fill();
    c.beginPath();
    for (let i = 0; i < 6; i++) { const a = this.rot + i * Math.PI / 3 + 0.3; i ? c.lineTo(x + Math.cos(a) * R, y + Math.sin(a) * R) : c.moveTo(x + Math.cos(a) * R, y + Math.sin(a) * R); }
    c.closePath();
    const g = c.createLinearGradient(x + LIGHT[0] * R, y + LIGHT[1] * R, x - LIGHT[0] * R, y - LIGHT[1] * R);
    g.addColorStop(0, '#9C988A'); g.addColorStop(1, '#2A2A27'); c.fillStyle = g; c.fill();
    c.fillStyle = '#3A3936'; c.beginPath(); c.arc(x, y, R * 0.45, 0, 7); c.fill();
  }
  // recessed panel seam: dark groove + light lip on the side that faces the light
  groove(a, b, k = 1) {
    const c = this.ctx, A = this.T(a), B = this.T(b);
    const dx = B[0] - A[0], dy = B[1] - A[1], L = Math.hypot(dx, dy); if (L < 0.5) return;
    let n = [dy / L, -dx / L]; if (n[0] * LIGHT[0] + n[1] * LIGHT[1] > 0) n = [-n[0], -n[1]]; // n points away from light
    const w = this.lw;
    c.lineCap = 'butt';
    c.strokeStyle = `rgba(6,6,5,${0.75 * k})`; c.lineWidth = w * 1.1;
    c.beginPath(); c.moveTo(A[0], A[1]); c.lineTo(B[0], B[1]); c.stroke();
    c.strokeStyle = `rgba(200,194,176,${0.28 * k})`; c.lineWidth = w * 0.8;
    c.beginPath(); c.moveTo(A[0] + n[0] * w, A[1] + n[1] * w); c.lineTo(B[0] + n[0] * w, B[1] + n[1] * w); c.stroke();
  }
  // beaded weld seam with heat tint halo
  weld(a, b) {
    const c = this.ctx, A = this.T(a), B = this.T(b), s = this.s;
    const dx = B[0] - A[0], dy = B[1] - A[1], L = Math.hypot(dx, dy); if (L < 1) return;
    c.save(); c.lineCap = 'round';
    c.strokeStyle = 'rgba(70,80,110,0.25)'; c.lineWidth = s * 2.4; c.beginPath(); c.moveTo(A[0], A[1]); c.lineTo(B[0], B[1]); c.stroke();
    c.strokeStyle = 'rgba(140,105,55,0.28)'; c.lineWidth = s * 1.5; c.stroke();
    const step = Math.max(1.1, s * 0.55), n = Math.floor(L / step), ang = Math.atan2(dy, dx);
    for (let i = 0; i <= n; i++) {
      const t = i / n, x = lerp(A[0], B[0], t) + (this.r() - 0.5) * s * 0.15, y = lerp(A[1], B[1], t) + (this.r() - 0.5) * s * 0.15;
      c.save(); c.translate(x, y); c.rotate(ang);
      const rx = s * 0.45, ry = s * 0.62;
      c.fillStyle = 'rgba(8,8,7,0.7)'; c.beginPath(); c.ellipse(-LIGHT[0] * s * 0.12, -LIGHT[1] * s * 0.12 + s * 0.1, rx, ry, 0, 0, 7); c.fill();
      const g = c.createRadialGradient(-rx * 0.3, -ry * 0.4, 0.1, 0, 0, ry);
      g.addColorStop(0, '#B5AE9C'); g.addColorStop(0.6, '#5E5B53'); g.addColorStop(1, '#2A2926');
      c.fillStyle = g; c.beginPath(); c.ellipse(0, 0, rx, ry, 0, 0, 7); c.fill();
      c.restore();
    }
    c.restore();
  }
  // cylinder (pipe, tank, barrel) along local a->b with local radius r
  cyl(a, b, r, o = {}) {
    const c = this.ctx, A = this.T(a), B = this.T(b), R = r * this.s;
    const dx = B[0] - A[0], dy = B[1] - A[1], L = Math.hypot(dx, dy);
    let n = [-dy / L, dx / L]; if (n[0] * LIGHT[0] + n[1] * LIGHT[1] < 0) n = [-n[0], -n[1]]; // n toward light
    const quad = [[A[0] + n[0] * R, A[1] + n[1] * R], [B[0] + n[0] * R, B[1] + n[1] * R], [B[0] - n[0] * R, B[1] - n[1] * R], [A[0] - n[0] * R, A[1] - n[1] * R]];
    if (o.h !== 0) this.shadow(quad, o.h ?? 1.2, 0.5);
    const base = o.color || PAL.plate;
    const g = c.createLinearGradient(A[0] + n[0] * R, A[1] + n[1] * R, A[0] - n[0] * R, A[1] - n[1] * R);
    g.addColorStop(0, mix(base, '#000000', 0.25)); g.addColorStop(0.12, mix(base, '#E8E0CC', 0.45));
    g.addColorStop(0.28, mix(base, '#E8E0CC', 0.12)); g.addColorStop(0.7, mix(base, '#000000', 0.35)); g.addColorStop(1, mix(base, '#000000', 0.7));
    c.save(); tracePoly(c, quad); c.clip();
    c.fillStyle = g; c.fillRect(Math.min(A[0], B[0]) - R * 2, Math.min(A[1], B[1]) - R * 2, Math.abs(dx) + R * 4, Math.abs(dy) + R * 4);
    c.globalCompositeOperation = 'multiply'; c.globalAlpha = 0.35;
    c.fillStyle = pattern(c, TEX.mid, this.s / 3, this.r() * 500, this.r() * 500); c.fill();
    c.globalCompositeOperation = 'source-over'; c.globalAlpha = 0.5 * this.wear;
    if (o.rust !== 0) { c.fillStyle = pattern(c, TEX.rustMask, this.s / 3, this.r() * 500, this.r() * 500); tracePoly(c, quad); c.fill(); }
    c.globalAlpha = 1;
    if (o.paint) {
      c.globalAlpha = 0.85; c.fillStyle = o.paint === 'team' ? this.team.paint : o.paint; tracePoly(c, quad); c.fill();
      c.globalAlpha = 1; c.globalCompositeOperation = 'multiply'; c.fillStyle = g; tracePoly(c, quad); c.fill(); c.globalCompositeOperation = 'source-over';
    }
    // bands / clamps
    for (const t of (o.bands || [])) {
      const cx = lerp(A[0], B[0], t), cy = lerp(A[1], B[1], t), ux = dx / L, uy = dy / L, bw = (o.bandW || 0.8) * this.s;
      c.fillStyle = 'rgba(8,8,7,0.6)';
      c.fillRect(0, 0, 0, 0);
      c.beginPath(); c.moveTo(cx + n[0] * R - ux * bw, cy + n[1] * R - uy * bw); c.lineTo(cx + n[0] * R + ux * bw, cy + n[1] * R + uy * bw);
      c.lineTo(cx - n[0] * R + ux * bw, cy - n[1] * R + uy * bw); c.lineTo(cx - n[0] * R - ux * bw, cy - n[1] * R - uy * bw); c.closePath(); c.fill();
      c.strokeStyle = 'rgba(200,194,176,0.35)'; c.lineWidth = this.lw * 0.8;
      c.beginPath(); c.moveTo(cx + n[0] * R - ux * bw, cy + n[1] * R - uy * bw); c.lineTo(cx - n[0] * R - ux * bw, cy - n[1] * R - uy * bw); c.stroke();
    }
    c.restore();
    if (o.capA !== false && o.cap) this._cap(A, R, n, o.cap);
    if (o.capB) this._cap(B, R, n, o.capB);
    return quad;
  }
  _cap([x, y], R, n, kind) {
    const c = this.ctx;
    if (kind === 'muzzle') {
      c.fillStyle = '#060606'; c.beginPath(); c.arc(x, y, R * 0.62, 0, 7); c.fill();
      c.strokeStyle = 'rgba(190,184,168,0.5)'; c.lineWidth = this.lw; c.beginPath(); c.arc(x, y, R * 0.8, Math.PI * 0.9, Math.PI * 1.7); c.stroke();
    } else {
      const g = c.createRadialGradient(x + n[0] * R * 0.4, y + n[1] * R * 0.4, 0, x, y, R);
      g.addColorStop(0, '#8E8A7E'); g.addColorStop(1, '#2C2C29'); c.fillStyle = g; c.beginPath(); c.arc(x, y, R, 0, 7); c.fill();
    }
  }
  // turret ring: circular base with bolt ring
  ring(lp, r, o = {}) {
    const c = this.ctx, [x, y] = this.T(lp), R = r * this.s;
    if (o.h !== 0) { c.save(); c.filter = `blur(${R * 0.12}px)`; c.fillStyle = 'rgba(4,5,5,0.55)'; c.beginPath(); c.arc(x - LIGHT[0] * R * 0.18, y - LIGHT[1] * R * 0.18, R, 0, 7); c.fill(); c.restore(); }
    const g = c.createRadialGradient(x + LIGHT[0] * R * 0.5, y + LIGHT[1] * R * 0.5, R * 0.1, x, y, R * 1.05);
    const base = o.color || PAL.plate;
    g.addColorStop(0, mix(base, '#E8E0CC', 0.3)); g.addColorStop(0.55, base); g.addColorStop(1, mix(base, '#000', 0.6));
    c.fillStyle = g; c.beginPath(); c.arc(x, y, R, 0, 7); c.fill();
    c.save(); c.beginPath(); c.arc(x, y, R, 0, 7); c.clip();
    c.globalCompositeOperation = 'multiply'; c.globalAlpha = 0.4; c.fillStyle = pattern(c, TEX.mid, this.s / 3, this.r() * 400, this.r() * 400); c.fill();
    c.globalCompositeOperation = 'source-over'; c.globalAlpha = 0.4 * this.wear; c.fillStyle = pattern(c, TEX.rustMask, this.s / 3, this.r() * 400, this.r() * 400); c.fill();
    c.restore(); c.globalAlpha = 1;
    // traverse groove
    c.lineWidth = this.lw * 1.2; c.strokeStyle = 'rgba(6,6,5,0.8)'; c.beginPath(); c.arc(x, y, R * 0.78, 0, 7); c.stroke();
    c.strokeStyle = 'rgba(200,194,176,0.3)'; c.lineWidth = this.lw * 0.8; c.beginPath(); c.arc(x - LIGHT[0] * this.lw, y - LIGHT[1] * this.lw, R * 0.78, Math.PI * 0.05, Math.PI * 1.05); c.stroke();
    // rim highlight
    c.strokeStyle = 'rgba(214,208,190,0.45)'; c.lineWidth = this.lw;
    const la = Math.atan2(LIGHT[1], LIGHT[0]);
    c.beginPath(); c.arc(x, y, R - this.lw / 2, la - 1.1, la + 1.1); c.stroke();
    const nb = o.bolts ?? 10;
    for (let i = 0; i < nb; i++) { const a = i / nb * Math.PI * 2 + this.rot; this.rivetScreen(x + Math.cos(a) * R * 0.89, y + Math.sin(a) * R * 0.89, Math.max(0.6, this.s * 0.5)); }
  }
  rivetScreen(x, y, R) {
    const c = this.ctx;
    c.fillStyle = 'rgba(5,5,4,0.55)'; c.beginPath(); c.arc(x - LIGHT[0] * R * 0.5, y - LIGHT[1] * R * 0.5, R, 0, 7); c.fill();
    const g = c.createRadialGradient(x + LIGHT[0] * R * 0.4, y + LIGHT[1] * R * 0.4, 0.1, x, y, R);
    g.addColorStop(0, '#B4AF9F'); g.addColorStop(1, '#2F2F2C'); c.fillStyle = g; c.beginPath(); c.arc(x, y, R, 0, 7); c.fill();
  }
  // engine nozzle: dark bell with sodium glow; plume drawn separately
  nozzle(lp, w, h, o = {}) {
    const c = this.ctx;
    const poly = rectC(lp[0] - w / 2, lp[1], w, h, [0, 0, w * 0.18, w * 0.18]);
    this.plate(poly, { mat: 'gun', rust: 0.2, h: 1 });
    const [x, y] = this.T([lp[0], lp[1] + h * 0.92]);
    const inner = this.TP(rectC(lp[0] - w * 0.36, lp[1] + h * 0.25, w * 0.72, h * 0.75, [0, 0, w * 0.1, w * 0.1]));
    tracePoly(c, inner); c.fillStyle = '#070707'; c.fill();
    if (o.glow !== false) {
      c.save(); tracePoly(c, inner); c.clip();
      const g = c.createRadialGradient(x, y, 0, x, y, w * this.s * 0.6);
      g.addColorStop(0, PAL.weld); g.addColorStop(0.35, PAL.sodium); g.addColorStop(1, 'rgba(255,120,30,0)');
      c.fillStyle = g; c.fill(); c.restore();
    }
    // heat-tint ring on nozzle lip
    const lip = this.TP([[lp[0] - w * 0.5, lp[1] + h], [lp[0] + w * 0.5, lp[1] + h]]);
    c.strokeStyle = 'rgba(90,100,140,0.35)'; c.lineWidth = this.lw * 1.5; c.beginPath(); c.moveTo(...lip[0]); c.lineTo(...lip[1]); c.stroke();
  }
  plume(lp, w, len, k = 1) {
    const c = this.ctx; c.save(); c.globalCompositeOperation = 'lighter';
    const [x, y] = this.T(lp), [ex, ey] = this.T([lp[0], lp[1] + len]);
    const W = w * this.s;
    const g = c.createLinearGradient(x, y, ex, ey);
    g.addColorStop(0, `rgba(255,214,140,${0.75 * k})`); g.addColorStop(0.25, `rgba(255,150,60,${0.35 * k})`); g.addColorStop(1, 'rgba(255,90,20,0)');
    const quad = this.TP([[lp[0] - w * 0.4, lp[1]], [lp[0] + w * 0.4, lp[1]], [lp[0] + w * 0.1, lp[1] + len], [lp[0] - w * 0.1, lp[1] + len]]);
    c.filter = `blur(${W * 0.18}px)`; c.fillStyle = g; tracePoly(c, quad); c.fill();
    c.filter = 'none';
    const rg = c.createRadialGradient(x, y, 0, x, y, W * 1.6);
    rg.addColorStop(0, `rgba(255,190,100,${0.5 * k})`); rg.addColorStop(1, 'rgba(255,120,40,0)');
    c.fillStyle = rg; c.beginPath(); c.arc(x, y, W * 1.6, 0, 7); c.fill();
    c.restore();
  }
  lamp(lp, col, r = 0.9, bloom = 6) {
    const c = this.ctx, [x, y] = this.T(lp), R = r * this.s;
    c.save(); c.globalCompositeOperation = 'lighter';
    const g = c.createRadialGradient(x, y, 0, x, y, R * bloom);
    g.addColorStop(0, hexA(col, 0.65)); g.addColorStop(0.25, hexA(col, 0.22)); g.addColorStop(1, hexA(col, 0));
    c.fillStyle = g; c.beginPath(); c.arc(x, y, R * bloom, 0, 7); c.fill(); c.restore();
    c.fillStyle = mix(col, '#FFFFFF', 0.55); c.beginPath(); c.arc(x, y, R, 0, 7); c.fill();
  }
  // vent grille (slots)
  grille(x0, y0, w, h, n, o = {}) {
    this.plate(rectC(x0, y0, w, h, Math.min(w, h) * 0.15), { mat: 'dark', rust: 0.15, h: 0, bevel: 0.6 });
    for (let i = 0; i < n; i++) {
      const yy = y0 + h * (i + 0.6) / (n + 0.2);
      this.groove([x0 + w * 0.15, yy], [x0 + w * 0.85, yy], 1.2);
    }
  }
}

// ---------- environment: the ring-dust plane ----------
function drawDustPlane(ctx, W, H, seed = 3, o = {}) {
  initTextures();
  const R = mulberry32(seed);
  ctx.fillStyle = PAL.dustDeep; ctx.fillRect(0, 0, W, H);
  // big tonal bands (the ring)
  ctx.save();
  ctx.globalAlpha = 0.9; ctx.fillStyle = pattern(ctx, TEX.big, (o.scale || 1) * 3, R() * 900, R() * 900, -28);
  ctx.globalCompositeOperation = 'soft-light'; ctx.fillRect(0, 0, W, H);
  ctx.globalCompositeOperation = 'overlay'; ctx.globalAlpha = 0.18;
  ctx.fillStyle = pattern(ctx, TEX.mid, (o.scale || 1) * 1.2, R() * 900, R() * 900); ctx.fillRect(0, 0, W, H);
  ctx.globalAlpha = 0.25;
  ctx.fillStyle = pattern(ctx, TEX.fine, (o.scale || 1) * 0.6, R() * 900, R() * 900); ctx.fillRect(0, 0, W, H);
  ctx.restore();
  // directional ring streaks
  ctx.save(); ctx.translate(W / 2, H / 2); ctx.rotate(-0.49);
  for (let i = 0; i < (o.streaks ?? 140); i++) {
    const y = (R() - 0.5) * Math.hypot(W, H), x = (R() - 0.5) * Math.hypot(W, H) * 1.2, L = 80 + R() * 600;
    const g = ctx.createLinearGradient(x, 0, x + L, 0);
    const a = 0.02 + R() * 0.05;
    g.addColorStop(0, 'rgba(120,118,100,0)'); g.addColorStop(0.5, `rgba(120,118,100,${a})`); g.addColorStop(1, 'rgba(120,118,100,0)');
    ctx.fillStyle = g; ctx.fillRect(x, y, L, 1 + R() * 3);
  }
  ctx.restore();
  // vignette warm haze from top-left (the star)
  const hg = ctx.createRadialGradient(W * 0.1, H * 0.0, 0, W * 0.1, 0, Math.hypot(W, H) * 0.9);
  hg.addColorStop(0, 'rgba(255,214,160,0.06)'); hg.addColorStop(1, 'rgba(0,0,0,0)');
  ctx.fillStyle = hg; ctx.fillRect(0, 0, W, H);
  // dust specks
  for (let i = 0; i < (o.specks ?? W * H / 900); i++) {
    const x = R() * W, y = R() * H, r = R() < 0.95 ? 0.4 + R() * 0.8 : 1 + R() * 1.6;
    ctx.fillStyle = `rgba(${150 + R() * 60},${140 + R() * 50},${120 + R() * 40},${0.08 + R() * 0.25})`;
    ctx.fillRect(x, y, r, r);
  }
}
// rock / ice chunk, shaded from top-left
function drawRock(ctx, x, y, r, seed, o = {}) {
  initTextures();
  const R = mulberry32(seed), n = 9 + Math.floor(R() * 5), pts = [];
  for (let i = 0; i < n; i++) { const a = i / n * Math.PI * 2 + R() * 0.3, rr = r * (0.72 + R() * 0.38); pts.push([x + Math.cos(a) * rr, y + Math.sin(a) * rr * (o.squash || 0.9)]); }
  // shadow
  ctx.save(); ctx.filter = `blur(${r * 0.15}px)`; ctx.fillStyle = 'rgba(3,4,4,0.6)';
  const sh = r * (o.h || 0.35);
  tracePoly(ctx, pts.map(([a, b]) => [a - LIGHT[0] * sh, b - LIGHT[1] * sh])); ctx.fill(); ctx.restore();
  ctx.save(); tracePoly(ctx, pts); ctx.clip();
  const base = o.color || '#3B3833';
  const g = ctx.createRadialGradient(x + LIGHT[0] * r * 0.5, y + LIGHT[1] * r * 0.5, r * 0.05, x, y, r * 1.2);
  g.addColorStop(0, mix(base, '#E0D2B8', 0.35)); g.addColorStop(0.5, base); g.addColorStop(1, mix(base, '#000', 0.75));
  ctx.fillStyle = g; ctx.fillRect(x - r * 1.5, y - r * 1.5, r * 3, r * 3);
  ctx.globalCompositeOperation = 'multiply'; ctx.globalAlpha = 0.6;
  ctx.fillStyle = pattern(ctx, TEX.mid, r / 60, R() * 500, R() * 500); ctx.fillRect(x - r * 1.5, y - r * 1.5, r * 3, r * 3);
  ctx.globalCompositeOperation = 'overlay'; ctx.globalAlpha = 0.5;
  ctx.fillStyle = pattern(ctx, TEX.fine, r / 90, R() * 500, R() * 500); ctx.fillRect(x - r * 1.5, y - r * 1.5, r * 3, r * 3);
  ctx.globalCompositeOperation = 'source-over'; ctx.globalAlpha = 1;
  // facets: a few lit ridges
  for (let i = 0; i < 3; i++) {
    const a = R() * 7, b = a + 0.8 + R();
    ctx.strokeStyle = 'rgba(220,205,180,0.10)'; ctx.lineWidth = Math.max(0.6, r * 0.03);
    ctx.beginPath(); ctx.moveTo(x + Math.cos(a) * r * 0.2, y + Math.sin(a) * r * 0.2); ctx.lineTo(x + Math.cos(b) * r * 0.8, y + Math.sin(b) * r * 0.8); ctx.stroke();
  }
  // craters
  for (let i = 0; i < Math.round(r / 12); i++) {
    const cx = x + (R() - 0.5) * r, cy = y + (R() - 0.5) * r, cr = r * (0.06 + R() * 0.12);
    ctx.fillStyle = 'rgba(0,0,0,0.35)'; ctx.beginPath(); ctx.arc(cx, cy, cr, 0, 7); ctx.fill();
    ctx.strokeStyle = 'rgba(220,205,180,0.15)'; ctx.lineWidth = Math.max(0.5, cr * 0.25);
    ctx.beginPath(); ctx.arc(cx, cy, cr, Math.PI * 0.1, Math.PI * 0.9); ctx.stroke();
  }
  ctx.restore();
  // rim light top-left
  ctx.save(); tracePoly(ctx, pts); ctx.clip();
  ctx.strokeStyle = 'rgba(235,220,190,0.22)'; ctx.lineWidth = Math.max(1, r * 0.05);
  ctx.translate(-LIGHT[0] * -r * 0.02, -LIGHT[1] * -r * 0.02); tracePoly(ctx, pts); ctx.stroke(); ctx.restore();
}
// floating scrap fragment (bent plate) for debris fields
function drawScrap(ctx, x, y, size, seed, rot) {
  const P = new Painter(ctx, { x, y, rot, scale: size / 10, seed, wear: 0.9, team: 'blue' });
  const R = mulberry32(seed + 7);
  const pts = []; const n = 4 + Math.floor(R() * 3);
  for (let i = 0; i < n; i++) { const a = i / n * Math.PI * 2 + R() * 0.6; const rr = 3 + R() * 4; pts.push([Math.cos(a) * rr, Math.sin(a) * rr * 0.6]); }
  P.plate(pts, { mat: R() < 0.5 ? 'steel' : 'gun', rust: 0.9, h: 3 + R() * 4, shadowA: 0.4, paint: R() < 0.15 ? PAL.hazard : null });
  if (R() < 0.5) P.rivet([pts[0][0] * 0.6, pts[0][1] * 0.6], 0.5);
}

// HiDPI canvas helper
function hiCanvas(el, w, h) {
  const d = window.devicePixelRatio || 1;
  el.width = Math.round(w * d); el.height = Math.round(h * d); el.style.width = w + 'px'; el.style.height = h + 'px';
  const ctx = el.getContext('2d'); ctx.scale(d, d); return ctx;
}
