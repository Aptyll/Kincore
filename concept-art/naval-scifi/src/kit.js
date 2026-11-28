// KINCORE / Naval Line concept-art kit.
// Every image in this folder is drawn with these functions so that the style
// rules in STYLE_GUIDE.md are enforced by code, not by eye.
// Conventions: heading 0 = north (up), positive = clockwise. Ship local space
// has the bow at -y. One local unit = one CSS pixel at scale 1.

const PAL = {
  void: '#05080D', deep: '#0A111C', plot: '#0F1A28', grid: '#16243A', gridMajor: '#22374F',
  h0: '#141A22', h1: '#2C3642', h2: '#424E5C', h3: '#5D6A7A', h4: '#8794A4', h5: '#CAD3DD',
  rock0: '#1A1817', rock1: '#2B2725', rock2: '#433D39', rock3: '#625A53',
  blueDeep: '#12407A', blue: '#2F8CFF', blueGlow: '#8CC8FF',
  redDeep: '#7A1A16', red: '#FF4B3A', redGlow: '#FFB09E',
  amber: '#F2B23A', amberDeep: '#8A5A12',
  white: '#EEF3F8', window: '#CFE6FF', hp: '#5BD48A', cap: '#5EC8E5',
  panel: '#0B121C', panelEdge: '#2A3B50', text: '#E6EDF5', muted: '#7F92A8',
};
const TEAM = {
  blue: { deep: PAL.blueDeep, core: PAL.blue, glow: PAL.blueGlow, dashed: false },
  red: { deep: PAL.redDeep, core: PAL.red, glow: PAL.redGlow, dashed: true },
};
// Direction TO the key light, in world space: upper-left, fixed for the whole game.
const LIGHT = norm({ x: -0.6, y: -0.8 });
// World-space shadow direction (away from light), as a fraction of object size.
const SHADOW_DIR = { x: 0.6, y: 0.8 };

function norm(v) { const l = Math.hypot(v.x, v.y) || 1; return { x: v.x / l, y: v.y / l }; }
function rot(p, a) { const c = Math.cos(a), s = Math.sin(a); return { x: p.x * c - p.y * s, y: p.x * s + p.y * c }; }
function hex2rgb(h) { const n = parseInt(h.slice(1), 16); return [(n >> 16) & 255, (n >> 8) & 255, n & 255]; }
function rgba(h, a) { const [r, g, b] = hex2rgb(h); return `rgba(${r},${g},${b},${a})`; }
function mix(a, b, t) {
  const A = hex2rgb(a), B = hex2rgb(b);
  const c = A.map((v, i) => Math.round(v + (B[i] - v) * t));
  return '#' + c.map(v => v.toString(16).padStart(2, '0')).join('');
}
function rng(seed) {
  let s = seed >>> 0;
  return () => { s += 0x6D2B79F5; let t = s; t = Math.imul(t ^ (t >>> 15), t | 1); t ^= t + Math.imul(t ^ (t >>> 7), t | 61); return ((t ^ (t >>> 14)) >>> 0) / 4294967296; };
}
function path(ctx, pts) { ctx.beginPath(); pts.forEach((p, i) => i ? ctx.lineTo(p[0], p[1]) : ctx.moveTo(p[0], p[1])); ctx.closePath(); }
// Right half (x >= 0) from bow to stern -> full symmetric polygon.
function mirror(half) {
  const out = half.map(p => [p[0], p[1]]);
  for (let i = half.length - 1; i >= 0; i--) { if (half[i][0] !== 0) out.push([-half[i][0], half[i][1]]); }
  return out;
}
// Rectangle with 45-degree chamfers (rule: corners are cut, never rounded).
function chamferRect(cx, cy, w, h, c) {
  const x0 = cx - w / 2, x1 = cx + w / 2, y0 = cy - h / 2, y1 = cy + h / 2;
  c = Math.min(c, w / 2, h / 2);
  return [[x0 + c, y0], [x1 - c, y0], [x1, y0 + c], [x1, y1 - c], [x1 - c, y1], [x0 + c, y1], [x0, y1 - c], [x0, y0 + c]];
}
// UI panel: only top-left and bottom-right corners cut.
function panelPts(x, y, w, h, c) { return [[x + c, y], [x + w, y], [x + w, y + h - c], [x + w - c, y + h], [x, y + h], [x, y + c]]; }
function centroid(pts) { let x = 0, y = 0; pts.forEach(p => { x += p[0]; y += p[1]; }); return { x: x / pts.length, y: y / pts.length }; }

// Edge rule: edges facing the light get a 1px H5 highlight, edges facing away a 1px H0 line.
// worldAngle = total rotation of the local frame, so lighting stays fixed in world space.
function litEdges(ctx, pts, worldAngle, lw, strength = 1) {
  const c = centroid(pts);
  ctx.save(); path(ctx, pts); ctx.clip();
  ctx.lineWidth = lw * 2; ctx.lineCap = 'butt';
  for (let i = 0; i < pts.length; i++) {
    const a = pts[i], b = pts[(i + 1) % pts.length];
    const dx = b[0] - a[0], dy = b[1] - a[1];
    let n = norm({ x: dy, y: -dx });
    const mx = (a[0] + b[0]) / 2 - c.x, my = (a[1] + b[1]) / 2 - c.y;
    if (n.x * mx + n.y * my < 0) n = { x: -n.x, y: -n.y };
    const wn = rot(n, worldAngle);
    const d = wn.x * LIGHT.x + wn.y * LIGHT.y;
    if (d > 0.12) ctx.strokeStyle = rgba(PAL.h5, (0.15 + 0.7 * d) * strength);
    else if (d < -0.12) ctx.strokeStyle = rgba(PAL.h0, (0.35 + 0.55 * -d) * strength);
    else continue;
    ctx.beginPath(); ctx.moveTo(a[0], a[1]); ctx.lineTo(b[0], b[1]); ctx.stroke();
  }
  ctx.restore();
}
// Flat fill tinted by facing: a light gradient across the shape along the light direction.
function litFill(ctx, pts, worldAngle, base, span, lift = 0.10) {
  const L = rot(LIGHT, -worldAngle);
  const c = centroid(pts);
  const g = ctx.createLinearGradient(c.x + L.x * span, c.y + L.y * span, c.x - L.x * span, c.y - L.y * span);
  g.addColorStop(0, mix(base, PAL.h5, lift)); g.addColorStop(1, mix(base, PAL.h0, lift * 1.4));
  ctx.fillStyle = g; path(ctx, pts); ctx.fill();
}
function localShadowOffset(dist, worldAngle) { const o = rot({ x: SHADOW_DIR.x * dist, y: SHADOW_DIR.y * dist }, -worldAngle); return o; }

function glowDot(ctx, x, y, r, color, a = 1) {
  ctx.save(); ctx.globalCompositeOperation = 'lighter';
  const g = ctx.createRadialGradient(x, y, 0, x, y, r);
  g.addColorStop(0, rgba(color, a)); g.addColorStop(0.25, rgba(color, a * 0.45)); g.addColorStop(1, rgba(color, 0));
  ctx.fillStyle = g; ctx.beginPath(); ctx.arc(x, y, r, 0, Math.PI * 2); ctx.fill(); ctx.restore();
}

// ---------------------------------------------------------------- turrets
function drawTurret(ctx, t, worldAngle, lw) {
  const r = t.r;
  // Barbette: the circle is the rotating ring (rule: circles rotate, rectangles do not).
  ctx.fillStyle = PAL.h0; ctx.beginPath(); ctx.arc(0, 0, r * 1.05, 0, Math.PI * 2); ctx.fill();
  ctx.strokeStyle = rgba(PAL.h4, 0.35); ctx.lineWidth = lw; ctx.beginPath(); ctx.arc(0, 0, r * 1.05, 0, Math.PI * 2); ctx.stroke();
  const a = worldAngle;
  // Barrels
  const n = t.n, sp = t.spacing || r * 0.46, bw = t.bw || r * 0.2, len = t.len;
  for (let i = 0; i < n; i++) {
    const x = (i - (n - 1) / 2) * sp;
    const y0 = -r * 0.55, y1 = y0 - len;
    // shadow of barrel on deck
    const so = localShadowOffset(r * 0.28, a);
    ctx.fillStyle = 'rgba(0,0,0,0.35)'; ctx.fillRect(x - bw / 2 + so.x, y1 + so.y, bw, len);
    const bar = [[x - bw / 2, y0], [x + bw / 2, y0], [x + bw / 2 * 0.85, y1], [x - bw / 2 * 0.85, y1]];
    litFill(ctx, bar, a, PAL.h3, bw, 0.2); litEdges(ctx, bar, a, lw * 0.8);
    // reinforcing band and muzzle brake
    ctx.fillStyle = PAL.h2; ctx.fillRect(x - bw * 0.55, y0 - len * 0.45, bw * 1.1, len * 0.05);
    const mz = chamferRect(x, y1 + len * 0.04, bw * 1.35, len * 0.09, bw * 0.2);
    litFill(ctx, mz, a, PAL.h4, bw, 0.2); litEdges(ctx, mz, a, lw * 0.8);
    ctx.fillStyle = PAL.h0; ctx.fillRect(x - bw * 0.22, y1 - len * 0.005, bw * 0.44, len * 0.02);
  }
  // Mantlet
  const mt = chamferRect(0, -r * 0.62, (n - 1) * sp + bw * 2.2, r * 0.3, r * 0.08);
  ctx.fillStyle = PAL.h1; path(ctx, mt); ctx.fill(); litEdges(ctx, mt, a, lw);
  // Housing: faceted, flat face forward, cut rear
  const H = [[-r * 0.58, -r * 0.82], [r * 0.58, -r * 0.82], [r * 0.92, -r * 0.42], [r * 0.95, r * 0.38], [r * 0.62, r * 0.86], [-r * 0.62, r * 0.86], [-r * 0.95, r * 0.38], [-r * 0.92, -r * 0.42]];
  const so = localShadowOffset(r * 0.18, a);
  ctx.save(); ctx.translate(so.x, so.y); ctx.fillStyle = 'rgba(0,0,0,0.4)'; path(ctx, H); ctx.fill(); ctx.restore();
  litFill(ctx, H, a, PAL.h3, r, 0.18); litEdges(ctx, H, a, lw);
  // Roof plate seam + inset roof
  const roof = [[-r * 0.45, -r * 0.6], [r * 0.45, -r * 0.6], [r * 0.7, -r * 0.3], [r * 0.72, r * 0.3], [r * 0.48, r * 0.62], [-r * 0.48, r * 0.62], [-r * 0.72, r * 0.3], [-r * 0.7, -r * 0.3]];
  litFill(ctx, roof, a, mix(PAL.h3, PAL.h4, 0.25), r, 0.12);
  ctx.save(); ctx.lineWidth = lw; ctx.strokeStyle = rgba(PAL.h0, 0.55); path(ctx, roof); ctx.stroke(); ctx.restore();
  // Glacis seam: the sloped front plate
  ctx.strokeStyle = rgba(PAL.h0, 0.65); ctx.lineWidth = lw; ctx.beginPath(); ctx.moveTo(-r * 0.6, -r * 0.5); ctx.lineTo(r * 0.6, -r * 0.5); ctx.stroke();
  ctx.strokeStyle = rgba(PAL.h5, 0.25); ctx.beginPath(); ctx.moveTo(-r * 0.6, -r * 0.5 + lw); ctx.lineTo(r * 0.6, -r * 0.5 + lw); ctx.stroke();
  // Rangefinder "ears" across the rear
  ctx.fillStyle = PAL.h1; ctx.fillRect(-r * 1.12, r * 0.4, r * 2.24, r * 0.15);
  ctx.fillStyle = PAL.h4; ctx.fillRect(-r * 1.16, r * 0.38, r * 0.14, r * 0.19); ctx.fillRect(r * 1.02, r * 0.38, r * 0.14, r * 0.19);
  ctx.fillStyle = rgba(PAL.window, 0.75); ctx.fillRect(-r * 1.15, r * 0.36, r * 0.12, r * 0.04); ctx.fillRect(r * 1.03, r * 0.36, r * 0.12, r * 0.04);
  // Commander cupola (round: it rotates) offset to port, hatch to starboard at a different station
  ctx.fillStyle = PAL.h2; ctx.beginPath(); ctx.arc(-r * 0.4, -r * 0.2, r * 0.15, 0, Math.PI * 2); ctx.fill();
  ctx.strokeStyle = rgba(PAL.h5, 0.5); ctx.lineWidth = lw; ctx.beginPath(); ctx.arc(-r * 0.4, -r * 0.2, r * 0.15, Math.PI, Math.PI * 1.75); ctx.stroke();
  ctx.fillStyle = rgba(PAL.window, 0.6); ctx.fillRect(-r * 0.47, -r * 0.33, r * 0.14, r * 0.035);
  const hatch = chamferRect(r * 0.38, r * 0.06, r * 0.22, r * 0.2, r * 0.05);
  ctx.fillStyle = PAL.h2; path(ctx, hatch); ctx.fill(); litEdges(ctx, hatch, a, lw);
  ctx.fillStyle = rgba(PAL.h0, 0.7);
  for (let i = 0; i < 3; i++) ctx.fillRect(-r * 0.12 + i * r * 0.13, r * 0.1, r * 0.07, r * 0.16);
  ctx.fillStyle = rgba(PAL.h0, 0.5); ctx.fillRect(-r * 0.3, r * 0.68, r * 0.6, r * 0.05);
}

// ---------------------------------------------------------------- ships
// opts: {x,y,angle,scale,team,aim:{x,y}|null,number,lw,plume:0..1,time}
function drawShip(ctx, spec, o) {
  const s = o.scale || 1, A = o.angle || 0, team = TEAM[o.team || 'blue'];
  const lw = (o.lw || 1) / s;
  const L = spec.L, hull = mirror(spec.hull);
  const R = rng(spec.seed || 7);
  ctx.save();
  // 1. shadow on the tactical plane (world-space offset)
  if (!o.noShadow) {
  ctx.save();
  ctx.translate(o.x + SHADOW_DIR.x * L * 0.07 * s, o.y + SHADOW_DIR.y * L * 0.07 * s);
  ctx.rotate(A); ctx.scale(s, s);
  ctx.filter = `blur(${Math.max(2, 5 * s)}px)`; ctx.fillStyle = 'rgba(0,0,0,0.55)'; path(ctx, hull); ctx.fill();
  ctx.restore();
  }

  ctx.translate(o.x, o.y); ctx.rotate(A); ctx.scale(s, s);
  // 2. engine plumes (additive, under hull)
  const plume = o.plume === undefined ? 0.7 : o.plume;
  if (spec.engines && plume > 0) {
    const e = spec.engines;
    ctx.save(); ctx.globalCompositeOperation = 'lighter';
    e.xs.forEach(x => {
      const y0 = e.y + e.h * 0.5, pl = e.h * 5 * plume + L * 0.12;
      let g = ctx.createLinearGradient(0, y0, 0, y0 + pl * 1.6);
      g.addColorStop(0, rgba(team.core, 0.38)); g.addColorStop(1, rgba(team.core, 0));
      ctx.fillStyle = g; path(ctx, [[x - e.w * 0.9, y0], [x + e.w * 0.9, y0], [x + e.w * 0.4, y0 + pl * 1.6], [x - e.w * 0.4, y0 + pl * 1.6]]); ctx.fill();
      g = ctx.createLinearGradient(0, y0, 0, y0 + pl);
      g.addColorStop(0, rgba('#FFFFFF', 0.95)); g.addColorStop(0.12, rgba(team.glow, 0.9)); g.addColorStop(0.5, rgba(team.core, 0.45)); g.addColorStop(1, rgba(team.core, 0));
      ctx.fillStyle = g; path(ctx, [[x - e.w * 0.38, y0], [x + e.w * 0.38, y0], [x + e.w * 0.08, y0 + pl], [x - e.w * 0.08, y0 + pl]]); ctx.fill();
    });
    ctx.restore();
  }
  // 3. hull: armor belt (H1) then inset deck (H2)
  litFill(ctx, hull, A, PAL.h1, spec.B, 0.16);
  const deck = hull.map(p => [p[0] * spec.deckK, p[1] * 0.975 + (p[1] < 0 ? L * 0.012 : -L * 0.004)]);
  ctx.save(); path(ctx, deck); ctx.clip();
  litFill(ctx, deck, A, PAL.h2, spec.B, 0.12);
  // plating: transverse seams, staggered longitudinal seams, raised plates
  { // plate tone variation: a few panels a step lighter or darker so the deck is not a flat sheet
    const rr = rng((spec.seed || 7) * 13), st = L / (spec.rows || 14);
    for (let i = 0; i < (spec.rows || 14); i++) for (let j = -2; j < 2; j++) {
      const v = rr(); if (v > 0.3) continue;
      ctx.fillStyle = v < 0.15 ? rgba(PAL.h5, 0.045) : rgba(PAL.h0, 0.12);
      ctx.fillRect(j * spec.B * 0.25, -L / 2 + i * st, spec.B * 0.25, st);
    }
  }
  ctx.lineWidth = lw; ctx.strokeStyle = rgba(PAL.h0, 0.45);
  const rows = spec.rows || 14, top = -L / 2, step = L / rows;
  for (let i = 1; i < rows; i++) {
    const y = top + i * step;
    ctx.beginPath(); ctx.moveTo(-spec.B, y); ctx.lineTo(spec.B, y); ctx.stroke();
    const off = (i % 2 ? 0.28 : 0.52) * spec.B * 0.5;
    ctx.beginPath(); ctx.moveTo(off, y); ctx.lineTo(off, y + step); ctx.moveTo(-off, y); ctx.lineTo(-off, y + step); ctx.stroke();
  }
  ctx.strokeStyle = rgba(PAL.h0, 0.6); ctx.beginPath(); ctx.moveTo(0, -L * 0.48); ctx.lineTo(0, L * 0.5); ctx.stroke();
  (spec.plates || []).forEach(p => {
    [1, -1].forEach(m => {
      if (m === -1 && p.x === 0) return;
      const pts = chamferRect(p.x * m, p.y, p.w, p.h, Math.min(p.w, p.h) * 0.18);
      litFill(ctx, pts, A, PAL.h3, p.w, 0.12); litEdges(ctx, pts, A, lw, 0.9);
    });
  });
  // vents and hatches (seeded so every hull of a class is identical)
  (spec.vents || []).forEach(v => {
    [1, -1].forEach(m => {
      ctx.fillStyle = rgba(PAL.h0, 0.75);
      for (let i = 0; i < v.n; i++) ctx.fillRect(v.x * m - v.w / 2, v.y + i * v.h * 1.9, v.w, v.h);
    });
  });
  // painted deck markings (white, 18%)
  ctx.strokeStyle = rgba(PAL.white, 0.16); ctx.lineWidth = lw * 1.2; ctx.setLineDash([3, 3]);
  (spec.turrets || []).forEach(t => { if (t.arc === false) return; const f = t.rest ? 1 : -1; ctx.beginPath(); ctx.arc(0, t.y, t.r * 1.55, f < 0 ? Math.PI * 1.15 : Math.PI * 0.15, f < 0 ? Math.PI * 1.85 : Math.PI * 0.85); ctx.stroke(); });
  ctx.setLineDash([]);
  if (spec.hazard) { // hazard hatching at the bow hard point
    const h = spec.hazard; ctx.save(); ctx.beginPath(); ctx.rect(-h.w / 2, h.y, h.w, h.h); ctx.clip();
    ctx.strokeStyle = rgba(PAL.white, 0.22); ctx.lineWidth = h.h * 0.22;
    for (let x = -h.w; x < h.w; x += h.h * 0.6) { ctx.beginPath(); ctx.moveTo(x, h.y + h.h); ctx.lineTo(x + h.h, h.y); ctx.stroke(); }
    ctx.restore();
  }
  if (o.number && spec.numberY !== undefined) {
    ctx.fillStyle = rgba(team.glow, 0.5); ctx.font = `700 ${spec.numberSize || L * 0.07}px 'Chakra Petch'`;
    ctx.textAlign = 'center'; ctx.textBaseline = 'middle'; ctx.fillText(o.number, 0, spec.numberY);
  }
  ctx.restore(); // deck clip
  litEdges(ctx, deck, A, lw, 0.7);
  litEdges(ctx, hull, A, lw, 1);
  // 4. team stripe on the armor belt (blue solid, red dashed: readable in grayscale)
  const stripes = spec.stripes || (spec.stripe ? [spec.stripe] : []);
  if (stripes.length) {
    ctx.save(); ctx.strokeStyle = team.core; ctx.lineWidth = spec.stripeW || 1.5;
    ctx.shadowColor = team.core; ctx.shadowBlur = 2.5 * s;
    if (team.dashed) ctx.setLineDash([L * 0.04, L * 0.02]);
    stripes.forEach(([y0, y1, x]) => [1, -1].forEach(m => { ctx.beginPath(); ctx.moveTo(x * m, y0); ctx.lineTo(x * m, y1); ctx.stroke(); }));
    ctx.restore();
  }
  // 5. class-specific deck features
  if (spec.extra) spec.extra(ctx, { A, lw, s, team, L, o, R });
  // 6. secondary mounts
  (spec.secondaries || []).forEach(t => {
    [1, -1].forEach(m => {
      ctx.save(); ctx.translate(t.x * m, t.y); const ra = (t.rot || 0) * m + (m < 0 ? 0 : 0);
      ctx.rotate(m * (t.side ? Math.PI / 2 * 0.7 : 0)); drawTurret(ctx, { r: t.r, n: t.n || 2, len: t.r * 1.7, bw: t.r * 0.24, spacing: t.r * 0.55 }, A + m * (t.side ? Math.PI / 2 * 0.7 : 0), lw); ctx.restore();
    });
  });
  // 6b. point-defense mounts: tiny, round (they rotate), single barrel outboard
  (spec.pd || []).forEach(p => [1, -1].forEach(m => {
    const x = p[0] * m, y = p[1];
    ctx.fillStyle = PAL.h1; ctx.beginPath(); ctx.arc(x, y, 2.1, 0, Math.PI * 2); ctx.fill();
    ctx.strokeStyle = rgba(PAL.h5, 0.45); ctx.lineWidth = lw; ctx.beginPath(); ctx.arc(x, y, 2.1, Math.PI, Math.PI * 1.6); ctx.stroke();
    ctx.fillStyle = PAL.h4; ctx.save(); ctx.translate(x, y); ctx.rotate(m * (p[2] || 0.9)); ctx.fillRect(-0.45, -5, 0.9, 4); ctx.restore();
    ctx.fillStyle = PAL.h3; ctx.beginPath(); ctx.arc(x, y, 1.1, 0, Math.PI * 2); ctx.fill();
  }));
  // 6c. bollards / hard points along the deck edge
  (spec.bollards || []).forEach(p => [1, -1].forEach(m => { ctx.fillStyle = PAL.h4; ctx.fillRect(p[0] * m - 0.9, p[1] - 0.9, 1.8, 1.8); ctx.fillStyle = PAL.h0; ctx.fillRect(p[0] * m - 0.9 + 0.6, p[1] - 0.3, 1.2, 1.2); }));
  // 7. superstructure tiers with contact shadows
  (spec.supers || []).forEach(su => {
    su.tiers.forEach((t, i) => {
      const lv = t.lv === undefined ? i : t.lv;
      const cy = su.y + (t.dy || 0), cx = t.x || 0;
      const pts = chamferRect(cx, cy, t.w, t.h, Math.min(t.w, t.h) * 0.22);
      const so = localShadowOffset(2.5 + lv * 1.6, A);
      ctx.save(); ctx.translate(so.x, so.y); ctx.fillStyle = 'rgba(0,0,0,0.42)'; path(ctx, pts); ctx.fill(); ctx.restore();
      if (t.funnel) { // heat exchanger: dark grille, never emissive
        litFill(ctx, pts, A, PAL.h2, t.w, 0.15); litEdges(ctx, pts, A, lw);
        const inner = chamferRect(cx, cy, t.w - 3, t.h - 3, 1); ctx.fillStyle = PAL.h0; path(ctx, inner); ctx.fill();
        ctx.fillStyle = rgba(PAL.h3, 0.8); for (let k = 1; k < 6; k++) ctx.fillRect(cx - t.w / 2 + 1.5, cy - t.h / 2 + 1.5 + k * (t.h - 3) / 6, t.w - 3, 0.7);
        return;
      }
      litFill(ctx, pts, A, mix(PAL.h3, PAL.h4, Math.min(1, lv * 0.34)), t.w, 0.12); litEdges(ctx, pts, A, lw);
      if (t.windows) { // bridge glazing on the forward face
        const wy = cy - t.h / 2 + 1.5;
        const n = Math.max(3, Math.floor(t.w / 2.6)), ww = (t.w - 4) / n;
        for (let k = 0; k < n; k++) { ctx.fillStyle = rgba(PAL.window, 0.9); ctx.fillRect(cx - t.w / 2 + 2 + k * ww, wy, ww - 0.7, 1.2); }
        glowDot(ctx, cx, wy + 0.6, t.w * 0.4, PAL.window, 0.1);
      }
      if (t.ports) { // side scuttles along the deckhouse
        ctx.fillStyle = rgba(PAL.window, 0.5);
        for (let k = 0; k < t.ports; k++) { const y = cy - t.h / 2 + 4 + k * (t.h - 8) / Math.max(1, t.ports - 1); ctx.fillRect(cx - t.w / 2 + 1.2, y, 0.9, 1.4); ctx.fillRect(cx + t.w / 2 - 2.1, y, 0.9, 1.4); }
      }
      if (t.lockers) { ctx.fillStyle = rgba(PAL.h0, 0.6); for (let k = 0; k < t.lockers; k++) ctx.fillRect(cx - t.w / 2 + 2.5 + k * 3.2, cy + t.h / 2 - 3.2, 2.2, 1.6); }
    });
    if (su.radar) { // rotating radar: round base, flat array
      const rd = su.radar; ctx.fillStyle = PAL.h1; ctx.beginPath(); ctx.arc(0, rd.y, rd.r * 0.75, 0, Math.PI * 2); ctx.fill();
      ctx.strokeStyle = rgba(PAL.h5, 0.4); ctx.lineWidth = lw; ctx.stroke();
      ctx.save(); ctx.translate(0, rd.y); ctx.rotate(rd.a || 0.6); const bar = chamferRect(0, 0, rd.r * 3.4, rd.r * 0.38, rd.r * 0.1);
      litFill(ctx, bar, A + (rd.a || 0.6), PAL.h4, rd.r, 0.2); litEdges(ctx, bar, A + (rd.a || 0.6), lw); ctx.restore();
    }
    (su.masts || []).forEach(m => { ctx.strokeStyle = rgba(PAL.h4, 0.9); ctx.lineWidth = lw * 1.4; ctx.beginPath(); ctx.moveTo(m[0], m[1]); ctx.lineTo(m[2], m[3]); ctx.stroke(); });
  });
  // 8. main turrets, listed aft-to-fore within each group so superfiring guns overlap correctly
  (spec.turrets || []).forEach(t => {
    let la = t.rest || 0;
    if (o.aim && t.aim !== false) {
      const wp = rot({ x: 0, y: t.y * s }, A); const wx = o.x + wp.x, wy = o.y + wp.y;
      la = Math.atan2(o.aim.x - wx, -(o.aim.y - wy)) - A;
    }
    ctx.save(); ctx.translate(0, t.y); ctx.rotate(la); drawTurret(ctx, t, A + la, lw); ctx.restore();
  });
  // 9. engine nozzles
  if (spec.engines) {
    const e = spec.engines;
    e.xs.forEach(x => {
      const pts = chamferRect(x, e.y, e.w, e.h, e.w * 0.18);
      litFill(ctx, pts, A, PAL.h1, e.w, 0.2); litEdges(ctx, pts, A, lw);
      ctx.fillStyle = PAL.h0; ctx.fillRect(x - e.w * 0.36, e.y + e.h * 0.1, e.w * 0.72, e.h * 0.42);
      ctx.save(); ctx.globalCompositeOperation = 'lighter'; ctx.fillStyle = rgba(team.glow, 0.95);
      ctx.fillRect(x - e.w * 0.3, e.y + e.h * 0.36, e.w * 0.6, e.h * 0.16); ctx.restore();
      glowDot(ctx, x, e.y + e.h * 0.55, e.w * 1.2, team.core, 0.6 * plume + 0.2);
    });
  }
  // 10. nav lights (white only, team colour is never used for lights)
  (spec.lights || []).forEach(p => { glowDot(ctx, p[0], p[1], 4, PAL.white, 0.9); glowDot(ctx, -p[0], p[1], 4, PAL.white, 0.9); });
  ctx.restore();
}

// ---------------------------------------------------------------- ship classes
const SHIPS = {};
SHIPS.bastion = { // Battleship / tank
  name: 'BASTION', cls: 'Battleship', role: 'Vanguard', code: 'BB', seed: 11,
  L: 210, B: 60, deckK: 0.8, rows: 16,
  hull: [[0, -105], [6, -94], [20, -66], [26, -46], [26, -30], [30, -26], [30, 42], [26, 46], [26, 66], [21, 86], [16, 96], [0, 96]],
  stripes: [[-20, 38, 27.6]], stripeW: 1.7,
  plates: [{ x: 16, y: -56, w: 5, h: 14 }, { x: 0, y: 76, w: 12, h: 6 }],
  vents: [{ x: 16, y: 38, w: 4, h: 1.1, n: 4 }],
  hazard: { y: -100, h: 3.5, w: 5 }, numberY: -84, numberSize: 8,
  secondaries: [{ x: 22, y: -16, r: 4.4 }, { x: 22, y: 8, r: 4.4 }, { x: 22, y: 32, r: 4.4 }],
  pd: [[23, -38], [22, 54], [19, 74]], bollards: [[21, -58], [21, 82]],
  supers: [{ y: 4, tiers: [
    { w: 30, h: 60, lv: 0, ports: 6 }, { w: 24, h: 42, dy: -6, lv: 1, lockers: 4 }, { w: 32, h: 4.5, dy: -21, lv: 2 },
    { w: 16, h: 15, dy: -18, lv: 2, windows: true }, { w: 9, h: 13, dy: 13, lv: 2, funnel: true }],
    radar: { y: 1, r: 4.2, a: 0.9 }, masts: [[-5, -4, 5, -4]] }],
  turrets: [
    { y: -66, r: 11, n: 3, len: 20, bw: 3, spacing: 5.2 },
    { y: -42, r: 12.5, n: 3, len: 28, bw: 3.3, spacing: 5.6 },
    { y: 56, r: 11.5, n: 3, len: 24, bw: 3.1, spacing: 5.4, rest: Math.PI },
  ],
  engines: { y: 92, xs: [-12, -4, 4, 12], w: 7, h: 9 },
  lights: [[21, -64]],
  stats: { armor: 5, speed: 1, range: 3, firepower: 4 },
};
SHIPS.warden = { // Cruiser / bruiser
  name: 'WARDEN', cls: 'Heavy Cruiser', role: 'Bruiser', code: 'CA', seed: 23,
  L: 180, B: 46, deckK: 0.8, rows: 14,
  hull: [[0, -90], [5, -80], [16, -56], [21, -40], [21, -26], [23, -22], [23, 40], [21, 44], [21, 58], [17, 74], [13, 83], [0, 83]],
  stripes: [[-18, 36, 21.2]],
  plates: [{ x: 13, y: -46, w: 4, h: 10 }],
  vents: [{ x: 12.5, y: 32, w: 3.5, h: 1.1, n: 4 }],
  hazard: { y: -86, h: 3, w: 4 }, numberY: -71, numberSize: 7,
  secondaries: [{ x: 17, y: -10, r: 3.8 }, { x: 17, y: 24, r: 3.8 }],
  pd: [[19, -30], [18, 52]], bollards: [[17, -50], [16, 70]],
  supers: [{ y: 6, tiers: [
    { w: 22, h: 46, lv: 0, ports: 4 }, { w: 17, h: 30, dy: -5, lv: 1, lockers: 3 }, { w: 24, h: 4, dy: -16, lv: 2 },
    { w: 12, h: 12, dy: -13, lv: 2, windows: true }, { w: 7, h: 10, dy: 13, lv: 2, funnel: true }],
    radar: { y: 2, r: 3.2, a: -0.5 } }],
  turrets: [
    { y: -54, r: 9, n: 2, len: 18, bw: 2.8, spacing: 5 },
    { y: -34, r: 9.5, n: 2, len: 22, bw: 2.9, spacing: 5.2 },
    { y: 47, r: 9, n: 2, len: 20, bw: 2.8, spacing: 5, rest: Math.PI },
  ],
  engines: { y: 79, xs: [-8, 0, 8], w: 6.5, h: 8 },
  lights: [[17, -52]],
  stats: { armor: 4, speed: 3, range: 3, firepower: 3 },
};
SHIPS.kestrel = { // Destroyer / assassin
  name: 'KESTREL', cls: 'Destroyer', role: 'Striker', code: 'DD', seed: 37,
  L: 158, B: 34, deckK: 0.78, rows: 12,
  hull: [[0, -79], [4, -68], [11, -46], [14, -30], [14, 4], [17, 8], [17, 40], [14, 44], [14, 62], [11, 72], [0, 72]],
  stripes: [[-28, 2, 13.2], [10, 38, 16.2]], stripeW: 1.3,
  vents: [{ x: 9, y: 46, w: 3, h: 1, n: 3 }],
  hazard: { y: -75, h: 2.6, w: 3.2 }, numberY: -60, numberSize: 6,
  pd: [[11, -36], [12, 54]], bollards: [[10, -52]],
  supers: [{ y: -14, tiers: [
    { w: 13, h: 28, lv: 0, ports: 3 }, { w: 10, h: 12, dy: -6, lv: 1, windows: true }, { w: 6, h: 7, dy: 9, lv: 1, funnel: true }],
    radar: { y: -12, r: 2.6, a: 0.3 } }],
  turrets: [
    { y: -46, r: 6.6, n: 2, len: 15, bw: 2.2, spacing: 3.8 },
    { y: 50, r: 6.2, n: 1, len: 10, bw: 2.4, rest: Math.PI },
  ],
  extra(ctx, k) { // quad torpedo launchers on the sponsons, trained outboard
    [[1, 14], [-1, 14], [1, 32], [-1, 32]].forEach(([m, y]) => {
      ctx.save(); ctx.translate(m * 7.5, y); const ang = m * 0.9; ctx.rotate(ang);
      ctx.fillStyle = PAL.h0; ctx.beginPath(); ctx.arc(0, 0, 4.6, 0, Math.PI * 2); ctx.fill();
      const box = chamferRect(0, -2, 7.5, 13, 1.4); litFill(ctx, box, k.A + ang, PAL.h3, 8, 0.15); litEdges(ctx, box, k.A + ang, k.lw);
      for (let i = 0; i < 4; i++) { ctx.fillStyle = PAL.h0; ctx.beginPath(); ctx.arc(-2.6 + i * 1.75, -7.6, 0.7, 0, Math.PI * 2); ctx.fill(); }
      ctx.fillStyle = rgba(PAL.h0, 0.6); ctx.fillRect(-3, -3.5, 6, 0.6); ctx.fillRect(-3, 1, 6, 0.6);
      ctx.restore();
    });
  },
  engines: { y: 68, xs: [-7.5, -2.5, 2.5, 7.5], w: 4.4, h: 8 },
  lights: [[11, -44]],
  stats: { armor: 2, speed: 5, range: 2, firepower: 4 },
};
SHIPS.longbow = { // Monitor / artillery marksman with spinal rail
  name: 'LONGBOW', cls: 'Rail Monitor', role: 'Artillery', code: 'BM', seed: 41,
  L: 196, B: 40, deckK: 0.8, rows: 14,
  hull: [[0, -98], [5, -86], [12, -64], [17, -40], [17, -24], [20, -20], [20, 60], [17, 64], [17, 72], [13, 84], [12, 88], [0, 88]],
  stripes: [[-18, 56, 18.6]],
  vents: [{ x: 13, y: 62, w: 3, h: 1, n: 4 }],
  pd: [[17, -32], [17, 30], [14, 78]], bollards: [[11, -60]],
  supers: [{ y: 44, tiers: [
    { w: 20, h: 34, lv: 0, ports: 4 }, { w: 14, h: 20, dy: -4, lv: 1 }, { w: 22, h: 4, dy: -12, lv: 2 },
    { w: 10, h: 9, dy: -10, lv: 2, windows: true }, { w: 7, h: 9, dy: 10, lv: 2, funnel: true }],
    radar: { y: 44, r: 3, a: 1.1 } }],
  extra(ctx, k) { // spinal railgun: fixed, so it is rectangles only
    const A = k.A, lw = k.lw;
    for (let i = 0; i < 6; i++) [1, -1].forEach(m => {
      const c = chamferRect(m * 10.5, -20 + i * 8.5, 6, 6.5, 1.2); litFill(ctx, c, A, PAL.h3, 6, 0.15); litEdges(ctx, c, A, lw);
      ctx.save(); ctx.globalCompositeOperation = 'lighter'; ctx.fillStyle = rgba(k.team.glow, 0.55); ctx.fillRect(m * 10.5 - 1.6, -20 + i * 8.5 - 0.5, 3.2, 1); ctx.restore();
    });
    const rail = chamferRect(0, -48, 9, 120, 2);
    const so = localShadowOffset(4, A); ctx.save(); ctx.translate(so.x, so.y); ctx.fillStyle = 'rgba(0,0,0,0.45)'; path(ctx, rail); ctx.fill(); ctx.restore();
    litFill(ctx, rail, A, PAL.h3, 9, 0.15); litEdges(ctx, rail, A, lw);
    ctx.fillStyle = PAL.h0; ctx.fillRect(-2.6, -112, 1.6, 104); ctx.fillRect(1, -112, 1.6, 104);
    for (let y = -100; y < 6; y += 9) { const ring = chamferRect(0, y, 12, 3, 0.8); litFill(ctx, ring, A, PAL.h4, 12, 0.2); litEdges(ctx, ring, A, lw); }
    ctx.save(); ctx.globalCompositeOperation = 'lighter'; ctx.fillStyle = rgba(k.team.glow, 0.5); ctx.fillRect(-0.6, -110, 1.2, 100); ctx.restore();
    const muzzle = chamferRect(0, -110, 11, 6, 1.5); litFill(ctx, muzzle, A, PAL.h4, 11, 0.2); litEdges(ctx, muzzle, A, lw);
    ctx.fillStyle = PAL.h0; ctx.fillRect(-3, -113, 6, 2);
    // breech block
    const br = chamferRect(0, 14, 14, 10, 2); litFill(ctx, br, A, PAL.h3, 14, 0.15); litEdges(ctx, br, A, lw);
    ctx.fillStyle = rgba(PAL.h0, 0.7); for (let i = 0; i < 4; i++) ctx.fillRect(-5 + i * 3, 16, 1.6, 2.6);
  },
  turrets: [{ y: 68, r: 6.5, n: 2, len: 9, bw: 2.2, spacing: 3.6, rest: Math.PI, arc: false }],
  engines: { y: 86, xs: [-7, 0, 7], w: 5.5, h: 8 },
  lights: [[14, -56]],
  stats: { armor: 2, speed: 2, range: 5, firepower: 5 },
};
SHIPS.aegis = { // Drone carrier / support
  name: 'AEGIS', cls: 'Drone Carrier', role: 'Support', code: 'CV', seed: 53,
  L: 200, B: 50, deckK: 0.86, rows: 16,
  hull: [[0, -100], [10, -88], [20, -70], [25, -50], [25, 70], [22, 88], [16, 96], [0, 96]],
  stripes: [[-46, 78, 23.4]],
  extra(ctx, k) {
    const A = k.A, lw = k.lw;
    // flight deck slab (asymmetric island is the only asymmetry allowed)
    const fd = [[-15, -86], [9, -86], [17, -72], [17, 84], [-17, 84], [-17, -72]];
    const so = localShadowOffset(3, A); ctx.save(); ctx.translate(so.x, so.y); ctx.fillStyle = 'rgba(0,0,0,0.4)'; path(ctx, fd); ctx.fill(); ctx.restore();
    litFill(ctx, fd, A, mix(PAL.h2, PAL.h1, 0.4), 30, 0.08); litEdges(ctx, fd, A, lw);
    ctx.save(); path(ctx, fd); ctx.clip();
    ctx.strokeStyle = rgba(PAL.h0, 0.5); ctx.lineWidth = lw;
    for (let y = -80; y < 84; y += 10) { ctx.beginPath(); ctx.moveTo(-17, y); ctx.lineTo(17, y); ctx.stroke(); }
    ctx.strokeStyle = rgba(PAL.white, 0.45); ctx.lineWidth = lw * 1.2;
    ctx.beginPath(); ctx.moveTo(-14, -70); ctx.lineTo(-14, 80); ctx.moveTo(10, -70); ctx.lineTo(10, 80); ctx.stroke(); // deck edge lines
    ctx.setLineDash([5, 4]); ctx.beginPath(); ctx.moveTo(-2, -82); ctx.lineTo(-2, 80); ctx.stroke(); ctx.setLineDash([]);
    // launch chevrons
    ctx.strokeStyle = rgba(PAL.white, 0.35); ctx.lineWidth = lw * 1.5;
    for (let i = 0; i < 3; i++) { const y = -62 + i * 6; ctx.beginPath(); ctx.moveTo(-8, y + 4); ctx.lineTo(-2, y); ctx.lineTo(4, y + 4); ctx.stroke(); }
    // twin catapult tracks with lights
    [-8, 4].forEach(x => { ctx.fillStyle = PAL.h0; ctx.fillRect(x - 0.8, -84, 1.6, 52); for (let y = -82; y < -32; y += 6) glowDot(ctx, x, y, 2.4, k.team.glow, 0.7); });
    // drone elevators
    [[-8, 12], [-8, 40]].forEach(([x, y]) => { const e = chamferRect(x, y, 11, 14, 2); ctx.fillStyle = rgba(PAL.h0, 0.55); path(ctx, e); ctx.fill(); ctx.strokeStyle = rgba(PAL.white, 0.25); ctx.lineWidth = lw; path(ctx, e); ctx.stroke(); });
    ctx.restore();
    // parked drones (fixed-wing deltas)
    [[-8, 10], [-8, 44], [-8, -14], [0, -24]].forEach(([x, y], i) => drawDrone(ctx, x, y, 0, 4.2, A, lw, k.team, false));
  },
  supers: [{ y: 20, tiers: [{ x: 20.5, w: 8, h: 40 }, { x: 20.5, w: 6, h: 22, dy: -4 }, { x: 20.5, w: 5, h: 8, dy: -10, windows: true }], masts: [[20.5, 26, 20.5, 38]] }],
  pd: [[22, -56], [23, 30], [21, 84]], bollards: [[18, -78]],
  turrets: [],
  engines: { y: 92, xs: [-12, -4, 4, 12], w: 6.5, h: 9 },
  lights: [[24.5, -44]],
  stats: { armor: 3, speed: 2, range: 4, firepower: 2 },
};
SHIPS.escort = { // Lane escort corvette (minion)
  name: 'ESCORT', cls: 'Corvette', role: 'Lane unit', code: 'PC', seed: 61,
  L: 62, B: 16, deckK: 0.74, rows: 6,
  hull: [[0, -31], [4, -24], [8, -12], [8, 22], [6, 28], [0, 28]],
  stripe: [-8, 20, 7.2], stripeW: 1.5,
  supers: [{ y: 6, tiers: [{ w: 8, h: 14 }, { w: 6, h: 6, dy: -3, windows: true }] }],
  turrets: [{ y: -14, r: 4.2, n: 1, len: 9, bw: 1.8, arc: false }],
  engines: { y: 26, xs: [-3, 3], w: 3.6, h: 5 },
};

function drawDrone(ctx, x, y, a, r, worldA, lw, team, flying) {
  ctx.save(); ctx.translate(x, y); ctx.rotate(a);
  const d = [[0, -r], [r * 0.9, r * 0.7], [r * 0.3, r * 0.45], [0, r * 0.8], [-r * 0.3, r * 0.45], [-r * 0.9, r * 0.7]];
  if (flying) { const so = localShadowOffset(r * 1.6, worldA + a); ctx.save(); ctx.translate(so.x, so.y); ctx.fillStyle = 'rgba(0,0,0,0.35)'; path(ctx, d); ctx.fill(); ctx.restore(); }
  litFill(ctx, d, worldA + a, PAL.h4, r, 0.2); litEdges(ctx, d, worldA + a, lw);
  if (flying) glowDot(ctx, 0, r * 0.85, r * 1.4, team.core, 0.8);
  ctx.restore();
}

// ---------------------------------------------------------------- environment
function drawSpace(ctx, W, H, o = {}) {
  const R = rng(o.seed || 3);
  const g = ctx.createLinearGradient(0, 0, W, H);
  g.addColorStop(0, PAL.deep); g.addColorStop(1, PAL.void);
  ctx.fillStyle = g; ctx.fillRect(0, 0, W, H);
  // territory tint: very low alpha team hues on each side
  (o.tints || []).forEach(t => {
    const rg = ctx.createRadialGradient(t.x, t.y, 0, t.x, t.y, t.r);
    rg.addColorStop(0, rgba(t.c, t.a)); rg.addColorStop(1, rgba(t.c, 0));
    ctx.fillStyle = rg; ctx.fillRect(0, 0, W, H);
  });
  // dust bands
  for (let i = 0; i < (o.dust || 5); i++) {
    const x = R() * W, y = R() * H, r = 200 + R() * 420;
    const rg = ctx.createRadialGradient(x, y, 0, x, y, r);
    rg.addColorStop(0, rgba('#1B2B40', 0.22)); rg.addColorStop(1, rgba('#1B2B40', 0));
    ctx.fillStyle = rg; ctx.fillRect(0, 0, W, H);
  }
  const n = o.stars || Math.round(W * H / 2600);
  for (let i = 0; i < n; i++) {
    const x = R() * W, y = R() * H, m = R();
    const r = m < 0.85 ? 0.45 + R() * 0.5 : 0.9 + R() * 0.7;
    ctx.fillStyle = rgba(m > 0.97 ? '#FFE9C8' : m > 0.93 ? '#C8DCFF' : PAL.white, 0.15 + R() * 0.55);
    ctx.beginPath(); ctx.arc(x, y, r, 0, Math.PI * 2); ctx.fill();
    if (m > 0.992) { glowDot(ctx, x, y, 7, '#DDE8FF', 0.5); ctx.fillStyle = rgba(PAL.white, 0.35); ctx.fillRect(x - 6, y - 0.35, 12, 0.7); ctx.fillRect(x - 0.35, y - 6, 0.7, 12); }
  }
}
function drawGrid(ctx, W, H, o = {}) {
  const cell = o.cell || 64, major = o.major || 4, ox = o.ox || 0, oy = o.oy || 0, a = o.alpha === undefined ? 1 : o.alpha;
  ctx.save(); ctx.lineWidth = 1;
  for (let i = -1, x = (ox % cell) - cell; x < W + cell; x += cell, i++) {
    const isMaj = Math.round((x - ox) / cell) % major === 0;
    ctx.strokeStyle = rgba(isMaj ? PAL.gridMajor : PAL.grid, (isMaj ? 0.55 : 0.4) * a);
    ctx.beginPath(); ctx.moveTo(Math.round(x) + 0.5, 0); ctx.lineTo(Math.round(x) + 0.5, H); ctx.stroke();
  }
  for (let y = (oy % cell) - cell; y < H + cell; y += cell) {
    const isMaj = Math.round((y - oy) / cell) % major === 0;
    ctx.strokeStyle = rgba(isMaj ? PAL.gridMajor : PAL.grid, (isMaj ? 0.55 : 0.4) * a);
    ctx.beginPath(); ctx.moveTo(0, Math.round(y) + 0.5); ctx.lineTo(W, Math.round(y) + 0.5); ctx.stroke();
  }
  // + ticks at major intersections
  ctx.strokeStyle = rgba(PAL.h4, 0.35 * a);
  for (let x = (ox % (cell * major)); x < W; x += cell * major) for (let y = (oy % (cell * major)); y < H; y += cell * major) {
    ctx.beginPath(); ctx.moveTo(x - 4, y + 0.5); ctx.lineTo(x + 5, y + 0.5); ctx.moveTo(x + 0.5, y - 4); ctx.lineTo(x + 0.5, y + 5); ctx.stroke();
  }
  ctx.restore();
}
// Faceted asteroid: warm-grey ramp, flat facets shaded by the world light.
function drawRock(ctx, x, y, r, seed, o = {}) {
  const R = rng(seed); const n = 7 + Math.floor(R() * 4);
  const pts = []; for (let i = 0; i < n; i++) { const a = i / n * Math.PI * 2 + R() * 0.3; const rr = r * (0.72 + R() * 0.32); pts.push([x + Math.cos(a) * rr, y + Math.sin(a) * rr * (o.squash || 1)]); }
  // shadow
  ctx.save(); ctx.translate(SHADOW_DIR.x * r * 0.35, SHADOW_DIR.y * r * 0.35); ctx.filter = `blur(${Math.max(2, r * 0.12)}px)`; ctx.fillStyle = 'rgba(0,0,0,0.55)'; path(ctx, pts); ctx.fill(); ctx.restore();
  const peak = [x + LIGHT.x * r * 0.18 + (R() - 0.5) * r * 0.15, y + LIGHT.y * r * 0.18 + (R() - 0.5) * r * 0.15];
  const ramp = [PAL.rock0, PAL.rock1, PAL.rock2, PAL.rock3];
  for (let i = 0; i < n; i++) {
    const a = pts[i], b = pts[(i + 1) % n];
    const mx = (a[0] + b[0]) / 2 - peak[0], my = (a[1] + b[1]) / 2 - peak[1];
    const d = norm({ x: mx, y: my }); const lit = d.x * LIGHT.x + d.y * LIGHT.y;
    const idx = Math.max(0, Math.min(3, Math.round((lit + 1) / 2 * 3 + (R() - 0.5) * 0.6)));
    ctx.fillStyle = ramp[idx]; ctx.beginPath(); ctx.moveTo(peak[0], peak[1]); ctx.lineTo(a[0], a[1]); ctx.lineTo(b[0], b[1]); ctx.closePath(); ctx.fill();
    ctx.strokeStyle = ramp[idx]; ctx.lineWidth = 0.8; ctx.stroke();
  }
  // facet ridges
  ctx.strokeStyle = rgba('#8A8078', 0.18); ctx.lineWidth = 0.8;
  pts.forEach(p => { ctx.beginPath(); ctx.moveTo(peak[0], peak[1]); ctx.lineTo(p[0], p[1]); ctx.stroke(); });
  litEdges(ctx, pts, 0, 1, 0.6);
  // a couple of craters for scale on big rocks
  if (r > 26) for (let i = 0; i < 2; i++) { const cx = x + (R() - 0.5) * r * 0.8, cy = y + (R() - 0.5) * r * 0.8, cr = r * (0.08 + R() * 0.07); ctx.fillStyle = rgba('#000000', 0.25); ctx.beginPath(); ctx.arc(cx, cy, cr, 0, Math.PI * 2); ctx.fill(); ctx.strokeStyle = rgba('#8A8078', 0.3); ctx.beginPath(); ctx.arc(cx, cy, cr, Math.PI * 0.1, Math.PI * 0.9); ctx.stroke(); }
}

// ---------------------------------------------------------------- combat FX (emissive, additive)
function drawTracer(ctx, x0, y0, x1, y1, color, w = 2) {
  ctx.save(); ctx.globalCompositeOperation = 'lighter'; ctx.lineCap = 'round';
  const g = ctx.createLinearGradient(x0, y0, x1, y1); g.addColorStop(0, rgba(color, 0)); g.addColorStop(1, rgba(color, 0.55));
  ctx.strokeStyle = g; ctx.lineWidth = w * 3; ctx.beginPath(); ctx.moveTo(x0, y0); ctx.lineTo(x1, y1); ctx.stroke();
  const g2 = ctx.createLinearGradient(x0, y0, x1, y1); g2.addColorStop(0, rgba('#FFFFFF', 0)); g2.addColorStop(1, rgba('#FFFFFF', 0.95));
  ctx.strokeStyle = g2; ctx.lineWidth = w; ctx.beginPath(); ctx.moveTo(x0 + (x1 - x0) * 0.4, y0 + (y1 - y0) * 0.4); ctx.lineTo(x1, y1); ctx.stroke();
  ctx.restore(); glowDot(ctx, x1, y1, w * 5, color, 0.9);
}
function drawFlash(ctx, x, y, a, size, color) {
  ctx.save(); ctx.translate(x, y); ctx.rotate(a); ctx.globalCompositeOperation = 'lighter';
  const g = ctx.createLinearGradient(0, 0, 0, -size * 2.2); g.addColorStop(0, rgba('#FFFFFF', 0.95)); g.addColorStop(0.3, rgba(color, 0.7)); g.addColorStop(1, rgba(color, 0));
  ctx.fillStyle = g; path(ctx, [[0, 0], [size * 0.45, -size * 0.9], [0, -size * 2.2], [-size * 0.45, -size * 0.9]]); ctx.fill();
  ctx.restore(); glowDot(ctx, x, y, size * 1.6, color, 0.8);
}
function drawImpact(ctx, x, y, size, color, seed) {
  const R = rng(seed);
  glowDot(ctx, x, y, size * 2.4, color, 0.55); glowDot(ctx, x, y, size * 0.9, '#FFFFFF', 0.9);
  ctx.save(); ctx.globalCompositeOperation = 'lighter'; ctx.lineCap = 'round';
  for (let i = 0; i < 9; i++) { const a = R() * Math.PI * 2, l = size * (0.8 + R() * 1.6); ctx.strokeStyle = rgba(i % 3 ? color : '#FFFFFF', 0.8); ctx.lineWidth = 1.1; ctx.beginPath(); ctx.moveTo(x + Math.cos(a) * size * 0.4, y + Math.sin(a) * size * 0.4); ctx.lineTo(x + Math.cos(a) * l, y + Math.sin(a) * l); ctx.stroke(); }
  ctx.restore();
}
// Shield arc: a thin bright arc facing the hit, reads as an energy screen without covering the hull.
function drawShieldHit(ctx, x, y, r, dir, color) {
  ctx.save(); ctx.globalCompositeOperation = 'lighter';
  for (let i = 0; i < 3; i++) { ctx.strokeStyle = rgba(color, [0.18, 0.35, 0.8][i]); ctx.lineWidth = [7, 3.5, 1.2][i]; ctx.beginPath(); ctx.arc(x, y, r, dir - 0.55, dir + 0.55); ctx.stroke(); }
  ctx.restore();
}

// Flat silhouette of a ship (readability test): render to an offscreen canvas, flood with one colour.
function drawSilhouette(ctx, spec, x, y, angle, px, color) {
  const dpr = window.devicePixelRatio || 1, size = Math.ceil(px * 1.4);
  const off = document.createElement('canvas'); off.width = size * dpr; off.height = size * dpr;
  const o = off.getContext('2d'); o.scale(dpr, dpr);
  drawShip(o, spec, { x: size / 2, y: size / 2, angle, scale: px / (spec.L + 16), team: 'blue', plume: 0, noShadow: true });
  o.globalCompositeOperation = 'source-in'; o.fillStyle = color; o.fillRect(0, 0, size, size);
  ctx.drawImage(off, x - size / 2, y - size / 2, size, size);
}

// ---------------------------------------------------------------- the map: "Meridian Strait"
// World units 0..1000, 180-degree rotational symmetry (blue bottom-left, red top-right).
const MAP = (() => {
  const rot180 = p => [1000 - p[0], 1000 - p[1]];
  const top = [[110, 890], [150, 850], [112, 620], [108, 300], [150, 160], [300, 110], [620, 108], [850, 150]];
  const bot = top.map(rot180);
  const mid = [[110, 890], [175, 825], [330, 690], [500, 500], [670, 310], [825, 175], [890, 110]];
  const shoalsB = [[250, 470, 62], [330, 560, 42], [205, 560, 30], [420, 230, 30], [470, 300, 56], [560, 210, 40], [600, 420, 26]];
  const shoals = [];
  shoalsB.forEach(s => { shoals.push(s); const r = rot180(s); shoals.push([r[0], r[1], s[2]]); });
  const bat = { blue: [[112, 700], [104, 420], [300, 700], [410, 590], [300, 893], [580, 897], [215, 760], [240, 785]] };
  bat.red = bat.blue.map(rot180);
  const camps = [[300, 400], [380, 480], [190, 330], [530, 140]].flatMap(c => [c, rot180(c)]);
  return {
    lanes: [top, mid, bot], shoals, bat, camps,
    citadel: { blue: [110, 890], red: [890, 110] },
    lighthouse: [318, 318], derelict: [682, 682],
    river: [[205, 205], [795, 795]],
  };
})();
function shoalField(x, y) { let f = 0; MAP.shoals.forEach(([sx, sy, r]) => { const d2 = (x - sx) ** 2 + (y - sy) ** 2; f += Math.exp(-d2 / (2 * (r * 1.35) ** 2)); }); return f; }
// marching squares isolines of the shoal field, in map units
function isolines(level, n) {
  const step = 1000 / n, segs = [], v = [];
  for (let j = 0; j <= n; j++) { v[j] = []; for (let i = 0; i <= n; i++) v[j][i] = shoalField(i * step, j * step) - level; }
  const lerp = (a, b) => a / (a - b);
  for (let j = 0; j < n; j++) for (let i = 0; i < n; i++) {
    const a = v[j][i], b = v[j][i + 1], c = v[j + 1][i + 1], d = v[j + 1][i];
    const x = i * step, y = j * step, pts = [];
    if ((a > 0) !== (b > 0)) pts.push([x + lerp(a, b) * step, y]);
    if ((b > 0) !== (c > 0)) pts.push([x + step, y + lerp(b, c) * step]);
    if ((c > 0) !== (d > 0)) pts.push([x + step - lerp(c, d) * step, y + step]);
    if ((d > 0) !== (a > 0)) pts.push([x, y + step - lerp(d, a) * step]);
    if (pts.length >= 2) segs.push([pts[0], pts[1]]); if (pts.length === 4) segs.push([pts[2], pts[3]]);
  }
  return segs;
}
// Nautical-chart rendering of the map. mode: 'full' (map sheet) or 'mini' (HUD minimap).
function drawChart(ctx, X, Y, size, o = {}) {
  const k = size / 1000, mini = o.mode === 'mini';
  const P = p => [X + p[0] * k, Y + p[1] * k];
  ctx.save(); ctx.beginPath(); ctx.rect(X, Y, size, size); ctx.clip();
  ctx.fillStyle = '#08101A'; ctx.fillRect(X, Y, size, size);
  // territory tints
  [[MAP.citadel.blue, PAL.blue], [MAP.citadel.red, PAL.red]].forEach(([c, col]) => {
    const [cx, cy] = P(c); const g = ctx.createRadialGradient(cx, cy, 0, cx, cy, size * 0.75);
    g.addColorStop(0, rgba(col, 0.13)); g.addColorStop(1, rgba(col, 0)); ctx.fillStyle = g; ctx.fillRect(X, Y, size, size);
  });
  // chart grid
  ctx.lineWidth = 1; ctx.strokeStyle = rgba(PAL.gridMajor, mini ? 0.35 : 0.5);
  for (let i = 1; i < 10; i++) { const a = Math.round(X + i * 100 * k) + 0.5, b = Math.round(Y + i * 100 * k) + 0.5; ctx.beginPath(); ctx.moveTo(a, Y); ctx.lineTo(a, Y + size); ctx.moveTo(X, b); ctx.lineTo(X + size, b); ctx.stroke(); }
  // river: the Rift Current
  const [r0, r1] = MAP.river.map(P);
  ctx.save(); ctx.lineCap = 'butt'; ctx.strokeStyle = rgba('#173452', mini ? 0.55 : 0.5); ctx.lineWidth = 70 * k; ctx.beginPath(); ctx.moveTo(...r0); ctx.lineTo(...r1); ctx.stroke();
  ctx.strokeStyle = rgba(PAL.blueGlow, mini ? 0.12 : 0.18); ctx.lineWidth = 1; [-35, 35].forEach(off => { ctx.beginPath(); ctx.moveTo(r0[0] + off * k * 0.707, r0[1] - off * k * 0.707); ctx.lineTo(r1[0] + off * k * 0.707, r1[1] - off * k * 0.707); ctx.stroke(); });
  if (!mini) { // current arrows
    ctx.strokeStyle = rgba(PAL.blueGlow, 0.35); ctx.lineWidth = 1.2;
    for (let t = 0.12; t < 0.95; t += 0.09) { if (Math.abs(t - 0.5) < 0.06 || Math.abs(t - 0.255) < 0.05 || Math.abs(t - 0.745) < 0.05) continue; const x = r0[0] + (r1[0] - r0[0]) * t, y = r0[1] + (r1[1] - r0[1]) * t; const d = 7; ctx.beginPath(); ctx.moveTo(x - d, y); ctx.lineTo(x, y); ctx.lineTo(x, y - d); ctx.stroke(); }
  }
  ctx.restore();
  // depth contours (gravity isolines)
  (mini ? [0.35, 0.7] : [0.12, 0.25, 0.42, 0.62, 0.85]).forEach((lv, i, arr) => {
    ctx.strokeStyle = rgba(PAL.h4, mini ? 0.25 : 0.14 + i * 0.07); ctx.lineWidth = mini ? 0.8 : 1;
    if (!mini && i === 0) ctx.setLineDash([4, 3]); else ctx.setLineDash([]);
    ctx.beginPath(); isolines(lv, mini ? 70 : 160).forEach(([a, b]) => { ctx.moveTo(...P(a)); ctx.lineTo(...P(b)); }); ctx.stroke();
  });
  ctx.setLineDash([]);
  // shoals (asteroid fields)
  MAP.shoals.forEach(([x, y, r], i) => {
    if (mini) { const [cx, cy] = P([x, y]); ctx.fillStyle = PAL.rock2; ctx.beginPath(); const R = rng(i + 3); for (let a = 0; a < 8; a++) { const ang = a / 8 * Math.PI * 2, rr = r * k * (0.55 + R() * 0.25); a ? ctx.lineTo(cx + Math.cos(ang) * rr, cy + Math.sin(ang) * rr) : ctx.moveTo(cx + Math.cos(ang) * rr, cy + Math.sin(ang) * rr); } ctx.fill(); return; }
    const R = rng(i * 7 + 1); const [cx, cy] = P([x, y]);
    drawRock(ctx, cx, cy, r * k * 0.45, i * 31 + 5);
    for (let j = 0; j < Math.round(r / 9); j++) { const a = R() * Math.PI * 2, d = r * k * (0.45 + R() * 0.45); drawRock(ctx, cx + Math.cos(a) * d, cy + Math.sin(a) * d, r * k * (0.08 + R() * 0.12), i * 100 + j); }
  });
  // lanes: charted shipping lanes, double-ruled with a dashed centreline
  MAP.lanes.forEach(l => {
    const pts = l.map(P);
    const stroke = (w, c, dash) => { ctx.strokeStyle = c; ctx.lineWidth = w; ctx.setLineDash(dash || []); ctx.lineJoin = 'round'; ctx.beginPath(); pts.forEach((p, i) => i ? ctx.lineTo(...p) : ctx.moveTo(...p)); ctx.stroke(); };
    if (mini) { stroke(9 * k * 4, rgba(PAL.h3, 0.35)); stroke(1, rgba(PAL.white, 0.25), [3, 3]); }
    else { stroke(46 * k, rgba(PAL.h4, 0.45)); stroke(44 * k, '#0C1622'); stroke(44 * k, rgba(PAL.h2, 0.25)); stroke(1, rgba(PAL.white, 0.35), [8, 6]); }
    ctx.setLineDash([]);
  });
  // neutral salvage camps
  MAP.camps.forEach(c => { const [x, y] = P(c); const s = mini ? 2.6 : 5; ctx.fillStyle = mini ? rgba(PAL.amber, 0.7) : PAL.amberDeep; ctx.strokeStyle = PAL.amber; ctx.lineWidth = 1; ctx.beginPath(); ctx.moveTo(x, y - s); ctx.lineTo(x + s, y); ctx.lineTo(x, y + s); ctx.lineTo(x - s, y); ctx.closePath(); ctx.fill(); if (!mini) ctx.stroke(); });
  // objectives
  [[MAP.lighthouse, 'L'], [MAP.derelict, 'D']].forEach(([c, lbl]) => {
    const [x, y] = P(c); const s = mini ? 6 : 13;
    glowDot(ctx, x, y, s * 3, PAL.amber, mini ? 0.35 : 0.3);
    ctx.fillStyle = '#1A1408'; path(ctx, chamferRect(x, y, s * 2, s * 2, s * 0.6)); ctx.fill();
    ctx.strokeStyle = PAL.amber; ctx.lineWidth = mini ? 1.2 : 1.6; path(ctx, chamferRect(x, y, s * 2, s * 2, s * 0.6)); ctx.stroke();
    ctx.fillStyle = PAL.amber; ctx.font = `700 ${mini ? 8 : 13}px 'Chakra Petch'`; ctx.textAlign = 'center'; ctx.textBaseline = 'middle'; ctx.fillText(lbl, x, y + 0.5);
  });
  // batteries and citadels
  ['blue', 'red'].forEach(t => {
    const T = TEAM[t];
    MAP.bat[t].forEach((b, i) => {
      const [x, y] = P(b); const s = mini ? 3.4 : 6.5; const dead = o.destroyed && o.destroyed[t] && o.destroyed[t].includes(i);
      ctx.fillStyle = dead ? 'transparent' : T.core; ctx.strokeStyle = dead ? rgba(T.core, 0.6) : mix(T.core, '#FFFFFF', 0.4); ctx.lineWidth = 1;
      path(ctx, chamferRect(x, y, s * 2, s * 2, s * 0.5)); if (!dead) ctx.fill(); ctx.stroke();
      if (!mini && !dead) { ctx.fillStyle = PAL.void; ctx.fillRect(x - 1.5, y - 1.5, 3, 3); }
    });
    const [x, y] = P(MAP.citadel[t]); const s = mini ? 8 : 18;
    if (!mini) glowDot(ctx, x, y, s * 3, T.core, 0.35);
    ctx.fillStyle = T.deep; path(ctx, chamferRect(x, y, s * 2, s * 2, s * 0.6)); ctx.fill();
    ctx.strokeStyle = T.core; ctx.lineWidth = mini ? 1.5 : 2; path(ctx, chamferRect(x, y, s * 2, s * 2, s * 0.6)); ctx.stroke();
    ctx.fillStyle = T.core; path(ctx, chamferRect(x, y, s * 0.8, s * 0.8, s * 0.25)); ctx.fill();
  });
  // units
  (o.units || []).forEach(u => {
    const [x, y] = P([u.x, u.y]); const T = TEAM[u.team];
    if (u.kind === 'escort') { ctx.fillStyle = mix(T.core, '#FFFFFF', 0.15); ctx.fillRect(x - 1.3, y - 1.3, 2.6, 2.6); return; }
    const r = mini ? 5 : 8;
    ctx.fillStyle = T.deep; ctx.beginPath(); ctx.arc(x, y, r, 0, Math.PI * 2); ctx.fill();
    ctx.strokeStyle = u.self ? PAL.white : T.core; ctx.lineWidth = u.self ? 2 : 1.5; ctx.stroke();
    ctx.save(); ctx.translate(x, y); ctx.rotate(u.a || 0); ctx.fillStyle = u.self ? PAL.white : T.glow; path(ctx, [[0, -r * 0.6], [r * 0.45, r * 0.45], [0, r * 0.2], [-r * 0.45, r * 0.45]]); ctx.fill(); ctx.restore();
  });
  // pings
  (o.pings || []).forEach(pg => { const [x, y] = P([pg.x, pg.y]); ctx.strokeStyle = rgba(pg.c, 0.9); ctx.lineWidth = 1.5; [6, 11].forEach((r, i) => { ctx.globalAlpha = 1 - i * 0.5; ctx.beginPath(); ctx.arc(x, y, r, 0, Math.PI * 2); ctx.stroke(); }); ctx.globalAlpha = 1; });
  // camera frustum
  if (o.camera) { const c = o.camera; const [x0, y0] = P([c.x, c.y]); ctx.strokeStyle = rgba(PAL.white, 0.85); ctx.lineWidth = 1; ctx.strokeRect(Math.round(x0) + 0.5, Math.round(y0) + 0.5, Math.round(c.w * k), Math.round(c.h * k)); }
  ctx.restore();
}

// ---------------------------------------------------------------- structures
// Battery: fixed gun platform. Platform = chamfered square (static), gun = round base (rotates).
function drawBattery(ctx, x, y, team, o = {}) {
  const s = o.scale || 1, T = TEAM[team], lw = 1 / s, R0 = 44;
  ctx.save();
  ctx.save(); ctx.translate(x + SHADOW_DIR.x * 10 * s, y + SHADOW_DIR.y * 10 * s); ctx.scale(s, s); ctx.filter = `blur(${5 * s}px)`; ctx.fillStyle = 'rgba(0,0,0,0.55)'; path(ctx, chamferRect(0, 0, R0 * 2, R0 * 2, 24)); ctx.fill(); ctx.restore();
  ctx.translate(x, y); ctx.scale(s, s);
  const outer = chamferRect(0, 0, R0 * 2, R0 * 2, 24), inner = chamferRect(0, 0, R0 * 1.62, R0 * 1.62, 19);
  litFill(ctx, outer, 0, PAL.h1, R0, 0.16); litEdges(ctx, outer, 0, lw);
  litFill(ctx, inner, 0, PAL.h2, R0, 0.12); litEdges(ctx, inner, 0, lw, 0.7);
  ctx.save(); path(ctx, inner); ctx.clip(); ctx.strokeStyle = rgba(PAL.h0, 0.45); ctx.lineWidth = lw;
  for (let i = -3; i <= 3; i++) { ctx.beginPath(); ctx.moveTo(i * 12, -R0); ctx.lineTo(i * 12, R0); ctx.stroke(); }
  ctx.strokeStyle = rgba(PAL.white, 0.14); ctx.setLineDash([3, 3]); ctx.beginPath(); ctx.arc(0, 0, 30, 0, 7); ctx.stroke(); ctx.setLineDash([]);
  ctx.restore();
  // team stripe on the four straight rim faces
  ctx.save(); ctx.strokeStyle = T.core; ctx.lineWidth = 1.6; ctx.shadowColor = T.core; ctx.shadowBlur = 3 * s; if (T.dashed) ctx.setLineDash([6, 3]);
  [[-1, 0], [1, 0], [0, -1], [0, 1]].forEach(([dx, dy]) => { ctx.beginPath(); if (dx) { ctx.moveTo(dx * (R0 - 3.5), -14); ctx.lineTo(dx * (R0 - 3.5), 14); } else { ctx.moveTo(-14, dy * (R0 - 3.5)); ctx.lineTo(14, dy * (R0 - 3.5)); } ctx.stroke(); });
  ctx.restore();
  // corner pylons with white beacons
  [[-1, -1], [1, -1], [1, 1], [-1, 1]].forEach(([dx, dy]) => {
    const c = chamferRect(dx * 29, dy * 29, 11, 11, 3); litFill(ctx, c, 0, PAL.h3, 11, 0.2); litEdges(ctx, c, 0, lw);
    glowDot(ctx, dx * 29, dy * 29, 6, PAL.white, 0.8);
  });
  // gun
  let a = 0; if (o.aim) a = Math.atan2(o.aim.x - x, -(o.aim.y - y));
  ctx.save(); ctx.rotate(a); drawTurret(ctx, { r: 17, n: 2, len: 38, bw: 4.4, spacing: 8.5 }, a, lw); ctx.restore();
  ctx.restore();
}
function drawRangeRing(ctx, x, y, r, color, a = 0.3) {
  ctx.save(); ctx.strokeStyle = rgba(color, a); ctx.lineWidth = 1.5; ctx.setLineDash([10, 7]); ctx.beginPath(); ctx.arc(x, y, r, 0, 7); ctx.stroke(); ctx.setLineDash([]);
  const g = ctx.createRadialGradient(x, y, r * 0.8, x, y, r); g.addColorStop(0, rgba(color, 0)); g.addColorStop(1, rgba(color, a * 0.22)); ctx.fillStyle = g; ctx.beginPath(); ctx.arc(x, y, r, 0, 7); ctx.fill();
  ctx.lineWidth = 1; ctx.strokeStyle = rgba(color, a * 1.6); for (let i = 0; i < 48; i++) { const t = i / 48 * Math.PI * 2; ctx.beginPath(); ctx.moveTo(x + Math.cos(t) * r, y + Math.sin(t) * r); ctx.lineTo(x + Math.cos(t) * (r - (i % 4 ? 4 : 9)), y + Math.sin(t) * (r - (i % 4 ? 4 : 9))); ctx.stroke(); }
  ctx.restore();
}
// Lane buoy: tiny static marker with a white beacon. Used along lane edges.
function drawBuoy(ctx, x, y, on = true) {
  ctx.fillStyle = 'rgba(0,0,0,0.5)'; ctx.fillRect(x - 3 + 2, y - 3 + 3, 6, 6);
  const b = chamferRect(x, y, 7, 7, 2); litFill(ctx, b, 0, PAL.h3, 7, 0.2); litEdges(ctx, b, 0, 1);
  ctx.fillStyle = PAL.h0; ctx.fillRect(x - 1, y - 1, 2, 2);
  if (on) glowDot(ctx, x, y, 9, PAL.white, 0.7);
}
// Lighthouse objective (amber = neutral objective colour).
function drawLighthouse(ctx, x, y, o = {}) {
  const s = o.scale || 1, lw = 1 / s;
  ctx.save();
  ctx.save(); ctx.translate(x + 9 * s, y + 12 * s); ctx.scale(s, s); ctx.filter = `blur(${5 * s}px)`; ctx.fillStyle = 'rgba(0,0,0,0.6)'; path(ctx, chamferRect(0, 0, 76, 76, 26)); ctx.fill(); ctx.restore();
  ctx.translate(x, y); ctx.scale(s, s);
  // beam (additive cone)
  const ba = o.beam || -0.7; ctx.save(); ctx.rotate(ba); ctx.globalCompositeOperation = 'lighter';
  const g = ctx.createLinearGradient(0, 0, 0, -260); g.addColorStop(0, rgba(PAL.amber, 0.45)); g.addColorStop(1, rgba(PAL.amber, 0));
  ctx.fillStyle = g; path(ctx, [[-4, 0], [4, 0], [46, -260], [-46, -260]]); ctx.fill(); ctx.restore();
  const outer = chamferRect(0, 0, 76, 76, 26); litFill(ctx, outer, 0, PAL.h1, 38, 0.16); litEdges(ctx, outer, 0, lw);
  ctx.strokeStyle = rgba(PAL.amber, 0.8); ctx.lineWidth = 1.5; ctx.setLineDash([5, 3]); path(ctx, chamferRect(0, 0, 68, 68, 22)); ctx.stroke(); ctx.setLineDash([]);
  const mid = chamferRect(0, 0, 50, 50, 16); litFill(ctx, mid, 0, PAL.h2, 25, 0.14); litEdges(ctx, mid, 0, lw);
  [[0, -1], [1, 0], [0, 1], [-1, 0]].forEach(([dx, dy]) => { const f = chamferRect(dx * 30, dy * 30, dx ? 6 : 16, dx ? 16 : 6, 1.5); litFill(ctx, f, 0, PAL.h3, 10, 0.2); litEdges(ctx, f, 0, lw); });
  ctx.fillStyle = PAL.h1; ctx.beginPath(); ctx.arc(0, 0, 15, 0, 7); ctx.fill(); ctx.strokeStyle = rgba(PAL.h5, 0.5); ctx.lineWidth = lw; ctx.beginPath(); ctx.arc(0, 0, 15, Math.PI, Math.PI * 1.6); ctx.stroke();
  ctx.fillStyle = '#2A1E08'; ctx.beginPath(); ctx.arc(0, 0, 9, 0, 7); ctx.fill();
  glowDot(ctx, 0, 0, 26, PAL.amber, 0.9); glowDot(ctx, 0, 0, 7, '#FFFFFF', 0.9);
  ctx.restore();
}

// ---------------------------------------------------------------- in-world UI (always screen-aligned)
function drawUnitBar(ctx, x, y, o) {
  const w = o.w || 84, h = o.h || 7, T = TEAM[o.team];
  const col = o.self ? PAL.hp : T.core;
  ctx.save();
  // level chip (chamfered square)
  const cx = x - w / 2 - 11;
  ctx.fillStyle = 'rgba(5,8,13,0.9)'; path(ctx, chamferRect(cx, y + (o.cap ? 2 : 0), 18, 16, 4)); ctx.fill();
  ctx.strokeStyle = o.self ? PAL.hp : T.core; ctx.lineWidth = 1; ctx.stroke();
  ctx.fillStyle = PAL.white; ctx.font = "700 10px 'Chakra Petch'"; ctx.textAlign = 'center'; ctx.textBaseline = 'middle'; ctx.fillText(o.level, cx, y + 0.5 + (o.cap ? 2 : 0));
  // frame
  ctx.fillStyle = 'rgba(5,8,13,0.88)'; ctx.fillRect(x - w / 2 - 1, y - h / 2 - 1, w + 2, h + 2 + (o.cap ? 4 : 0));
  const hw = w * o.hp / o.max, sw = w * (o.shield || 0) / o.max;
  ctx.fillStyle = mix(col, '#000000', 0.55); ctx.fillRect(x - w / 2, y - h / 2, w, h);
  if (o.lost) { ctx.fillStyle = rgba(PAL.white, 0.55); ctx.fillRect(x - w / 2 + hw, y - h / 2, w * o.lost / o.max, h); }
  ctx.fillStyle = col; ctx.fillRect(x - w / 2, y - h / 2, hw, h);
  ctx.fillStyle = rgba('#FFFFFF', 0.25); ctx.fillRect(x - w / 2, y - h / 2, hw, 1.5);
  if (sw) { ctx.fillStyle = PAL.white; ctx.fillRect(x - w / 2 + hw, y - h / 2, sw, h); }
  // segment ticks every 250 hp, heavier every 1000
  for (let v = 250; v < o.max; v += 250) { const tx = Math.round(x - w / 2 + w * v / o.max) + 0.5; ctx.strokeStyle = v % 1000 ? 'rgba(5,8,13,0.55)' : 'rgba(5,8,13,0.95)'; ctx.lineWidth = 1; ctx.beginPath(); ctx.moveTo(tx, y - h / 2); ctx.lineTo(tx, y - h / 2 + (v % 1000 ? h * 0.5 : h)); ctx.stroke(); }
  if (o.cap) { ctx.fillStyle = mix(PAL.cap, '#000000', 0.6); ctx.fillRect(x - w / 2, y + h / 2 + 1, w, 2.5); ctx.fillStyle = PAL.cap; ctx.fillRect(x - w / 2, y + h / 2 + 1, w * o.cap, 2.5); }
  if (o.name) { ctx.font = "600 12px 'Barlow Condensed'"; ctx.textAlign = 'left'; ctx.textBaseline = 'bottom'; ctx.fillStyle = 'rgba(0,0,0,0.8)'; ctx.fillText(o.name, x - w / 2 + 1, y - h / 2 - 2); ctx.fillStyle = o.self ? PAL.white : T.glow; ctx.fillText(o.name, x - w / 2, y - h / 2 - 3); }
  ctx.restore();
}
// Right-click move: four chevrons converging on a ring (white = command colour for movement).
function drawMoveMarker(ctx, x, y, t = 0.5) {
  ctx.save(); ctx.translate(x, y); ctx.scale(1, 0.999);
  ctx.strokeStyle = rgba(PAL.white, 0.9); ctx.lineWidth = 1.5; ctx.beginPath(); ctx.arc(0, 0, 9, 0, 7); ctx.stroke();
  ctx.strokeStyle = rgba(PAL.white, 0.35); ctx.beginPath(); ctx.arc(0, 0, 22 + t * 10, 0, 7); ctx.stroke();
  for (let i = 0; i < 4; i++) { ctx.save(); ctx.rotate(i * Math.PI / 2 + Math.PI / 4); const d = 18 + (1 - t) * 8;
    ctx.fillStyle = PAL.white; path(ctx, [[-6, -d - 6], [0, -d], [6, -d - 6], [6, -d - 3], [0, -d + 3], [-6, -d - 3]]); ctx.fill(); ctx.restore(); }
  glowDot(ctx, 0, 0, 16, PAL.white, 0.25); ctx.restore();
}
function drawPath(ctx, pts) {
  ctx.save(); ctx.strokeStyle = rgba(PAL.white, 0.5); ctx.lineWidth = 1.5; ctx.setLineDash([2, 7]); ctx.lineCap = 'round';
  ctx.beginPath(); pts.forEach((p, i) => i ? ctx.lineTo(p[0], p[1]) : ctx.moveTo(p[0], p[1])); ctx.stroke(); ctx.restore();
  pts.slice(1, -1).forEach(p => { ctx.fillStyle = rgba(PAL.white, 0.8); ctx.fillRect(p[0] - 2, p[1] - 2, 4, 4); });
}
// Attack target: amber corner brackets around the unit (amber = command colour for attack).
function drawTargetBrackets(ctx, x, y, r) {
  ctx.save(); ctx.strokeStyle = PAL.amber; ctx.lineWidth = 2; const l = r * 0.32;
  [[-1, -1], [1, -1], [1, 1], [-1, 1]].forEach(([dx, dy]) => { ctx.beginPath(); ctx.moveTo(x + dx * r, y + dy * (r - l)); ctx.lineTo(x + dx * r, y + dy * r); ctx.lineTo(x + dx * (r - l), y + dy * r); ctx.stroke(); });
  ctx.lineWidth = 1; ctx.strokeStyle = rgba(PAL.amber, 0.5); [[0, -1], [1, 0], [0, 1], [-1, 0]].forEach(([dx, dy]) => { ctx.beginPath(); ctx.moveTo(x + dx * r * 0.72, y + dy * r * 0.72); ctx.lineTo(x + dx * r * 0.88, y + dy * r * 0.88); ctx.stroke(); });
  ctx.restore();
}
function drawAttackCursor(ctx, x, y) {
  ctx.save(); ctx.translate(x, y);
  const shape = [[0, 0], [0, 22], [6, 16], [10, 25], [14, 23], [10, 14], [18, 14]];
  ctx.fillStyle = 'rgba(0,0,0,0.5)'; ctx.translate(2, 3); path(ctx, shape); ctx.fill(); ctx.translate(-2, -3);
  ctx.fillStyle = PAL.amber; path(ctx, shape); ctx.fill(); ctx.strokeStyle = '#3A2604'; ctx.lineWidth = 1.2; ctx.stroke();
  // crosshair glyph to show "attack"
  ctx.strokeStyle = PAL.amber; ctx.lineWidth = 2; ctx.beginPath(); ctx.arc(24, 30, 6, 0, 7); ctx.moveTo(24, 21); ctx.lineTo(24, 25); ctx.moveTo(24, 35); ctx.lineTo(24, 39); ctx.moveTo(15, 30); ctx.lineTo(19, 30); ctx.moveTo(29, 30); ctx.lineTo(33, 30); ctx.stroke();
  ctx.restore();
}
// Skill-shot telegraph: what an enemy ability is about to hit. Team colour of the caster.
function drawTelegraph(ctx, x0, y0, x1, y1, w, color, charge = 0.6) {
  const a = Math.atan2(y1 - y0, x1 - x0), len = Math.hypot(x1 - x0, y1 - y0);
  ctx.save(); ctx.translate(x0, y0); ctx.rotate(a);
  ctx.fillStyle = rgba(color, 0.1); ctx.fillRect(0, -w / 2, len, w);
  ctx.fillStyle = rgba(color, 0.18); ctx.fillRect(0, -w / 2, len * charge, w);
  ctx.strokeStyle = rgba(color, 0.7); ctx.lineWidth = 1.5; ctx.beginPath(); ctx.moveTo(0, -w / 2); ctx.lineTo(len, -w / 2); ctx.moveTo(0, w / 2); ctx.lineTo(len, w / 2); ctx.stroke();
  ctx.strokeStyle = rgba(color, 0.45); ctx.lineWidth = 2;
  for (let d = 40; d < len; d += 46) { ctx.beginPath(); ctx.moveTo(d - 7, -w * 0.28); ctx.lineTo(d, 0); ctx.lineTo(d - 7, w * 0.28); ctx.stroke(); }
  ctx.restore();
}
function drawTorpedo(ctx, x, y, a, team) {
  ctx.save(); ctx.translate(x, y); ctx.rotate(a);
  const g = ctx.createLinearGradient(0, 0, 0, 90); g.addColorStop(0, rgba(PAL.white, 0.35)); g.addColorStop(1, rgba(PAL.white, 0));
  ctx.strokeStyle = g; ctx.lineWidth = 1; [-2, 2].forEach(o => { ctx.beginPath(); ctx.moveTo(o, 4); ctx.lineTo(o * 3, 90); ctx.stroke(); });
  ctx.fillStyle = PAL.h4; path(ctx, chamferRect(0, 0, 3, 10, 1.2)); ctx.fill();
  ctx.restore(); const t = rot({ x: 0, y: 5 }, a); glowDot(ctx, x + t.x, y + t.y, 7, TEAM[team].core, 0.9);
}
function drawDebris(ctx, x, y, n, size, seed) {
  const R = rng(seed);
  for (let i = 0; i < n; i++) {
    const a = R() * Math.PI * 2, d = size * (0.6 + R() * 1.8), px = x + Math.cos(a) * d, py = y + Math.sin(a) * d, r = 1.5 + R() * size * 0.18, ang = R() * 6;
    const pts = [[-r, -r * 0.6], [r * 0.8, -r], [r, r * 0.5], [-r * 0.3, r]].map(p => { const q = rot({ x: p[0], y: p[1] }, ang); return [px + q.x, py + q.y]; });
    ctx.fillStyle = 'rgba(0,0,0,0.4)'; ctx.save(); ctx.translate(2, 3); path(ctx, pts); ctx.fill(); ctx.restore();
    litFill(ctx, pts, 0, PAL.h2, r, 0.2); litEdges(ctx, pts, 0, 1);
    if (R() > 0.5) glowDot(ctx, px, py, 4, PAL.amber, 0.5);
  }
}
function drawExplosion(ctx, x, y, size, seed) {
  const R = rng(seed);
  glowDot(ctx, x, y, size * 3, '#FF7A2E', 0.45); glowDot(ctx, x, y, size * 1.6, PAL.amber, 0.8); glowDot(ctx, x, y, size * 0.7, '#FFFFFF', 1);
  ctx.save(); ctx.globalCompositeOperation = 'lighter';
  for (let i = 0; i < 14; i++) { const a = R() * Math.PI * 2, l = size * (1.2 + R() * 2.2); ctx.strokeStyle = rgba(R() > 0.5 ? PAL.amber : '#FFFFFF', 0.7); ctx.lineWidth = 1.2; ctx.beginPath(); ctx.moveTo(x + Math.cos(a) * size * 0.6, y + Math.sin(a) * size * 0.6); ctx.lineTo(x + Math.cos(a) * l, y + Math.sin(a) * l); ctx.stroke(); }
  ctx.strokeStyle = rgba('#FFFFFF', 0.35); ctx.lineWidth = 2; ctx.beginPath(); ctx.arc(x, y, size * 2.1, 0, 7); ctx.stroke();
  ctx.restore();
}
function drawDamage(ctx, x, y, txt, o = {}) {
  ctx.save(); ctx.font = `700 ${o.size || 18}px 'Chakra Petch'`; ctx.textAlign = 'center'; ctx.textBaseline = 'middle';
  ctx.lineWidth = 4; ctx.strokeStyle = 'rgba(5,8,13,0.85)'; ctx.strokeText(txt, x, y);
  ctx.fillStyle = o.color || PAL.white; ctx.fillText(txt, x, y);
  if (o.tag) { ctx.font = "700 10px 'Chakra Petch'"; ctx.letterSpacing = '2px'; ctx.strokeText(o.tag, x, y - (o.size || 18) * 0.85); ctx.fillText(o.tag, x, y - (o.size || 18) * 0.85); }
  ctx.restore();
}
